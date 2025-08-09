package config

import (
	"fmt"
	"os"
	"strconv"
	"time"

	"github.com/spf13/viper"
)

// Config holds all configuration for the orchestrator
type Config struct {
	// API configuration
	APIPort     int    `mapstructure:"api_port"`
	MetricsPort int    `mapstructure:"metrics_port"`
	LogLevel    string `mapstructure:"log_level"`

	// Cloud provider configurations
	AWS   AWSConfig   `mapstructure:"aws"`
	Azure AzureConfig `mapstructure:"azure"`
	GCP   GCPConfig   `mapstructure:"gcp"`

	// Kubernetes configuration
	KubeConfig string `mapstructure:"kubeconfig"`

	// Redis configuration
	Redis RedisConfig `mapstructure:"redis"`

	// Monitoring configuration
	Prometheus PrometheusConfig `mapstructure:"prometheus"`

	// Policy configuration
	Policy PolicyConfig `mapstructure:"policy"`
}

// AWSConfig holds AWS-specific configuration
type AWSConfig struct {
	Region          string `mapstructure:"region"`
	AccessKeyID     string `mapstructure:"access_key_id"`
	SecretAccessKey string `mapstructure:"secret_access_key"`
	SessionToken    string `mapstructure:"session_token"`
	EKSClusterName  string `mapstructure:"eks_cluster_name"`
}

// AzureConfig holds Azure-specific configuration
type AzureConfig struct {
	SubscriptionID string `mapstructure:"subscription_id"`
	TenantID       string `mapstructure:"tenant_id"`
	ClientID       string `mapstructure:"client_id"`
	ClientSecret   string `mapstructure:"client_secret"`
	ResourceGroup  string `mapstructure:"resource_group"`
	AKSClusterName string `mapstructure:"aks_cluster_name"`
}

// GCPConfig holds GCP-specific configuration
type GCPConfig struct {
	ProjectID      string `mapstructure:"project_id"`
	Zone           string `mapstructure:"zone"`
	ClusterName    string `mapstructure:"cluster_name"`
	ServiceAccount string `mapstructure:"service_account"`
}

// RedisConfig holds Redis configuration
type RedisConfig struct {
	Host     string `mapstructure:"host"`
	Port     int    `mapstructure:"port"`
	Password string `mapstructure:"password"`
	DB       int    `mapstructure:"db"`
}

// PrometheusConfig holds Prometheus configuration
type PrometheusConfig struct {
	URL      string        `mapstructure:"url"`
	Interval time.Duration `mapstructure:"interval"`
}

// PolicyConfig holds policy configuration
type PolicyConfig struct {
	CostOptimization bool    `mapstructure:"cost_optimization"`
	LatencyThreshold float64 `mapstructure:"latency_threshold"`
	HealthThreshold  float64 `mapstructure:"health_threshold"`
	MaxRetries       int     `mapstructure:"max_retries"`
}

// Load loads configuration from environment variables and config files
func Load() (*Config, error) {
	viper.SetConfigName("config")
	viper.SetConfigType("yaml")
	viper.AddConfigPath(".")
	viper.AddConfigPath("./config")

	// Set defaults
	setDefaults()

	// Read config file if it exists
	if err := viper.ReadInConfig(); err != nil {
		if _, ok := err.(viper.ConfigFileNotFoundError); !ok {
			return nil, fmt.Errorf("failed to read config file: %w", err)
		}
	}

	// Bind environment variables
	bindEnvVars()

	var cfg Config
	if err := viper.Unmarshal(&cfg); err != nil {
		return nil, fmt.Errorf("failed to unmarshal config: %w", err)
	}

	// Validate configuration
	if err := cfg.Validate(); err != nil {
		return nil, fmt.Errorf("invalid configuration: %w", err)
	}

	return &cfg, nil
}

// setDefaults sets default values for configuration
func setDefaults() {
	viper.SetDefault("api_port", 8080)
	viper.SetDefault("metrics_port", 9090)
	viper.SetDefault("log_level", "info")
	viper.SetDefault("redis.host", "localhost")
	viper.SetDefault("redis.port", 6379)
	viper.SetDefault("redis.db", 0)
	viper.SetDefault("prometheus.url", "http://localhost:9090")
	viper.SetDefault("prometheus.interval", "30s")
	viper.SetDefault("policy.cost_optimization", true)
	viper.SetDefault("policy.latency_threshold", 100.0)
	viper.SetDefault("policy.health_threshold", 0.8)
	viper.SetDefault("policy.max_retries", 3)
}

