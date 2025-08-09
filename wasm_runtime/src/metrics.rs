use serde_json::Value;
use std::collections::HashMap;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::RwLock;
use tracing::debug;

#[derive(Debug, Clone)]
pub struct MetricsSummary {
    pub total_requests: u64,
    pub successful_requests: u64,
    pub failed_requests: u64,
    pub average_response_time_ms: f64,
    pub memory_usage_mb: u32,
    pub cpu_usage_percent: f32,
}

#[derive(Debug, Clone)]
pub struct FunctionMetrics {
    pub name: String,
    pub total_invocations: u64,
    pub successful_invocations: u64,
    pub failed_invocations: u64,
    pub average_execution_time_ms: f64,
    pub cold_starts: u64,
    pub warm_starts: u64,
    pub last_invocation: Option<Instant>,
}

pub struct MetricsCollector {
    function_metrics: Arc<RwLock<HashMap<String, FunctionMetrics>>>,
    global_metrics: Arc<RwLock<GlobalMetrics>>,
    start_time: Instant,
}

#[derive(Debug, Clone)]
struct GlobalMetrics {
    total_requests: u64,
    successful_requests: u64,
    failed_requests: u64,
    total_execution_time_ms: u64,
    memory_usage_mb: u32,
    cpu_usage_percent: f32,
}

impl MetricsCollector {
    pub fn new() -> Self {
        Self {
            function_metrics: Arc::new(RwLock::new(HashMap::new())),
            global_metrics: Arc::new(RwLock::new(GlobalMetrics {
                total_requests: 0,
                successful_requests: 0,
                failed_requests: 0,
                total_execution_time_ms: 0,
                memory_usage_mb: 0,
                cpu_usage_percent: 0.0,
            })),
            start_time: Instant::now(),
        }
    }
    
    pub async fn record_request(
        &self,
        function_name: &str,
        execution_time_ms: u64,
        success: bool,
    ) {
        // Update function-specific metrics
        let mut function_metrics = self.function_metrics.write().await;
        let metrics = function_metrics.entry(function_name.to_string()).or_insert_with(|| {
            FunctionMetrics {
                name: function_name.to_string(),
                total_invocations: 0,
                successful_invocations: 0,
                failed_invocations: 0,
                average_execution_time_ms: 0.0,
                cold_starts: 0,
                warm_starts: 0,
                last_invocation: None,
            }
        });
        
        metrics.total_invocations += 1;
        metrics.last_invocation = Some(Instant::now());
        
        if success {
            metrics.successful_invocations += 1;
        } else {
            metrics.failed_invocations += 1;
        }
        
        // Update average execution time
        let total_time = metrics.average_execution_time_ms * (metrics.total_invocations - 1) as f64;
        metrics.average_execution_time_ms = (total_time + execution_time_ms as f64) / metrics.total_invocations as f64;
        
        drop(function_metrics);
        
        // Update global metrics
        let mut global_metrics = self.global_metrics.write().await;
        global_metrics.total_requests += 1;
        global_metrics.total_execution_time_ms += execution_time_ms;
        
        if success {
            global_metrics.successful_requests += 1;
        } else {
            global_metrics.failed_requests += 1;
        }
        
        // Update system metrics (mock values for demo)
        global_metrics.memory_usage_mb = 256; // Mock value
        global_metrics.cpu_usage_percent = 15.5; // Mock value
        
        debug!(
            "Recorded metrics for function {}: {}ms, success={}",
            function_name, execution_time_ms, success
        );
    }
    
    pub async fn record_cold_start(&self, function_name: &str) {
        let mut function_metrics = self.function_metrics.write().await;
        if let Some(metrics) = function_metrics.get_mut(function_name) {
            metrics.cold_starts += 1;
        }
    }
    
    pub async fn record_warm_start(&self, function_name: &str) {
        let mut function_metrics = self.function_metrics.write().await;
        if let Some(metrics) = function_metrics.get_mut(function_name) {
            metrics.warm_starts += 1;
        }
    }
    
    pub async fn get_summary(&self) -> MetricsSummary {
        let global_metrics = self.global_metrics.read().await;
        
        let average_response_time = if global_metrics.total_requests > 0 {
            global_metrics.total_execution_time_ms as f64 / global_metrics.total_requests as f64
        } else {
            0.0
        };
        
        MetricsSummary {
            total_requests: global_metrics.total_requests,
            successful_requests: global_metrics.successful_requests,
            failed_requests: global_metrics.failed_requests,
            average_response_time_ms: average_response_time,
            memory_usage_mb: global_metrics.memory_usage_mb,
            cpu_usage_percent: global_metrics.cpu_usage_percent,
        }
    }
    
    pub async fn get_detailed_metrics(&self) -> Value {
        let function_metrics = self.function_metrics.read().await;
        let global_metrics = self.global_metrics.read().await;
        
        let functions: Vec<Value> = function_metrics
            .values()
            .map(|metrics| {
                serde_json::json!({
                    "name": metrics.name,
                    "total_invocations": metrics.total_invocations,
                    "successful_invocations": metrics.successful_invocations,
                    "failed_invocations": metrics.failed_invocations,
                    "average_execution_time_ms": metrics.average_execution_time_ms,
                    "cold_starts": metrics.cold_starts,
                    "warm_starts": metrics.warm_starts,
                    "last_invocation": metrics.last_invocation
                        .map(|t| t.elapsed().as_secs())
                        .unwrap_or(0)
                })
            })
            .collect();
        
        let average_response_time = if global_metrics.total_requests > 0 {
            global_metrics.total_execution_time_ms as f64 / global_metrics.total_requests as f64
        } else {
            0.0
        };
        
        serde_json::json!({
            "uptime_seconds": self.start_time.elapsed().as_secs(),
            "global": {
                "total_requests": global_metrics.total_requests,
                "successful_requests": global_metrics.successful_requests,
                "failed_requests": global_metrics.failed_requests,
                "average_response_time_ms": average_response_time,
                "memory_usage_mb": global_metrics.memory_usage_mb,
                "cpu_usage_percent": global_metrics.cpu_usage_percent
            },
            "functions": functions
        })
    }
    
    pub async fn reset_metrics(&self) {
        let mut function_metrics = self.function_metrics.write().await;
        function_metrics.clear();
        
        let mut global_metrics = self.global_metrics.write().await;
        *global_metrics = GlobalMetrics {
            total_requests: 0,
            successful_requests: 0,
            failed_requests: 0,
            total_execution_time_ms: 0,
            memory_usage_mb: 0,
            cpu_usage_percent: 0.0,
        };
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    
    #[tokio::test]
    async fn test_metrics_collector() {
        let collector = MetricsCollector::new();
        
        // Record some test metrics
        collector.record_request("test_function", 100, true).await;
        collector.record_request("test_function", 200, false).await;
        
        let summary = collector.get_summary().await;
        assert_eq!(summary.total_requests, 2);
        assert_eq!(summary.successful_requests, 1);
        assert_eq!(summary.failed_requests, 1);
        assert_eq!(summary.average_response_time_ms, 150.0);
    }
}
