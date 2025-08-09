//! WebAssembly Serverless Runtime
//! PFE Project - Cloud and Virtualization Engineering
//! 
//! This module provides a high-performance WASM runtime for serverless workloads
//! with multi-cloud orchestration capabilities.

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{Duration, Instant};

use anyhow::{Context, Result};
use axum::{
    extract::{Path, State},
    http::{Method, StatusCode},
    response::Json,
    routing::{get, post},
    Router,
};
use serde::{Deserialize, Serialize};
use tokio::sync::RwLock;
use tracing::{error, info, warn};
use uuid::Uuid;
use wasmtime::{Engine, Instance, Module, Store};
use wasmtime_wasi::{sync::WasiCtxBuilder, WasiCtx};

use crate::config::Config;
use crate::runtime::{WasmInstance, WasmRuntime};
use crate::metrics::MetricsCollector;

mod config;
mod runtime;
mod metrics;
mod error;

#[derive(Debug, Serialize, Deserialize)]
pub struct FunctionRequest {
    pub function_name: String,
    pub payload: serde_json::Value,
    pub timeout_ms: Option<u64>,
    pub memory_mb: Option<u32>,
}

#[derive(Debug, Serialize, Deserialize)]
pub struct FunctionResponse {
    pub request_id: String,
    pub result: serde_json::Value,
    pub execution_time_ms: u64,
    pub memory_used_mb: u32,
    pub success: bool,
    pub error: Option<String>,
}

#[derive(Debug, Serialize, Deserialize)]
pub struct FunctionMetadata {
    pub name: String,
    pub version: String,
    pub runtime: String,
    pub memory_limit_mb: u32,
    pub timeout_seconds: u32,
    pub cold_start_time_ms: u64,
    pub warm_start_time_ms: u64,
}

#[derive(Debug, Serialize, Deserialize)]
pub struct HealthStatus {
    pub status: String,
    pub uptime_seconds: u64,
    pub active_instances: usize,
    pub total_requests: u64,
    pub average_response_time_ms: f64,
    pub memory_usage_mb: u32,
    pub cpu_usage_percent: f32,
}

pub struct AppState {
    pub runtime: Arc<WasmRuntime>,
    pub metrics: Arc<MetricsCollector>,
    pub config: Config,
    pub start_time: Instant,
}

#[tokio::main]
async fn main() -> Result<()> {
    // Initialize logging
    tracing_subscriber::fmt()
        .with_env_filter("wasm_runtime=info,tower_http=debug")
        .init();

    info!("🚀 Starting WebAssembly Serverless Runtime...");

    // Load configuration
    let config = Config::load().context("Failed to load configuration")?;
    info!("Configuration loaded: {:?}", config);

    // Initialize WASM runtime
    let runtime = Arc::new(WasmRuntime::new(&config).context("Failed to initialize WASM runtime")?);
    info!("WASM runtime initialized");

    // Initialize metrics collector
    let metrics = Arc::new(MetricsCollector::new());
    info!("Metrics collector initialized");

    // Create application state
    let state = Arc::new(AppState {
        runtime,
        metrics,
        config,
        start_time: Instant::now(),
    });

    // Build router
    let app = Router::new()
        .route("/health", get(health_handler))
        .route("/invoke/:function_name", post(invoke_function))
        .route("/functions", get(list_functions))
        .route("/metrics", get(get_metrics))
        .route("/deploy", post(deploy_function))
        .route("/undeploy/:function_name", post(undeploy_function))
        .with_state(state);

    // Start server
    let addr = format!("{}:{}", config.server.host, config.server.port);
    info!("🌐 Starting HTTP server on {}", addr);

    axum::Server::bind(&addr.parse()?)
        .serve(app.into_make_service())
        .await?;

    Ok(())
}

async fn health_handler(State(state): State<Arc<AppState>>) -> Json<HealthStatus> {
    let uptime = state.start_time.elapsed().as_secs();
    let active_instances = state.runtime.active_instances().await;
    let metrics = state.metrics.get_summary().await;

    let health = HealthStatus {
        status: "healthy".to_string(),
        uptime_seconds: uptime,
        active_instances,
        total_requests: metrics.total_requests,
        average_response_time_ms: metrics.average_response_time_ms,
        memory_usage_mb: metrics.memory_usage_mb,
        cpu_usage_percent: metrics.cpu_usage_percent,
    };

    Json(health)
}

