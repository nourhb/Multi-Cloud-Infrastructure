package main

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"sync"
	"time"

	"github.com/sirupsen/logrus"
	"k8s.io/client-go/kubernetes"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// HealthMonitor monitors the health of various components
type HealthMonitor struct {
	service     *SelfHealingService
	k8sClient   *kubernetes.Clientset
	startTime   time.Time
	healthData  map[string]*HealthStatus
	mu          sync.RWMutex
	logger      *logrus.Logger
	stopChan    chan struct{}
}

// HealingAction represents a healing action that can be performed
type HealingAction struct {
	Name        string            `json:"name"`
	Description string            `json:"description"`
	Target      string            `json:"target"`
	Parameters  map[string]string `json:"parameters,omitempty"`
	Enabled     bool              `json:"enabled"`
}

// HealingResult represents the result of a healing action
type HealingResult struct {
	Action      string            `json:"action"`
	Target      string            `json:"target"`
	Success     bool              `json:"success"`
	Message     string            `json:"message"`
	Duration    time.Duration     `json:"duration"`
	Timestamp   time.Time         `json:"timestamp"`
	Parameters  map[string]string `json:"parameters,omitempty"`
}

// HealingStatus represents the overall healing status
type HealingStatus struct {
	TotalActions    int64           `json:"totalActions"`
	SuccessfulActions int64         `json:"successfulActions"`
	FailedActions   int64           `json:"failedActions"`
	LastAction      *HealingResult  `json:"lastAction,omitempty"`
	AutoHealing     bool            `json:"autoHealing"`
}

func NewHealthMonitor(service *SelfHealingService) *HealthMonitor {
	return &HealthMonitor{
		service:    service,
		k8sClient:  service.k8sClient,
		startTime:  time.Now(),
		healthData: make(map[string]*HealthStatus),
		logger:     service.logger,
		stopChan:   make(chan struct{}),
	}
}

func (hm *HealthMonitor) Start() {
	hm.logger.Info("🔍 Starting Health Monitor...")
	
	ticker := time.NewTicker(hm.service.config.HealthCheckInterval)
	defer ticker.Stop()

	for {
		select {
		case <-ticker.C:
			hm.performHealthChecks()
		case <-hm.stopChan:
			hm.logger.Info("🛑 Health Monitor stopped")
			return
		}
	}
}

func (hm *HealthMonitor) Stop() {
	close(hm.stopChan)
}

func (hm *HealthMonitor) performHealthChecks() {
	hm.logger.Debug("Performing health checks...")

	// Check Kubernetes cluster health
	hm.checkKubernetesHealth()

	// Check orchestrator health
	hm.checkOrchestratorHealth()

	// Check AI predictor health
	hm.checkAIPredictorHealth()

	// Check WASM runtime health
	hm.checkWasmRuntimeHealth()

	// Check dashboard health
	hm.checkDashboardHealth()

	// Perform auto-healing if enabled
	if hm.service.config.AutoHealing {
		hm.performAutoHealing()
	}
}

func (hm *HealthMonitor) checkKubernetesHealth() {
	status := &HealthStatus{
		Component: "kubernetes",
		LastCheck: time.Now(),
		Metrics:   make(map[string]float64),
	}

	// Check API server
	_, err := hm.k8sClient.CoreV1().Nodes().List(context.Background(), metav1.ListOptions{})
	if err != nil {
		status.Status = "unhealthy"
		status.Score = 0.0
		status.Issues = append(status.Issues, fmt.Sprintf("API server error: %v", err))
	} else {
		status.Status = "healthy"
		status.Score = 95.0
	}

	// Get node metrics
	nodes, err := hm.k8sClient.CoreV1().Nodes().List(context.Background(), metav1.ListOptions{})
	if err == nil {
		status.Metrics["total_nodes"] = float64(len(nodes.Items))
		
		readyNodes := 0
		for _, node := range nodes.Items {
			for _, condition := range node.Status.Conditions {
				if condition.Type == "Ready" && condition.Status == "True" {
					readyNodes++
					break
				}
			}
		}
		status.Metrics["ready_nodes"] = float64(readyNodes)
		status.Metrics["node_health_ratio"] = float64(readyNodes) / float64(len(nodes.Items))
	}

	// Get pod metrics
	pods, err := hm.k8sClient.CoreV1().Pods("").List(context.Background(), metav1.ListOptions{})
	if err == nil {
		status.Metrics["total_pods"] = float64(len(pods.Items))
		
		runningPods := 0
		for _, pod := range pods.Items {
			if pod.Status.Phase == "Running" {
				runningPods++
			}
		}
		status.Metrics["running_pods"] = float64(runningPods)
		status.Metrics["pod_health_ratio"] = float64(runningPods) / float64(len(pods.Items))
	}

	hm.updateHealthStatus(status)
}

