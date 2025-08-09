use serde::{Deserialize, Serialize};
use std::path::PathBuf;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    pub server: ServerConfig,
    pub runtime: RuntimeConfig,
    pub storage: StorageConfig,
    pub metrics: MetricsConfig,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerConfig {
    pub host: String,
    pub port: u16,
    pub max_connections: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RuntimeConfig {
    pub max_instances: usize,
    pub default_memory_mb: u32,
    pub default_timeout_seconds: u32,
    pub idle_timeout_seconds: u32,
    pub max_memory_mb: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StorageConfig {
    pub functions_path: PathBuf,
    pub temp_path: PathBuf,
    pub max_function_size_mb: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MetricsConfig {
    pub enabled: bool,
    pub port: u16,
    pub collection_interval_seconds: u64,
}

impl Config {
    pub fn load() -> Result<Self, config::ConfigError> {
        let config = config::Config::builder()
            .add_source(config::File::with_name("config/default"))
            .add_source(config::File::with_name("config/local").required(false))
            .add_source(config::Environment::with_prefix("WASM_RUNTIME"))
            .build()?;

        config.try_deserialize()
    }
}

impl Default for Config {
    fn default() -> Self {
        Self {
            server: ServerConfig {
                host: "127.0.0.1".to_string(),
                port: 8080,
                max_connections: 1000,
            },
            runtime: RuntimeConfig {
                max_instances: 100,
                default_memory_mb: 128,
                default_timeout_seconds: 30,
                idle_timeout_seconds: 300,
                max_memory_mb: 1024,
            },
            storage: StorageConfig {
                functions_path: PathBuf::from("./functions"),
                temp_path: PathBuf::from("./temp"),
                max_function_size_mb: 50,
            },
            metrics: MetricsConfig {
                enabled: true,
                port: 9090,
                collection_interval_seconds: 30,
            },
        }
    }
}
