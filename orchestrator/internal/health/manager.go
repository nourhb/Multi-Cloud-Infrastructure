package health

import (
	"context"
	"fmt"
	"log"
	"math"
	"sync"
	"time"

	"github.com/prometheus/client_golang/api"
	v1 "github.com/prometheus/client_golang/api/prometheus/v1"
	"github.com/prometheus/common/model"
)

// Manager manages health monitoring and scoring
type Manager struct {
	mu           sync.RWMutex
	healthScores map[string]*HealthScore
	prometheus   v1.API
	config       *Config
}

// Config holds health monitoring configuration
type Config struct {
	PrometheusURL string            `json:"prometheusUrl"`
	CheckInterval time.Duration     `json:"checkInterval"`
	Thresholds    map[string]float64 `json:"thresholds"`
	Weights       map[string]float64 `json:"weights"`
}

// HealthScore represents the health score of a cloud provider
type HealthScore struct {
	Provider        string            `json:"provider"`
	Region          string            `json:"region"`
	Score           float64           `json:"score"`
	LastUpdated     time.Time         `json:"lastUpdated"`
	Issues          []string          `json:"issues"`
	Recommendations []string          `json:"recommendations"`
	Metrics         map[string]float64 `json:"metrics"`
	Status          string            `json:"status"`
}

// HealthCheck represents a health check result
type HealthCheck struct {
	Name      string    `json:"name"`
	Status    string    `json:"status"`
	Message   string    `json:"message"`
	Timestamp time.Time `json:"timestamp"`
	Duration  time.Duration `json:"duration"`
}

// Metric represents a health metric
type Metric struct {
	Name   string  `json:"name"`
	Value  float64 `json:"value"`
	Unit   string  `json:"unit"`
	Status string  `json:"status"`
}

// NewManager creates a new health manager
func NewManager() *Manager {
	return &Manager{
		healthScores: make(map[string]*HealthScore),
		config: &Config{
			PrometheusURL: "http://localhost:9090",
			CheckInterval: 30 * time.Second,
			Thresholds: map[string]float64{
				"cpu_usage":          80.0,
				"memory_usage":       85.0,
				"disk_usage":         90.0,
				"network_latency":    100.0,
				"error_rate":         5.0,
				"availability":       99.5,
			},
			Weights: map[string]float64{
				"cpu":        0.25,
				"memory":     0.25,
				"disk":       0.15,
				"network":    0.15,
				"errors":     0.10,
				"availability": 0.10,
			},
		},
	}
}

// Initialize initializes the health manager
func (m *Manager) Initialize() error {
	log.Println("🏥 Initializing health manager...")

	// Initialize Prometheus client
	client, err := api.NewClient(api.Config{
		Address: m.config.PrometheusURL,
	})
	if err != nil {
		log.Printf("⚠️ Failed to create Prometheus client: %v", err)
		// Continue without Prometheus for now
	} else {
		m.prometheus = v1.NewAPI(client)
		log.Printf("✅ Prometheus client initialized: %s", m.config.PrometheusURL)
	}

	// Initialize default health scores
	m.initializeDefaultScores()

	log.Println("✅ Health manager initialized")
	return nil
}

// initializeDefaultScores initializes default health scores for providers
func (m *Manager) initializeDefaultScores() {
	providers := []string{"aws", "azure", "gcp"}
	regions := []string{"us-west-2", "us-east-1", "eu-west-1"}

	for _, provider := range providers {
		for _, region := range regions {
			key := fmt.Sprintf("%s-%s", provider, region)
			m.healthScores[key] = &HealthScore{
				Provider:    provider,
				Region:      region,
				Score:       100.0, // Start with perfect health
				LastUpdated: time.Now(),
				Status:      "healthy",
				Metrics:     make(map[string]float64),
			}
		}
	}
}

// UpdateHealthScores updates health scores for all providers
func (m *Manager) UpdateHealthScores() error {
	log.Println("🔄 Updating health scores...")

	// Update health scores for each provider
	for key, healthScore := range m.healthScores {
		if err := m.updateProviderHealth(key, healthScore); err != nil {
			log.Printf("⚠️ Failed to update health for %s: %v", key, err)
			continue
		}
	}

	log.Println("✅ Health scores updated")
	return nil
}