func (hm *HealthMonitor) checkOrchestratorHealth() {
	status := &HealthStatus{
		Component: "orchestrator",
		LastCheck: time.Now(),
		Metrics:   make(map[string]float64),
	}

	// Check orchestrator health endpoint
	resp, err := http.Get("http://localhost:8080/health")
	if err != nil {
		status.Status = "unhealthy"
		status.Score = 0.0
		status.Issues = append(status.Issues, fmt.Sprintf("Connection error: %v", err))
	} else {
		defer resp.Body.Close()
		
		if resp.StatusCode == http.StatusOK {
			status.Status = "healthy"
			status.Score = 90.0
		} else {
			status.Status = "degraded"
			status.Score = 50.0
			status.Issues = append(status.Issues, fmt.Sprintf("HTTP %d", resp.StatusCode))
		}
	}

	hm.updateHealthStatus(status)
}

func (hm *HealthMonitor) checkAIPredictorHealth() {
	status := &HealthStatus{
		Component: "ai_predictor",
		LastCheck: time.Now(),
		Metrics:   make(map[string]float64),
	}

	// Check AI predictor health endpoint
	resp, err := http.Get("http://localhost:8000/health")
	if err != nil {
		status.Status = "unhealthy"
		status.Score = 0.0
		status.Issues = append(status.Issues, fmt.Sprintf("Connection error: %v", err))
	} else {
		defer resp.Body.Close()
		
		if resp.StatusCode == http.StatusOK {
			status.Status = "healthy"
			status.Score = 85.0
		} else {
			status.Status = "degraded"
			status.Score = 40.0
			status.Issues = append(status.Issues, fmt.Sprintf("HTTP %d", resp.StatusCode))
		}
	}

	hm.updateHealthStatus(status)
}

func (hm *HealthMonitor) checkWasmRuntimeHealth() {
	status := &HealthStatus{
		Component: "wasm_runtime",
		LastCheck: time.Now(),
		Metrics:   make(map[string]float64),
	}

	// Check WASM runtime health endpoint
	resp, err := http.Get("http://localhost:8080/health")
	if err != nil {
		status.Status = "unhealthy"
		status.Score = 0.0
		status.Issues = append(status.Issues, fmt.Sprintf("Connection error: %v", err))
	} else {
		defer resp.Body.Close()
		
		if resp.StatusCode == http.StatusOK {
			status.Status = "healthy"
			status.Score = 88.0
		} else {
			status.Status = "degraded"
			status.Score = 45.0
			status.Issues = append(status.Issues, fmt.Sprintf("HTTP %d", resp.StatusCode))
		}
	}

	hm.updateHealthStatus(status)
}

func (hm *HealthMonitor) checkDashboardHealth() {
	status := &HealthStatus{
		Component: "dashboard",
		LastCheck: time.Now(),
		Metrics:   make(map[string]float64),
	}

	// Check dashboard health endpoint
	resp, err := http.Get("http://localhost:3000/health")
	if err != nil {
		status.Status = "unhealthy"
		status.Score = 0.0
		status.Issues = append(status.Issues, fmt.Sprintf("Connection error: %v", err))
	} else {
		defer resp.Body.Close()
		
		if resp.StatusCode == http.StatusOK {
			status.Status = "healthy"
			status.Score = 92.0
		} else {
			status.Status = "degraded"
			status.Score = 60.0
			status.Issues = append(status.Issues, fmt.Sprintf("HTTP %d", resp.StatusCode))
		}
	}

	hm.updateHealthStatus(status)
}

