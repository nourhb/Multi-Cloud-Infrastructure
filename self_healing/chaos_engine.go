package main

import (
	"context"
	"encoding/json"
	"fmt"
	"math/rand"
	"sync"
	"time"

	"github.com/sirupsen/logrus"
	"k8s.io/client-go/kubernetes"
)

// ChaosEngine manages chaos experiments and fault injection
type ChaosEngine struct {
	k8sClient    kubernetes.Interface
	logger       *logrus.Logger
	experiments  map[string]*ChaosExperiment
	mu           sync.RWMutex
	service      *SelfHealingService
}

// ChaosExperiment represents a chaos experiment configuration
type ChaosExperiment struct {
	ID          string                 `json:"id"`
	Name        string                 `json:"name"`
	Description string                 `json:"description"`
	Type        string                 `json:"type"` // pod-failure, network-latency, cpu-stress, memory-stress
	Target      string                 `json:"target"` // namespace, pod, node
	Parameters  map[string]interface{} `json:"parameters"`
	Status      string                 `json:"status"` // pending, running, completed, failed
	Created     time.Time              `json:"created"`
	Started     *time.Time             `json:"started,omitempty"`
	Completed   *time.Time             `json:"completed,omitempty"`
	Results     *ChaosResult           `json:"results,omitempty"`
}

// ChaosResult contains the results of a chaos experiment
type ChaosResult struct {
	Success     bool                   `json:"success"`
	Duration    time.Duration          `json:"duration"`
	Impact      string                 `json:"impact"` // low, medium, high, critical
	Metrics     map[string]interface{} `json:"metrics"`
	RecoveryTime time.Duration         `json:"recovery_time"`
	Notes       string                 `json:"notes"`
}

// NewChaosEngine creates a new chaos engine instance
func NewChaosEngine(service *SelfHealingService) *ChaosEngine {
	return &ChaosEngine{
		k8sClient:   service.k8sClient,
		logger:      service.logger,
		experiments: make(map[string]*ChaosExperiment),
		service:     service,
	}
}

// Start begins the chaos engine
func (ce *ChaosEngine) Start() {
	ce.logger.Info("Starting chaos engine")
	go ce.runBackgroundTasks()
}

// Stop stops the chaos engine
func (ce *ChaosEngine) Stop() {
	ce.logger.Info("Stopping chaos engine")
	ce.mu.Lock()
	defer ce.mu.Unlock()
	
	// Stop all running experiments
	for _, exp := range ce.experiments {
		if exp.Status == "running" {
			ce.stopExperiment(exp.ID)
		}
	}
}

// CreateExperiment creates a new chaos experiment
func (ce *ChaosEngine) CreateExperiment(name, description, expType, target string, parameters map[string]interface{}) (*ChaosExperiment, error) {
	ce.mu.Lock()
	defer ce.mu.Unlock()

	exp := &ChaosExperiment{
		ID:          generateExperimentID(),
		Name:        name,
		Description: description,
		Type:        expType,
		Target:      target,
		Parameters:  parameters,
		Status:      "pending",
		Created:     time.Now(),
	}

	ce.experiments[exp.ID] = exp
	ce.logger.Infof("Created chaos experiment: %s (%s)", exp.ID, exp.Name)
	
	return exp, nil
}

// StartExperiment starts a chaos experiment
func (ce *ChaosEngine) StartExperiment(expID string) error {
	ce.mu.Lock()
	defer ce.mu.Unlock()

	exp, exists := ce.experiments[expID]
	if !exists {
		return fmt.Errorf("experiment %s not found", expID)
	}

	if exp.Status != "pending" {
		return fmt.Errorf("experiment %s is not in pending status", expID)
	}

	exp.Status = "running"
	now := time.Now()
	exp.Started = &now

	ce.logger.Infof("Starting chaos experiment: %s (%s)", expID, exp.Name)

	// Run experiment in background
	go ce.runExperiment(exp)

	return nil
}

// StopExperiment stops a running chaos experiment
func (ce *ChaosEngine) StopExperiment(expID string) error {
	ce.mu.Lock()
	defer ce.mu.Unlock()

	return ce.stopExperiment(expID)
}

