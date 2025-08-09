package cloud

import (
	"context"
	"fmt"
	"sync"
	"time"

	"github.com/sirupsen/logrus"
)

// CloudProvider represents supported cloud providers
type CloudProvider string

const (
	AWS   CloudProvider = "aws"
	Azure CloudProvider = "azure"
	GCP   CloudProvider = "gcp"
)

// Manager manages cloud provider connections and operations
type Manager struct {
	mu       sync.RWMutex
	providers map[CloudProvider]Provider
	config   *Config
	logger   *logrus.Logger
}

// Config holds configuration for cloud providers
type Config struct {
	AWS   AWSConfig   `json:"aws,omitempty"`
	Azure AzureConfig `json:"azure,omitempty"`
	GCP   GCPConfig   `json:"gcp,omitempty"`
}

// AWSConfig holds AWS-specific configuration
type AWSConfig struct {
	Region          string `json:"region"`
	AccessKeyID     string `json:"accessKeyId"`
	SecretAccessKey string `json:"secretAccessKey"`
	SessionToken    string `json:"sessionToken,omitempty"`
}

// AzureConfig holds Azure-specific configuration
type AzureConfig struct {
	SubscriptionID string `json:"subscriptionId"`
	TenantID       string `json:"tenantId"`
	ClientID       string `json:"clientId"`
	ClientSecret   string `json:"clientSecret"`
	ResourceGroup  string `json:"resourceGroup"`
}

// GCPConfig holds GCP-specific configuration
type GCPConfig struct {
	ProjectID      string `json:"projectId"`
	ServiceAccount string `json:"serviceAccount"`
	Zone           string `json:"zone"`
	Region         string `json:"region"`
}

// Provider interface defines operations that can be performed on a cloud provider
type Provider interface {
	// GetName returns the provider name
	GetName() string

	// GetRegion returns the provider region
	GetRegion() string

	// ListClusters returns available Kubernetes clusters
	ListClusters(ctx context.Context) ([]Cluster, error)

	// ListInstances returns available compute instances
	ListInstances(ctx context.Context) ([]Instance, error)

	// GetPricing returns pricing information for instance types
	GetPricing(ctx context.Context, instanceType string) (*Pricing, error)

	// GetHealth returns health status
	GetHealth(ctx context.Context) (*HealthScore, error)

	// Close closes the provider connection
	Close() error
}

// Cluster represents a Kubernetes cluster
type Cluster struct {
	ID       string        `json:"id"`
	Name     string        `json:"name"`
	Provider CloudProvider `json:"provider"`
	Region   string        `json:"region"`
	Status   string        `json:"status"`
	Version  string        `json:"version"`
	Created  time.Time     `json:"created"`
}

// ClusterSpec defines cluster creation parameters
type ClusterSpec struct {
	Name        string            `json:"name"`
	Region      string            `json:"region"`
	Version     string            `json:"version"`
	NodeCount   int               `json:"nodeCount"`
	NodeType    string            `json:"nodeType"`
	Tags        map[string]string `json:"tags,omitempty"`
}

// Instance represents a compute instance
type Instance struct {
	ID         string        `json:"id"`
	Name       string        `json:"name"`
	Provider   CloudProvider `json:"provider"`
	Region     string        `json:"region"`
	Type       string        `json:"type"`
	State      string        `json:"state"`
	PrivateIP  string        `json:"privateIP"`
	PublicIP   string        `json:"publicIP"`
	Created    time.Time     `json:"created"`
	Zone       string        `json:"zone"`
	Spot       bool          `json:"spot"`
}

// InstanceSpec defines instance creation parameters
type InstanceSpec struct {
	Name    string            `json:"name"`
	Region  string            `json:"region"`
	Zone    string            `json:"zone"`
	Type    string            `json:"type"`
	Image   string            `json:"image"`
	Tags    map[string]string `json:"tags,omitempty"`
}

// Pricing represents pricing information
type Pricing struct {
	Provider     CloudProvider `json:"provider"`
	Region       string        `json:"region"`
	InstanceType string        `json:"instanceType"`
	OnDemand     float64       `json:"onDemand"`
	Spot         float64       `json:"spot"`
	Reserved     float64       `json:"reserved"`
	Updated      time.Time     `json:"updated"`
}

// HealthScore represents health status
type HealthScore struct {
	Provider CloudProvider         `json:"provider"`
	Region   string               `json:"region"`
	Score    float64              `json:"score"`
	Status   string               `json:"status"`
	Metrics  map[string]float64   `json:"metrics"`
	Updated  time.Time            `json:"updated"`
}