// updateProviderHealth updates health for a specific provider
func (m *Manager) updateProviderHealth(key string, healthScore *HealthScore) error {
	// Collect metrics
	metrics, err := m.collectMetrics(healthScore.Provider, healthScore.Region)
	if err != nil {
		return fmt.Errorf("failed to collect metrics: %w", err)
	}

	// Calculate health score
	score, issues, recommendations := m.calculateHealthScore(metrics)

	// Update health score
	m.mu.Lock()
	healthScore.Score = score
	healthScore.LastUpdated = time.Now()
	healthScore.Issues = issues
	healthScore.Recommendations = recommendations
	healthScore.Metrics = metrics
	healthScore.Status = m.determineStatus(score)
	m.mu.Unlock()

	log.Printf("📊 %s health score: %.2f (status: %s)", key, score, healthScore.Status)
	return nil
}

// collectMetrics collects health metrics for a provider
func (m *Manager) collectMetrics(provider, region string) (map[string]float64, error) {
	metrics := make(map[string]float64)

	// Simulate metric collection (in a real implementation, this would query Prometheus)
	// For now, we'll generate some realistic mock data
	metrics["cpu_usage"] = m.generateMockMetric(20.0, 90.0)
	metrics["memory_usage"] = m.generateMockMetric(30.0, 95.0)
	metrics["disk_usage"] = m.generateMockMetric(40.0, 98.0)
	metrics["network_latency"] = m.generateMockMetric(10.0, 200.0)
	metrics["error_rate"] = m.generateMockMetric(0.1, 10.0)
	metrics["availability"] = m.generateMockMetric(99.0, 100.0)

	// If Prometheus is available, try to get real metrics
	if m.prometheus != nil {
		if realMetrics, err := m.queryPrometheusMetrics(provider, region); err == nil {
			// Merge real metrics with mock data
			for k, v := range realMetrics {
				metrics[k] = v
			}
		}
	}

	return metrics, nil
}

// generateMockMetric generates a mock metric value
func (m *Manager) generateMockMetric(min, max float64) float64 {
	// Simple random-like generation based on time
	now := time.Now()
	seed := float64(now.UnixNano()) / 1e9
	value := min + (max-min)*math.Mod(seed, 1.0)
	return math.Round(value*100) / 100
}

// queryPrometheusMetrics queries Prometheus for real metrics
func (m *Manager) queryPrometheusMetrics(provider, region string) (map[string]float64, error) {
	metrics := make(map[string]float64)
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	// Example Prometheus queries
	queries := map[string]string{
		"cpu_usage": fmt.Sprintf(`avg(rate(container_cpu_usage_seconds_total{provider="%s",region="%s"}[5m])) * 100`, provider, region),
		"memory_usage": fmt.Sprintf(`avg(container_memory_usage_bytes{provider="%s",region="%s"}) / avg(container_spec_memory_limit_bytes{provider="%s",region="%s"}) * 100`, provider, region, provider, region),
		"error_rate": fmt.Sprintf(`rate(http_requests_total{provider="%s",region="%s",status=~"5.."}[5m]) / rate(http_requests_total{provider="%s",region="%s"}[5m]) * 100`, provider, region, provider, region),
	}

	for metricName, query := range queries {
		result, warnings, err := m.prometheus.Query(ctx, query, time.Now())
		if err != nil {
			log.Printf("⚠️ Failed to query %s: %v", metricName, err)
			continue
		}

		if len(warnings) > 0 {
			log.Printf("⚠️ Prometheus warnings for %s: %v", metricName, warnings)
		}

		if result.Type() == model.ValVector {
			vector := result.(model.Vector)
			if len(vector) > 0 {
				metrics[metricName] = float64(vector[0].Value)
			}
		}
	}

	return metrics, nil
}