// stopExperiment stops an experiment (internal method, assumes lock is held)
func (ce *ChaosEngine) stopExperiment(expID string) error {
	exp, exists := ce.experiments[expID]
	if !exists {
		return fmt.Errorf("experiment %s not found", expID)
	}

	if exp.Status != "running" {
		return fmt.Errorf("experiment %s is not running", expID)
	}

	exp.Status = "completed"
	now := time.Now()
	exp.Completed = &now

	// Calculate results
	duration := exp.Completed.Sub(*exp.Started)
	exp.Results = &ChaosResult{
		Success:      true,
		Duration:     duration,
		Impact:       ce.calculateImpact(exp),
		RecoveryTime: ce.calculateRecoveryTime(exp),
		Metrics:      ce.collectMetrics(exp),
		Notes:        "Experiment stopped manually",
	}

	ce.logger.Infof("Stopped chaos experiment: %s (%s)", expID, exp.Name)
	return nil
}

// GetExperiment retrieves a chaos experiment by ID
func (ce *ChaosEngine) GetExperiment(expID string) (*ChaosExperiment, error) {
	ce.mu.RLock()
	defer ce.mu.RUnlock()

	exp, exists := ce.experiments[expID]
	if !exists {
		return nil, fmt.Errorf("experiment %s not found", expID)
	}

	return exp, nil
}

// ListExperiments returns all chaos experiments
func (ce *ChaosEngine) ListExperiments() []*ChaosExperiment {
	ce.mu.RLock()
	defer ce.mu.RUnlock()

	experiments := make([]*ChaosExperiment, 0, len(ce.experiments))
	for _, exp := range ce.experiments {
		experiments = append(experiments, exp)
	}

	return experiments
}

// runExperiment executes a chaos experiment
func (ce *ChaosEngine) runExperiment(exp *ChaosExperiment) {
	ce.logger.Infof("Running chaos experiment: %s (%s)", exp.ID, exp.Name)

	// Simulate experiment execution based on type
	switch exp.Type {
	case "pod-failure":
		ce.simulatePodFailure(exp)
	case "network-latency":
		ce.simulateNetworkLatency(exp)
	case "cpu-stress":
		ce.simulateCPUStress(exp)
	case "memory-stress":
		ce.simulateMemoryStress(exp)
	default:
		ce.logger.Warnf("Unknown experiment type: %s", exp.Type)
		ce.completeExperiment(exp, false, "Unknown experiment type")
		return
	}

	// Simulate experiment duration
	duration := ce.getExperimentDuration(exp)
	time.Sleep(duration)

	ce.completeExperiment(exp, true, "Experiment completed successfully")
}

// completeExperiment marks an experiment as completed
func (ce *ChaosEngine) completeExperiment(exp *ChaosExperiment, success bool, notes string) {
	ce.mu.Lock()
	defer ce.mu.Unlock()

	exp.Status = "completed"
	now := time.Now()
	exp.Completed = &now

	duration := exp.Completed.Sub(*exp.Started)
	exp.Results = &ChaosResult{
		Success:      success,
		Duration:     duration,
		Impact:       ce.calculateImpact(exp),
		RecoveryTime: ce.calculateRecoveryTime(exp),
		Metrics:      ce.collectMetrics(exp),
		Notes:        notes,
	}

	ce.logger.Infof("Completed chaos experiment: %s (%s) - Success: %v", exp.ID, exp.Name, success)
}

// simulatePodFailure simulates a pod failure experiment
func (ce *ChaosEngine) simulatePodFailure(exp *ChaosExperiment) {
	ce.logger.Infof("Simulating pod failure for target: %s", exp.Target)
	
	// In a real implementation, this would:
	// 1. Find pods matching the target
	// 2. Delete or restart the pods
	// 3. Monitor the impact on the system
	// 4. Track recovery time
	
	// For demo purposes, we just log the action
	time.Sleep(2 * time.Second)
}

// simulateNetworkLatency simulates network latency experiment
func (ce *ChaosEngine) simulateNetworkLatency(exp *ChaosExperiment) {
	ce.logger.Infof("Simulating network latency for target: %s", exp.Target)
	
	// In a real implementation, this would:
	// 1. Apply network policies to add latency
	// 2. Monitor network performance
	// 3. Measure impact on application performance
	
	time.Sleep(3 * time.Second)
}

// simulateCPUStress simulates CPU stress experiment
func (ce *ChaosEngine) simulateCPUStress(exp *ChaosExperiment) {
	ce.logger.Infof("Simulating CPU stress for target: %s", exp.Target)
	
	// In a real implementation, this would:
	// 1. Deploy CPU-intensive workloads
	// 2. Monitor CPU usage and application performance
	// 3. Measure impact on system stability
	
	time.Sleep(2 * time.Second)
}