// NewManager creates a new cloud manager
func NewManager(logger *logrus.Logger) *Manager {
	return &Manager{
		providers: make(map[CloudProvider]Provider),
		config:    &Config{},
		logger:    logger,
	}
}

// InitializeProvider initializes a specific cloud provider
func (m *Manager) InitializeProvider(ctx context.Context, provider CloudProvider) error {
	m.mu.Lock()
	defer m.mu.Unlock()

	m.logger.Infof("🌐 Initializing %s provider...", provider)

	var p Provider
	var err error

	switch provider {
	case AWS:
		p, err = newAWSProvider(ctx, m.config.AWS.Region, m.logger)
	case Azure:
		// For Azure, we need to create a credential first
		// This is a simplified version - in production you'd use proper Azure authentication
		p, err = newAzureProvider(ctx, m.config.Azure.SubscriptionID, m.config.Azure.ResourceGroup, m.config.Azure.Region, nil, m.logger)
	case GCP:
		p, err = newGCPProvider(ctx, m.config.GCP.ProjectID, m.config.GCP.Region, m.logger)
	default:
		return fmt.Errorf("unsupported provider: %s", provider)
	}

	if err != nil {
		return fmt.Errorf("failed to create %s provider: %w", provider, err)
	}

	m.providers[provider] = p
	m.logger.Infof("✅ %s provider initialized successfully", provider)
	return nil
}

// GetProvider returns a provider by type
func (m *Manager) GetProvider(provider CloudProvider) (Provider, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	p, exists := m.providers[provider]
	if !exists {
		return nil, fmt.Errorf("provider %s not initialized", provider)
	}

	return p, nil
}

// GetProviders returns all initialized providers
func (m *Manager) GetProviders() map[CloudProvider]Provider {
	m.mu.RLock()
	defer m.mu.RUnlock()

	result := make(map[CloudProvider]Provider)
	for k, v := range m.providers {
		result[k] = v
	}
	return result
}



// SetConfig sets the configuration for cloud providers
func (m *Manager) SetConfig(config *Config) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.config = config
}

// GetConfig returns the current configuration
func (m *Manager) GetConfig() *Config {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.config
}

// ListClusters returns clusters from all providers
func (m *Manager) ListClusters(ctx context.Context) ([]Cluster, error) {
	var allClusters []Cluster

	for provider, p := range m.GetProviders() {
		clusters, err := p.ListClusters(ctx)
		if err != nil {
			m.logger.Warnf("⚠️ Failed to get clusters from %s: %v", provider, err)
			continue
		}
		allClusters = append(allClusters, clusters...)
	}

	return allClusters, nil
}

// ListInstances returns instances from all providers
func (m *Manager) ListInstances(ctx context.Context) ([]Instance, error) {
	var allInstances []Instance

	for provider, p := range m.GetProviders() {
		instances, err := p.ListInstances(ctx)
		if err != nil {
			m.logger.Warnf("⚠️ Failed to get instances from %s: %v", provider, err)
			continue
		}
		allInstances = append(allInstances, instances...)
	}

	return allInstances, nil
}

// GetPricing returns pricing from all providers
func (m *Manager) GetPricing(ctx context.Context, instanceType string) (map[CloudProvider]*Pricing, error) {
	pricing := make(map[CloudProvider]*Pricing)

	for provider, p := range m.GetProviders() {
		price, err := p.GetPricing(ctx, instanceType)
		if err != nil {
			m.logger.Warnf("⚠️ Failed to get pricing from %s: %v", provider, err)
			continue
		}
		pricing[provider] = price
	}

	return pricing, nil
}

// GetHealth returns health from all providers
func (m *Manager) GetHealth(ctx context.Context) (map[CloudProvider]*HealthScore, error) {
	health := make(map[CloudProvider]*HealthScore)

	for provider, p := range m.GetProviders() {
		h, err := p.GetHealth(ctx)
		if err != nil {
			m.logger.Warnf("⚠️ Failed to get health from %s: %v", provider, err)
			continue
		}
		health[provider] = h
	}

	return health, nil
}

// Close closes all provider connections
func (m *Manager) Close() error {
	m.mu.Lock()
	defer m.mu.Unlock()

	for provider, p := range m.providers {
		m.logger.Infof("🔌 Closing %s provider connection...", provider)
		if err := p.Close(); err != nil {
			m.logger.Warnf("Failed to close %s provider: %v", provider, err)
		}
		delete(m.providers, provider)
	}

	return nil
}

// getHealthStatus converts a health score to a status string
func getHealthStatus(score float64) string {
	switch {
	case score >= 90:
		return "excellent"
	case score >= 80:
		return "good"
	case score >= 70:
		return "fair"
	case score >= 60:
		return "poor"
	default:
		return "critical"
	}
}
