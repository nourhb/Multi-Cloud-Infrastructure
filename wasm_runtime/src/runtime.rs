use crate::config::Config;
use crate::error::RuntimeError;
use anyhow::{Context, Result};
use serde_json::Value;
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::RwLock;
use tracing::{debug, error, info, warn};
use wasmtime::{Engine, Instance, Module, Store};
use wasmtime_wasi::{sync::WasiCtxBuilder, WasiCtx};

#[derive(Debug, Clone)]
pub struct FunctionMetadata {
    pub name: String,
    pub version: String,
    pub runtime: String,
    pub memory_limit_mb: u32,
    pub timeout_seconds: u32,
    pub cold_start_time_ms: u64,
    pub warm_start_time_ms: u64,
}

pub struct WasmInstance {
    pub id: String,
    pub function_name: String,
    pub module: Module,
    pub store: Store<WasiCtx>,
    pub instance: Instance,
    pub last_used: Instant,
    pub memory_used_mb: u32,
}

impl WasmInstance {
    pub fn new(
        engine: &Engine,
        function_name: &str,
        wasm_bytes: &[u8],
        memory_limit_mb: u32,
    ) -> Result<Self> {
        let start_time = Instant::now();
        
        // Compile the WASM module
        let module = Module::new(engine, wasm_bytes)
            .context("Failed to compile WASM module")?;
        
        // Create WASI context
        let wasi = WasiCtxBuilder::new()
            .inherit_stdio()
            .inherit_args()
            .context("Failed to create WASI context")?
            .build();
        
        // Create store and instance
        let mut store = Store::new(engine, wasi);
        let instance = Instance::new(&mut store, &module, &[])
            .context("Failed to instantiate WASM module")?;
        
        let cold_start_time = start_time.elapsed().as_millis() as u64;
        
        info!(
            "Created WASM instance for function {} in {}ms",
            function_name, cold_start_time
        );
        
        Ok(Self {
            id: uuid::Uuid::new_v4().to_string(),
            function_name: function_name.to_string(),
            module,
            store,
            instance,
            last_used: Instant::now(),
            memory_used_mb: 0,
        })
    }
    
    pub fn invoke(&mut self, payload: &Value) -> Result<Value> {
        let start_time = Instant::now();
        
        // Get the main function
        let main_func = self
            .instance
            .get_func(&mut self.store, "_start")
            .or_else(|_| self.instance.get_func(&mut self.store, "main"))
            .context("No main function found in WASM module")?;
        
        // Convert payload to string and pass as argument
        let payload_str = serde_json::to_string(payload)?;
        
        // Call the function
        let result = main_func.call(&mut self.store, &[]);
        
        self.last_used = Instant::now();
        let execution_time = start_time.elapsed().as_millis() as u64;
        
        match result {
            Ok(_) => {
                debug!(
                    "Function {} executed successfully in {}ms",
                    self.function_name, execution_time
                );
                
                // For now, return a simple success response
                // In a real implementation, you'd capture the actual output
                Ok(serde_json::json!({
                    "status": "success",
                    "execution_time_ms": execution_time,
                    "result": "Function executed successfully"
                }))
            }
            Err(e) => {
                error!(
                    "Function {} failed: {}",
                    self.function_name, e
                );
                Err(RuntimeError::FunctionExecutionFailed(e.to_string()).into())
            }
        }
    }
    
    pub fn is_idle(&self, idle_timeout: Duration) -> bool {
        self.last_used.elapsed() > idle_timeout
    }
}

pub struct WasmRuntime {
    config: Config,
    engine: Engine,
    instances: Arc<RwLock<HashMap<String, WasmInstance>>>,
    functions: Arc<RwLock<HashMap<String, FunctionMetadata>>>,
}

impl WasmRuntime {
    pub fn new(config: &Config) -> Result<Self> {
        // Create WASM engine
        let engine = Engine::default();
        
        // Create storage directories
        std::fs::create_dir_all(&config.storage.functions_path)
            .context("Failed to create functions directory")?;
        std::fs::create_dir_all(&config.storage.temp_path)
            .context("Failed to create temp directory")?;
        
        Ok(Self {
            config: config.clone(),
            engine,
            instances: Arc::new(RwLock::new(HashMap::new())),
            functions: Arc::new(RwLock::new(HashMap::new())),
        })
    }
    