func (hm *HealthMonitor) updateHealthStatus(status *HealthStatus) {
	hm.mu.Lock()
	defer hm.mu.Unlock()
	
	hm.healthData[status.Component] = status
	
	// Generate recommendations based on health status
	status.Recommendations = hm.generateRecommendations(status)
	
	hm.logger.WithFields(logrus.Fields{
		"component": status.Component,
		"status":    status.Status,
		"score":     status.Score,
	}).Debug("Health status updated")
}

func (hm *HealthMonitor) generateRecommendations(status *HealthStatus) []string {
	var recommendations []string
	
	switch status.Component {
	case "kubernetes":
		if status.Score < 80.0 {
			recommendations = append(recommendations, "Check node resources and network connectivity")
			recommendations = append(recommendations, "Verify API server configuration")
		}
	case "orchestrator":
		if status.Score < 80.0 {
			recommendations = append(recommendations, "Restart orchestrator service")
			recommendations = append(recommendations, "Check cloud provider credentials")
		}
	case "ai_predictor":
		if status.Score < 80.0 {
			recommendations = append(recommendations, "Restart AI predictor service")
			recommendations = append(recommendations, "Check model files and dependencies")
		}
	case "wasm_runtime":
		if status.Score < 80.0 {
			recommendations = append(recommendations, "Restart WASM runtime service")
			recommendations = append(recommendations, "Check function storage and permissions")
		}
	case "dashboard":
		if status.Score < 80.0 {
			recommendations = append(recommendations, "Restart dashboard service")
			recommendations = append(recommendations, "Check frontend build and dependencies")
		}
	}
	
	return recommendations
}

func (hm *HealthMonitor) GetOverallHealth() map[string]interface{} {
	hm.mu.RLock()
	defer hm.mu.RUnlock()
	
	overallScore := 0.0
	componentCount := 0
	unhealthyComponents := 0
	
	for _, status := range hm.healthData {
		overallScore += status.Score
		componentCount++
		if status.Status != "healthy" {
			unhealthyComponents++
		}
	}
	
	if componentCount > 0 {
		overallScore /= float64(componentCount)
	}
	
	return map[string]interface{}{
		"overall_score":           overallScore,
		"component_count":         componentCount,
		"unhealthy_components":    unhealthyComponents,
		"components":              hm.healthData,
		"last_check":              time.Now(),
		"uptime":                  time.Since(hm.startTime).String(),
	}
}

func (hm *HealthMonitor) CheckComponentHealth(component string) *HealthStatus {
	hm.mu.RLock()
	defer hm.mu.RUnlock()
	
	if status, exists := hm.healthData[component]; exists {
		return status
	}
	
	return &HealthStatus{
		Component: component,
		Status:    "unknown",
		Score:     0.0,
		LastCheck: time.Now(),
		Issues:    []string{"Component not monitored"},
	}
}

func (hm *HealthMonitor) GetAvailableHealingActions() []HealingAction {
	return []HealingAction{
		{
			Name:        "restart_service",
			Description: "Restart a specific service",
			Target:      "service",
			Parameters: map[string]string{
				"service_name": "orchestrator|ai_predictor|wasm_runtime|dashboard",
			},
			Enabled: true,
		},
		{
			Name:        "scale_pods",
			Description: "Scale pods up or down",
			Target:      "kubernetes",
			Parameters: map[string]string{
				"deployment": "deployment_name",
				"replicas":   "number_of_replicas",
			},
			Enabled: true,
		},
		{
			Name:        "clear_cache",
			Description: "Clear service cache",
			Target:      "service",
			Parameters: map[string]string{
				"service_name": "orchestrator|ai_predictor|wasm_runtime",
			},
			Enabled: true,
		},
		{
			Name:        "reset_metrics",
			Description: "Reset service metrics",
			Target:      "service",
			Parameters: map[string]string{
				"service_name": "orchestrator|ai_predictor|wasm_runtime|dashboard",
			},
			Enabled: true,
		},
	}
}