// calculateHealthScore calculates the overall health score
func (m *Manager) calculateHealthScore(metrics map[string]float64) (float64, []string, []string) {
	var totalScore float64
	var issues []string
	var recommendations []string

	weights := m.config.Weights
	thresholds := m.config.Thresholds

	// Calculate CPU health
	if cpuUsage, exists := metrics["cpu_usage"]; exists {
		cpuScore := m.calculateMetricScore(cpuUsage, thresholds["cpu_usage"], true) // Lower is better
		totalScore += cpuScore * weights["cpu"]

		if cpuUsage > thresholds["cpu_usage"] {
			issues = append(issues, fmt.Sprintf("High CPU usage: %.1f%%", cpuUsage))
			recommendations = append(recommendations, "Consider scaling up CPU resources")
		}
	}

	// Calculate memory health
	if memoryUsage, exists := metrics["memory_usage"]; exists {
		memoryScore := m.calculateMetricScore(memoryUsage, thresholds["memory_usage"], true) // Lower is better
		totalScore += memoryScore * weights["memory"]

		if memoryUsage > thresholds["memory_usage"] {
			issues = append(issues, fmt.Sprintf("High memory usage: %.1f%%", memoryUsage))
			recommendations = append(recommendations, "Consider scaling up memory resources")
		}
	}

	// Calculate disk health
	if diskUsage, exists := metrics["disk_usage"]; exists {
		diskScore := m.calculateMetricScore(diskUsage, thresholds["disk_usage"], true) // Lower is better
		totalScore += diskScore * weights["disk"]

		if diskUsage > thresholds["disk_usage"] {
			issues = append(issues, fmt.Sprintf("High disk usage: %.1f%%", diskUsage))
			recommendations = append(recommendations, "Consider cleaning up disk space or scaling storage")
		}
	}

	// Calculate network health
	if networkLatency, exists := metrics["network_latency"]; exists {
		networkScore := m.calculateMetricScore(networkLatency, thresholds["network_latency"], true) // Lower is better
		totalScore += networkScore * weights["network"]

		if networkLatency > thresholds["network_latency"] {
			issues = append(issues, fmt.Sprintf("High network latency: %.1fms", networkLatency))
			recommendations = append(recommendations, "Check network connectivity and routing")
		}
	}

	// Calculate error rate health
	if errorRate, exists := metrics["error_rate"]; exists {
		errorScore := m.calculateMetricScore(errorRate, thresholds["error_rate"], true) // Lower is better
		totalScore += errorScore * weights["errors"]

		if errorRate > thresholds["error_rate"] {
			issues = append(issues, fmt.Sprintf("High error rate: %.1f%%", errorRate))
			recommendations = append(recommendations, "Investigate application errors and logs")
		}
	}

	// Calculate availability health
	if availability, exists := metrics["availability"]; exists {
		availabilityScore := m.calculateMetricScore(availability, thresholds["availability"], false) // Higher is better
		totalScore += availabilityScore * weights["availability"]

		if availability < thresholds["availability"] {
			issues = append(issues, fmt.Sprintf("Low availability: %.1f%%", availability))
			recommendations = append(recommendations, "Check service health and redundancy")
		}
	}

	// Normalize score to 0-100 range
	finalScore := math.Max(0, math.Min(100, totalScore))

	return finalScore, issues, recommendations
}

// calculateMetricScore calculates a score for a single metric
func (m *Manager) calculateMetricScore(value, threshold float64, lowerIsBetter bool) float64 {
	if lowerIsBetter {
		// For metrics where lower values are better (CPU, memory, latency, errors)
		if value <= threshold {
			return 100.0 // Perfect score if within threshold
		}
		// Linear degradation beyond threshold
		excess := value - threshold
		penalty := excess * 10 // 10% penalty per unit excess
		return math.Max(0, 100.0-penalty)
	} else {
		// For metrics where higher values are better (availability)
		if value >= threshold {
			return 100.0 // Perfect score if above threshold
		}
		// Linear degradation below threshold
		deficit := threshold - value
		penalty := deficit * 10 // 10% penalty per unit deficit
		return math.Max(0, 100.0-penalty)
	}
}