// bindEnvVars binds environment variables to configuration keys
func bindEnvVars() {
	// API configuration
	viper.BindEnv("api_port", "API_PORT")
	viper.BindEnv("metrics_port", "METRICS_PORT")
	viper.BindEnv("log_level", "LOG_LEVEL")

	// AWS configuration
	viper.BindEnv("aws.region", "AWS_REGION")
	viper.BindEnv("aws.access_key_id", "AWS_ACCESS_KEY_ID")
	viper.BindEnv("aws.secret_access_key", "AWS_SECRET_ACCESS_KEY")
	viper.BindEnv("aws.session_token", "AWS_SESSION_TOKEN")
	viper.BindEnv("aws.eks_cluster_name", "AWS_EKS_CLUSTER_NAME")

	// Azure configuration
	viper.BindEnv("azure.subscription_id", "AZURE_SUBSCRIPTION_ID")
	viper.BindEnv("azure.tenant_id", "AZURE_TENANT_ID")
	viper.BindEnv("azure.client_id", "AZURE_CLIENT_ID")
	viper.BindEnv("azure.client_secret", "AZURE_CLIENT_SECRET")
	viper.BindEnv("azure.resource_group", "AZURE_RESOURCE_GROUP")
	viper.BindEnv("azure.aks_cluster_name", "AZURE_AKS_CLUSTER_NAME")

	// GCP configuration
	viper.BindEnv("gcp.project_id", "GCP_PROJECT_ID")
	viper.BindEnv("gcp.zone", "GCP_ZONE")
	viper.BindEnv("gcp.cluster_name", "GCP_CLUSTER_NAME")
	viper.BindEnv("gcp.service_account", "GCP_SERVICE_ACCOUNT")

	// Redis configuration
	viper.BindEnv("redis.host", "REDIS_HOST")
	viper.BindEnv("redis.port", "REDIS_PORT")
	viper.BindEnv("redis.password", "REDIS_PASSWORD")
	viper.BindEnv("redis.db", "REDIS_DB")

	// Prometheus configuration
	viper.BindEnv("prometheus.url", "PROMETHEUS_URL")
	viper.BindEnv("prometheus.interval", "PROMETHEUS_INTERVAL")
}

// Validate validates the configuration
func (c *Config) Validate() error {
	if c.APIPort <= 0 || c.APIPort > 65535 {
		return fmt.Errorf("invalid API port: %d", c.APIPort)
	}

	if c.MetricsPort <= 0 || c.MetricsPort > 65535 {
		return fmt.Errorf("invalid metrics port: %d", c.MetricsPort)
	}

	// Validate at least one cloud provider is configured
	if !c.hasValidCloudProvider() {
		return fmt.Errorf("at least one cloud provider must be configured")
	}

	return nil
}

// hasValidCloudProvider checks if at least one cloud provider is properly configured
func (c *Config) hasValidCloudProvider() bool {
	// Check AWS
	if c.AWS.Region != "" && c.AWS.AccessKeyID != "" && c.AWS.SecretAccessKey != "" {
		return true
	}

	// Check Azure
	if c.Azure.SubscriptionID != "" && c.Azure.TenantID != "" && c.Azure.ClientID != "" {
		return true
	}

	// Check GCP
	if c.GCP.ProjectID != "" && c.GCP.Zone != "" && c.GCP.ClusterName != "" {
		return true
	}

	return false
}

// GetCloudProviders returns a list of configured cloud providers
func (c *Config) GetCloudProviders() []string {
	var providers []string

	if c.AWS.Region != "" && c.AWS.AccessKeyID != "" {
		providers = append(providers, "aws")
	}

	if c.Azure.SubscriptionID != "" && c.Azure.TenantID != "" {
		providers = append(providers, "azure")
	}

	if c.GCP.ProjectID != "" && c.GCP.Zone != "" {
		providers = append(providers, "gcp")
	}

	return providers
}