// simulateMemoryStress simulates memory stress experiment
func (ce *ChaosEngine) simulateMemoryStress(exp *ChaosExperiment) {
	ce.logger.Infof("Simulating memory stress for target: %s", exp.Target)
	
	// In a real implementation, this would:
	// 1. Deploy memory-intensive workloads
	// 2. Monitor memory usage and application performance
	// 3. Measure impact on system stability
	
	time.Sleep(2 * time.Second)
}

// getExperimentDuration returns the duration for an experiment
func (ce *ChaosEngine) getExperimentDuration(exp *ChaosExperiment) time.Duration {
	if duration, ok := exp.Parameters["duration"]; ok {
		if dur, ok := duration.(string); ok {
			if parsed, err := time.ParseDuration(dur); err == nil {
				return parsed
			}
		}
	}
	
	// Default duration based on experiment type
	switch exp.Type {
	case "pod-failure":
		return 30 * time.Second
	case "network-latency":
		return 60 * time.Second
	case "cpu-stress":
		return 45 * time.Second
	case "memory-stress":
		return 45 * time.Second
	default:
		return 30 * time.Second
	}
}

// calculateImpact calculates the impact level of an experiment
func (ce *ChaosEngine) calculateImpact(exp *ChaosExperiment) string {
	// In a real implementation, this would analyze metrics and system behavior
	// For demo purposes, we use a simple heuristic
	
	impact := rand.Intn(4)
	switch impact {
	case 0:
		return "low"
	case 1:
		return "medium"
	case 2:
		return "high"
	default:
		return "critical"
	}
}

// calculateRecoveryTime calculates the recovery time after an experiment
func (ce *ChaosEngine) calculateRecoveryTime(exp *ChaosExperiment) time.Duration {
	// In a real implementation, this would measure actual recovery time
	// For demo purposes, we use a random duration
	return time.Duration(rand.Intn(60)+10) * time.Second
}

// collectMetrics collects metrics during an experiment
func (ce *ChaosEngine) collectMetrics(exp *ChaosExperiment) map[string]interface{} {
	metrics := make(map[string]interface{})
	
	// In a real implementation, this would collect actual metrics
	// For demo purposes, we generate mock metrics
	metrics["cpu_usage"] = rand.Float64() * 100
	metrics["memory_usage"] = rand.Float64() * 100
	metrics["network_latency"] = rand.Float64() * 1000
	metrics["error_rate"] = rand.Float64() * 10
	metrics["response_time"] = rand.Float64() * 500
	
	return metrics
}

// runBackgroundTasks runs background tasks for the chaos engine
func (ce *ChaosEngine) runBackgroundTasks() {
	ticker := time.NewTicker(30 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-ticker.C:
			ce.cleanupCompletedExperiments()
		}
	}
}

// cleanupCompletedExperiments removes old completed experiments
func (ce *ChaosEngine) cleanupCompletedExperiments() {
	ce.mu.Lock()
	defer ce.mu.Unlock()

	cutoff := time.Now().Add(-24 * time.Hour)
	for id, exp := range ce.experiments {
		if exp.Status == "completed" && exp.Completed != nil && exp.Completed.Before(cutoff) {
			delete(ce.experiments, id)
			ce.logger.Infof("Cleaned up old experiment: %s", id)
		}
	}
}

// generateExperimentID generates a unique experiment ID
func generateExperimentID() string {
	return fmt.Sprintf("exp-%d", time.Now().UnixNano())
}

// GetMetrics returns chaos engine metrics
func (ce *ChaosEngine) GetMetrics() map[string]interface{} {
	ce.mu.RLock()
	defer ce.mu.RUnlock()

	metrics := make(map[string]interface{})
	
	total := len(ce.experiments)
	running := 0
	completed := 0
	failed := 0

	for _, exp := range ce.experiments {
		switch exp.Status {
		case "running":
			running++
		case "completed":
			if exp.Results != nil && exp.Results.Success {
				completed++
			} else {
				failed++
			}
		}
	}

	metrics["total_experiments"] = total
	metrics["running_experiments"] = running
	metrics["completed_experiments"] = completed
	metrics["failed_experiments"] = failed
	metrics["success_rate"] = float64(completed) / float64(total+completed+failed) * 100

	return metrics
}