async fn invoke_function(
    State(state): State<Arc<AppState>>,
    Path(function_name): Path<String>,
    Json(request): Json<FunctionRequest>,
) -> Result<Json<FunctionResponse>, StatusCode> {
    let request_id = Uuid::new_v4().to_string();
    let start_time = Instant::now();

    info!("📥 Invoking function: {} (request_id: {})", function_name, request_id);

    // Validate request
    if request.function_name != function_name {
        return Err(StatusCode::BAD_REQUEST);
    }

    // Execute function
    let result = state.runtime.invoke_function(
        &function_name,
        &request.payload,
        request.timeout_ms.unwrap_or(30000), // 30s default
        request.memory_mb.unwrap_or(128),    // 128MB default
    ).await;

    let execution_time = start_time.elapsed().as_millis() as u64;

    // Record metrics
    state.metrics.record_request(
        &function_name,
        execution_time,
        result.is_ok(),
    ).await;

    match result {
        Ok((output, memory_used)) => {
            info!("✅ Function {} completed in {}ms", function_name, execution_time);
            
            Ok(Json(FunctionResponse {
                request_id,
                result: output,
                execution_time_ms: execution_time,
                memory_used_mb: memory_used,
                success: true,
                error: None,
            }))
        }
        Err(e) => {
            error!("❌ Function {} failed: {}", function_name, e);
            
            Ok(Json(FunctionResponse {
                request_id,
                result: serde_json::Value::Null,
                execution_time_ms: execution_time,
                memory_used_mb: 0,
                success: false,
                error: Some(e.to_string()),
            }))
        }
    }
}

async fn list_functions(State(state): State<Arc<AppState>>) -> Json<Vec<FunctionMetadata>> {
    let functions = state.runtime.list_functions().await;
    Json(functions)
}

async fn get_metrics(State(state): State<Arc<AppState>>) -> Json<serde_json::Value> {
    let metrics = state.metrics.get_detailed_metrics().await;
    Json(metrics)
}

async fn deploy_function(
    State(state): State<Arc<AppState>>,
    Json(deployment): Json<FunctionDeployment>,
) -> Result<Json<serde_json::Value>, StatusCode> {
    info!("📦 Deploying function: {}", deployment.name);

    match state.runtime.deploy_function(&deployment).await {
        Ok(_) => {
            info!("✅ Function {} deployed successfully", deployment.name);
            Ok(Json(serde_json::json!({
                "status": "success",
                "message": format!("Function {} deployed successfully", deployment.name)
            })))
        }
        Err(e) => {
            error!("❌ Failed to deploy function {}: {}", deployment.name, e);
            Err(StatusCode::INTERNAL_SERVER_ERROR)
        }
    }
}

async fn undeploy_function(
    State(state): State<Arc<AppState>>,
    Path(function_name): Path<String>,
) -> Result<Json<serde_json::Value>, StatusCode> {
    info!("🗑️ Undeploying function: {}", function_name);

    match state.runtime.undeploy_function(&function_name).await {
        Ok(_) => {
            info!("✅ Function {} undeployed successfully", function_name);
            Ok(Json(serde_json::json!({
                "status": "success",
                "message": format!("Function {} undeployed successfully", function_name)
            })))
        }
        Err(e) => {
            error!("❌ Failed to undeploy function {}: {}", function_name, e);
            Err(StatusCode::INTERNAL_SERVER_ERROR)
        }
    }
}

#[derive(Debug, Deserialize)]
struct FunctionDeployment {
    name: String,
    wasm_bytes: Vec<u8>,
    memory_limit_mb: u32,
    timeout_seconds: u32,
    environment_variables: HashMap<String, String>,
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio_test;

    #[tokio_test]
    async fn test_health_handler() {
        let config = Config::default();
        let runtime = Arc::new(WasmRuntime::new(&config).unwrap());
        let metrics = Arc::new(MetricsCollector::new());
        let state = Arc::new(AppState {
            runtime,
            metrics,
            config,
            start_time: Instant::now(),
        });

        let response = health_handler(State(state)).await;
        let health: HealthStatus = response.0;

        assert_eq!(health.status, "healthy");
        assert!(health.uptime_seconds >= 0);
    }
}