func (hm *HealthMonitor) TriggerHealingAction(action, target string, params map[string]string) *HealingResult {
	startTime := time.Now()
	result := &HealingResult{
		Action:     action,
		Target:     target,
		Timestamp:  startTime,
		Parameters: params,
	}

	hm.logger.WithFields(logrus.Fields{
		"action": action,
		"target": target,
		"params": params,
	}).Info("Triggering healing action")

	switch action {
	case "restart_service":
		result.Success = hm.restartService(target)
		if result.Success {
			result.Message = fmt.Sprintf("Service %s restarted successfully", target)
		} else {
			result.Message = fmt.Sprintf("Failed to restart service %s", target)
		}
		
	case "scale_pods":
		deployment := params["deployment"]
		replicas := params["replicas"]
		result.Success = hm.scalePods(deployment, replicas)
		if result.Success {
			result.Message = fmt.Sprintf("Scaled deployment %s to %s replicas", deployment, replicas)
		} else {
			result.Message = fmt.Sprintf("Failed to scale deployment %s", deployment)
		}
		
	case "clear_cache":
		result.Success = hm.clearCache(target)
		if result.Success {
			result.Message = fmt.Sprintf("Cache cleared for %s", target)
		} else {
			result.Message = fmt.Sprintf("Failed to clear cache for %s", target)
		}
		
	case "reset_metrics":
		result.Success = hm.resetMetrics(target)
		if result.Success {
			result.Message = fmt.Sprintf("Metrics reset for %s", target)
		} else {
			result.Message = fmt.Sprintf("Failed to reset metrics for %s", target)
		}
		
	default:
		result.Success = false
		result.Message = fmt.Sprintf("Unknown healing action: %s", action)
	}

	result.Duration = time.Since(startTime)
	
	hm.logger.WithFields(logrus.Fields{
		"action":    action,
		"target":    target,
		"success":   result.Success,
		"duration":  result.Duration,
		"message":   result.Message,
	}).Info("Healing action completed")

	return result
}

func (hm *HealthMonitor) restartService(serviceName string) bool {
	// Mock implementation - in real scenario, you'd use systemd, docker, or k8s
	hm.logger.Infof("Mock: Restarting service %s", serviceName)
	return true
}

func (hm *HealthMonitor) scalePods(deployment, replicas string) bool {
	// Mock implementation - in real scenario, you'd use k8s client
	hm.logger.Infof("Mock: Scaling deployment %s to %s replicas", deployment, replicas)
	return true
}

func (hm *HealthMonitor) clearCache(serviceName string) bool {
	// Mock implementation - in real scenario, you'd clear actual caches
	hm.logger.Infof("Mock: Clearing cache for %s", serviceName)
	return true
}

func (hm *HealthMonitor) resetMetrics(serviceName string) bool {
	// Mock implementation - in real scenario, you'd reset actual metrics
	hm.logger.Infof("Mock: Resetting metrics for %s", serviceName)
	return true
}

func (hm *HealthMonitor) performAutoHealing() {
	hm.mu.RLock()
	healthData := make(map[string]*HealthStatus)
	for k, v := range hm.healthData {
		healthData[k] = v
	}
	hm.mu.RUnlock()

	for component, status := range healthData {
		if status.Score < 50.0 && status.Status != "healthy" {
			hm.logger.WithFields(logrus.Fields{
				"component": component,
				"score":     status.Score,
				"status":    status.Status,
			}).Warn("Auto-healing triggered for unhealthy component")

			// Trigger appropriate healing action
			hm.TriggerHealingAction("restart_service", component, nil)
		}
	}
}

func (hm *HealthMonitor) GetHealingStatus() *HealingStatus {
	// Mock implementation - in real scenario, you'd track actual healing actions
	return &HealingStatus{
		TotalActions:      10,
		SuccessfulActions: 8,
		FailedActions:     2,
		AutoHealing:       hm.service.config.AutoHealing,
	}
}

func (hm *HealthMonitor) GetMetrics() map[string]interface{} {
	hm.mu.RLock()
	defer hm.mu.RUnlock()

	metrics := make(map[string]interface{})
	metrics["uptime_seconds"] = time.Since(hm.startTime).Seconds()
	metrics["total_components"] = len(hm.healthData)
	
	healthyCount := 0
	totalScore := 0.0
	for _, status := range hm.healthData {
		if status.Status == "healthy" {
			healthyCount++
		}
		totalScore += status.Score
	}
	
	metrics["healthy_components"] = healthyCount
	metrics["average_health_score"] = totalScore / float64(len(hm.healthData))
	
	return metrics
}