// determineStatus determines the health status based on score
func (m *Manager) determineStatus(score float64) string {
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

// GetHealthScores returns all health scores
func (m *Manager) GetHealthScores() (map[string]*HealthScore, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	scores := make(map[string]*HealthScore)
	for key, score := range m.healthScores {
		scores[key] = score
	}

	return scores, nil
}

// GetHealthScore returns health score for a specific provider
func (m *Manager) GetHealthScore(provider, region string) (*HealthScore, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	key := fmt.Sprintf("%s-%s", provider, region)
	score, exists := m.healthScores[key]
	if !exists {
		return nil, fmt.Errorf("health score not found for %s", key)
	}

	return score, nil
}

// GetProviderHealth returns health for a specific provider across all regions
func (m *Manager) GetProviderHealth(provider string) ([]*HealthScore, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	var scores []*HealthScore
	for key, score := range m.healthScores {
		if score.Provider == provider {
			scores = append(scores, score)
		}
	}

	return scores, nil
}

// GetBestRegion returns the best region for a provider based on health
func (m *Manager) GetBestRegion(provider string) (*HealthScore, error) {
	scores, err := m.GetProviderHealth(provider)
	if err != nil {
		return nil, err
	}

	if len(scores) == 0 {
		return nil, fmt.Errorf("no health scores found for provider %s", provider)
	}

	// Find the region with the highest health score
	var bestScore *HealthScore
	for _, score := range scores {
		if bestScore == nil || score.Score > bestScore.Score {
			bestScore = score
		}
	}

	return bestScore, nil
}

// GetUnhealthyProviders returns providers with health scores below threshold
func (m *Manager) GetUnhealthyProviders(threshold float64) ([]*HealthScore, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	var unhealthy []*HealthScore
	for _, score := range m.healthScores {
		if score.Score < threshold {
			unhealthy = append(unhealthy, score)
		}
	}

	return unhealthy, nil
}

// RunHealthChecks runs comprehensive health checks
func (m *Manager) RunHealthChecks() ([]*HealthCheck, error) {
	log.Println("🔍 Running comprehensive health checks...")

	var checks []*HealthCheck

	// Check each provider
	for key, healthScore := range m.healthScores {
		start := time.Now()
		
		check := &HealthCheck{
			Name:      fmt.Sprintf("health-check-%s", key),
			Status:    "pass",
			Timestamp: time.Now(),
		}

		// Perform health checks
		if healthScore.Score < 70 {
			check.Status = "fail"
			check.Message = fmt.Sprintf("Health score too low: %.2f", healthScore.Score)
		} else if healthScore.Score < 80 {
			check.Status = "warn"
			check.Message = fmt.Sprintf("Health score below optimal: %.2f", healthScore.Score)
		} else {
			check.Message = fmt.Sprintf("Health score good: %.2f", healthScore.Score)
		}

		check.Duration = time.Since(start)
		checks = append(checks, check)
	}

	log.Printf("✅ Completed %d health checks", len(checks))
	return checks, nil
}

// SetConfig sets the health monitoring configuration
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

// AddCustomMetric adds a custom metric to health scoring
func (m *Manager) AddCustomMetric(provider, region, metricName string, value float64) error {
	m.mu.Lock()
	defer m.mu.Unlock()

	key := fmt.Sprintf("%s-%s", provider, region)
	healthScore, exists := m.healthScores[key]
	if !exists {
		return fmt.Errorf("health score not found for %s", key)
	}

	healthScore.Metrics[metricName] = value
	healthScore.LastUpdated = time.Now()

	log.Printf("📊 Added custom metric %s=%f for %s", metricName, value, key)
	return nil
}

// GetHealthSummary returns a summary of health across all providers
func (m *Manager) GetHealthSummary() map[string]interface{} {
	m.mu.RLock()
	defer m.mu.RUnlock()

	summary := map[string]interface{}{
		"total_providers": len(m.healthScores),
		"last_updated":    time.Now(),
		"status_counts":   make(map[string]int),
		"average_score":   0.0,
	}

	var totalScore float64
	for _, score := range m.healthScores {
		summary["status_counts"].(map[string]int)[score.Status]++
		totalScore += score.Score
	}

	if len(m.healthScores) > 0 {
		summary["average_score"] = totalScore / float64(len(m.healthScores))
	}

	return summary
}
