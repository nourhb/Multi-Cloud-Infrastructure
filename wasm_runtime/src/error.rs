use thiserror::Error;

#[derive(Error, Debug)]
pub enum RuntimeError {
    #[error("Function not found: {0}")]
    FunctionNotFound(String),
    
    #[error("Function execution failed: {0}")]
    FunctionExecutionFailed(String),
    
    #[error("Function too large: {0}")]
    FunctionTooLarge(String),
    
    #[error("Invalid WASM module: {0}")]
    InvalidWasmModule(String),
    
    #[error("Memory limit exceeded: {0}MB")]
    MemoryLimitExceeded(u32),
    
    #[error("Timeout exceeded: {0}ms")]
    TimeoutExceeded(u64),
    
    #[error("Storage error: {0}")]
    StorageError(String),
    
    #[error("Configuration error: {0}")]
    ConfigurationError(String),
    
    #[error("Internal error: {0}")]
    InternalError(String),
}

impl From<std::io::Error> for RuntimeError {
    fn from(err: std::io::Error) -> Self {
        RuntimeError::StorageError(err.to_string())
    }
}

impl From<wasmtime::Error> for RuntimeError {
    fn from(err: wasmtime::Error) -> Self {
        RuntimeError::InvalidWasmModule(err.to_string())
    }
}

impl From<serde_json::Error> for RuntimeError {
    fn from(err: serde_json::Error) -> Self {
        RuntimeError::InternalError(err.to_string())
    }
}