    pub async fn invoke_function(
        &self,
        function_name: &str,
        payload: &Value,
        timeout_ms: u64,
        memory_mb: u32,
    ) -> Result<(Value, u32)> {
        let start_time = Instant::now();
        
        // Check if function exists
        let functions = self.functions.read().await;
        if !functions.contains_key(function_name) {
            return Err(RuntimeError::FunctionNotFound(function_name.to_string()).into());
        }
        let function_meta = functions.get(function_name).unwrap();
        drop(functions);
        
        // Try to get existing instance
        let mut instances = self.instances.write().await;
        let instance = instances.get_mut(function_name);
        
        let (result, memory_used) = if let Some(instance) = instance {
            // Warm start
            debug!("Using warm instance for function {}", function_name);
            let result = instance.invoke(payload)?;
            (result, instance.memory_used_mb)
        } else {
            // Cold start - create new instance
            debug!("Creating new instance for function {}", function_name);
            
            // Load function bytes
            let function_path = self.config.storage.functions_path.join(format!("{}.wasm", function_name));
            let wasm_bytes = std::fs::read(&function_path)
                .context(format!("Failed to read function file: {:?}", function_path))?;
            
            // Create new instance
            let mut instance = WasmInstance::new(
                &self.engine,
                function_name,
                &wasm_bytes,
                memory_mb,
            )?;
            
            // Execute function
            let result = instance.invoke(payload)?;
            let memory_used = instance.memory_used_mb;
            
            // Store instance for reuse
            instances.insert(function_name.to_string(), instance);
            
            (result, memory_used)
        };
        
        drop(instances);
        
        let total_time = start_time.elapsed().as_millis() as u64;
        info!(
            "Function {} completed in {}ms (memory: {}MB)",
            function_name, total_time, memory_used
        );
        
        Ok((result, memory_used))
    }
    
    pub async fn deploy_function(&self, deployment: &crate::FunctionDeployment) -> Result<()> {
        let function_path = self.config.storage.functions_path.join(format!("{}.wasm", deployment.name));
        
        // Validate function size
        if deployment.wasm_bytes.len() > (self.config.storage.max_function_size_mb * 1024 * 1024) as usize {
            return Err(RuntimeError::FunctionTooLarge(deployment.name.clone()).into());
        }
        
        // Write function to disk
        std::fs::write(&function_path, &deployment.wasm_bytes)
            .context(format!("Failed to write function file: {:?}", function_path))?;
        
        // Create function metadata
        let metadata = FunctionMetadata {
            name: deployment.name.clone(),
            version: "1.0.0".to_string(),
            runtime: "wasmtime".to_string(),
            memory_limit_mb: deployment.memory_limit_mb,
            timeout_seconds: deployment.timeout_seconds,
            cold_start_time_ms: 0, // Will be measured on first invocation
            warm_start_time_ms: 0, // Will be measured on subsequent invocations
        };
        
        // Store metadata
        let mut functions = self.functions.write().await;
        functions.insert(deployment.name.clone(), metadata);
        
        info!("Function {} deployed successfully", deployment.name);
        Ok(())
    }
    
    pub async fn undeploy_function(&self, function_name: &str) -> Result<()> {
        // Remove function file
        let function_path = self.config.storage.functions_path.join(format!("{}.wasm", function_name));
        if function_path.exists() {
            std::fs::remove_file(&function_path)
                .context(format!("Failed to remove function file: {:?}", function_path))?;
        }
        
        // Remove metadata
        let mut functions = self.functions.write().await;
        functions.remove(function_name);
        
        // Remove instances
        let mut instances = self.instances.write().await;
        instances.remove(function_name);
        
        info!("Function {} undeployed successfully", function_name);
        Ok(())
    }
    
    pub async fn list_functions(&self) -> Vec<FunctionMetadata> {
        let functions = self.functions.read().await;
        functions.values().cloned().collect()
    }
    
    pub async fn active_instances(&self) -> usize {
        let instances = self.instances.read().await;
        instances.len()
    }
    
    pub async fn cleanup_idle_instances(&self) -> Result<()> {
        let idle_timeout = Duration::from_secs(self.config.runtime.idle_timeout_seconds as u64);
        let mut instances = self.instances.write().await;
        
        let mut to_remove = Vec::new();
        for (function_name, instance) in instances.iter() {
            if instance.is_idle(idle_timeout) {
                to_remove.push(function_name.clone());
            }
        }
        
        for function_name in to_remove {
            instances.remove(&function_name);
            debug!("Removed idle instance for function {}", function_name);
        }
        
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::tempdir;
    
    #[tokio::test]
    async fn test_wasm_runtime_creation() {
        let mut config = Config::default();
        config.storage.functions_path = tempdir().unwrap().path().to_path_buf();
        config.storage.temp_path = tempdir().unwrap().path().to_path_buf();
        
        let runtime = WasmRuntime::new(&config).unwrap();
        assert_eq!(runtime.active_instances().await, 0);
    }
}
