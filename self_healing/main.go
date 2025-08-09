// Self-Healing Component
// PFE Project - Cloud and Virtualization Engineering
//
// This component provides chaos engineering and self-healing capabilities
// for the multi-cloud infrastructure.

package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"

	"github.com/gorilla/mux"
	"github.com/sirupsen/logrus"
	"k8s.io/client-go/kubernetes"
	"k8s.io/client-go/rest"
	"k8s.io/client-go/tools/clientcmd"
)

// HealthStatus represents the health status of a component
type HealthStatus struct {
	Component   string            `json:"component"`
	Status      string            `json:"status"`
	Score       float64           `json:"score"`
	LastCheck   time.Time         `json:"lastCheck"`
	Issues      []string          `json:"issues,omitempty"`
	Metrics     map[string]float64 `json:"metrics,omitempty"`
	Recommendations []string      `json:"recommendations,omitempty"`
}

// ChaosExperiment represents a chaos engineering experiment
type ChaosExperiment struct {
	ID          string            `json:"id"`
	Name        string            `json:"name"`
	Description string            `json:"description"`
	Type        string            `json:"type"`
	Status      string            `json:"status"`
	Target      string            `json:"target"`
	Parameters  map[string]string `json:"parameters"`
	CreatedAt   time.Time         `json:"createdAt"`
	StartedAt   *time.Time        `json:"startedAt,omitempty"`
	EndedAt     *time.Time        `json:"endedAt,omitempty"`
	Results     *ChaosResult      `json:"results,omitempty"`
}

// ChaosResult represents the results of a chaos experiment
type ChaosResult struct {
	Success     bool              `json:"success"`
	Duration    time.Duration     `json:"duration"`
	Impact      string            `json:"impact"`
	RecoveryTime time.Duration    `json:"recoveryTime"`
	Metrics     map[string]float64 `json:"metrics"`
	Errors      []string          `json:"errors,omitempty"`
}

// SelfHealingService represents the main self-healing service
type SelfHealingService struct {
	k8sClient    *kubernetes.Clientset
	healthMonitor *HealthMonitor
	chaosEngine  *ChaosEngine
	router       *mux.Router
	logger       *logrus.Logger
	config       *Config
}

// Config holds the configuration for the self-healing service
type Config struct {
	Port            int           `json:"port"`
	HealthCheckInterval time.Duration `json:"healthCheckInterval"`
	ChaosEnabled    bool          `json:"chaosEnabled"`
	AutoHealing     bool          `json:"autoHealing"`
	LogLevel        string        `json:"logLevel"`
}

func main() {
	// Initialize logger
	logger := logrus.New()
	logger.SetFormatter(&logrus.JSONFormatter{})
	logger.SetLevel(logrus.InfoLevel)

	logger.Info("🚀 Starting Self-Healing Service...")

	// Load configuration
	config := loadConfig()

	// Set log level
	if level, err := logrus.ParseLevel(config.LogLevel); err == nil {
		logger.SetLevel(level)
	}

	// Initialize Kubernetes client
	k8sClient, err := initK8sClient()
	if err != nil {
		logger.Fatalf("Failed to initialize Kubernetes client: %v", err)
	}

	// Create self-healing service
	service := &SelfHealingService{
		k8sClient: k8sClient,
		router:    mux.NewRouter(),
		logger:    logger,
		config:    config,
	}

	// Initialize components
	service.healthMonitor = NewHealthMonitor(service)
	service.chaosEngine = NewChaosEngine(service)

	// Setup routes
	service.setupRoutes()

	// Start health monitoring
	go service.healthMonitor.Start()

	// Start chaos engine if enabled
	if config.ChaosEnabled {
		go service.chaosEngine.Start()
	}

	// Start HTTP server
	server := &http.Server{
		Addr:    fmt.Sprintf(":%d", config.Port),
		Handler: service.router,
	}

	// Graceful shutdown
	go func() {
		sigChan := make(chan os.Signal, 1)
		signal.Notify(sigChan, syscall.SIGINT, syscall.SIGTERM)
		<-sigChan

		logger.Info("🛑 Shutting down Self-Healing Service...")
		
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()

		if err := server.Shutdown(ctx); err != nil {
			logger.Errorf("Error during server shutdown: %v", err)
		}
	}()

	logger.Infof("🌐 Self-Healing Service listening on port %d", config.Port)
	if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		logger.Fatalf("Failed to start server: %v", err)
	}
}

func (s *SelfHealingService) setupRoutes() {
	// Health endpoints
	s.router.HandleFunc("/health", s.healthHandler).Methods("GET")
	s.router.HandleFunc("/health/status", s.getHealthStatusHandler).Methods("GET")
	s.router.HandleFunc("/health/check/{component}", s.checkComponentHealthHandler).Methods("POST")

	// Chaos engineering endpoints
	s.router.HandleFunc("/chaos/experiments", s.listExperimentsHandler).Methods("GET")
	s.router.HandleFunc("/chaos/experiments", s.createExperimentHandler).Methods("POST")
	s.router.HandleFunc("/chaos/experiments/{id}", s.getExperimentHandler).Methods("GET")
	s.router.HandleFunc("/chaos/experiments/{id}/start", s.startExperimentHandler).Methods("POST")
	s.router.HandleFunc("/chaos/experiments/{id}/stop", s.stopExperimentHandler).Methods("POST")

	// Self-healing endpoints
	s.router.HandleFunc("/healing/actions", s.listHealingActionsHandler).Methods("GET")
	s.router.HandleFunc("/healing/actions", s.triggerHealingActionHandler).Methods("POST")
	s.router.HandleFunc("/healing/status", s.getHealingStatusHandler).Methods("GET")

	// Metrics endpoints
	s.router.HandleFunc("/metrics", s.getMetricsHandler).Methods("GET")
}

func (s *SelfHealingService) healthHandler(w http.ResponseWriter, r *http.Request) {
	response := map[string]interface{}{
		"status":    "healthy",
		"service":   "self-healing",
		"timestamp": time.Now().UTC(),
		"uptime":    time.Since(s.healthMonitor.startTime).String(),
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(response)
}

func (s *SelfHealingService) getHealthStatusHandler(w http.ResponseWriter, r *http.Request) {
	status := s.healthMonitor.GetOverallHealth()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(status)
}

func (s *SelfHealingService) checkComponentHealthHandler(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	component := vars["component"]

	status := s.healthMonitor.CheckComponentHealth(component)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(status)
}

func (s *SelfHealingService) listExperimentsHandler(w http.ResponseWriter, r *http.Request) {
	experiments := s.chaosEngine.ListExperiments()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(experiments)
}

func (s *SelfHealingService) createExperimentHandler(w http.ResponseWriter, r *http.Request) {
	var experiment ChaosExperiment
	if err := json.NewDecoder(r.Body).Decode(&experiment); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	createdExperiment := s.chaosEngine.CreateExperiment(&experiment)
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(createdExperiment)
}

func (s *SelfHealingService) getExperimentHandler(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	experiment := s.chaosEngine.GetExperiment(id)
	if experiment == nil {
		http.Error(w, "Experiment not found", http.StatusNotFound)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(experiment)
}

func (s *SelfHealingService) startExperimentHandler(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	if err := s.chaosEngine.StartExperiment(id); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(map[string]string{"status": "started"})
}

func (s *SelfHealingService) stopExperimentHandler(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	if err := s.chaosEngine.StopExperiment(id); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(map[string]string{"status": "stopped"})
}

func (s *SelfHealingService) listHealingActionsHandler(w http.ResponseWriter, r *http.Request) {
	actions := s.healthMonitor.GetAvailableHealingActions()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(actions)
}

func (s *SelfHealingService) triggerHealingActionHandler(w http.ResponseWriter, r *http.Request) {
	var request struct {
		Action   string            `json:"action"`
		Target   string            `json:"target"`
		Params   map[string]string `json:"params,omitempty"`
	}

	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	result := s.healthMonitor.TriggerHealingAction(request.Action, request.Target, request.Params)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(result)
}

func (s *SelfHealingService) getHealingStatusHandler(w http.ResponseWriter, r *http.Request) {
	status := s.healthMonitor.GetHealingStatus()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(status)
}

func (s *SelfHealingService) getMetricsHandler(w http.ResponseWriter, r *http.Request) {
	metrics := s.healthMonitor.GetMetrics()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(metrics)
}

func loadConfig() *Config {
	// Default configuration
	config := &Config{
		Port:               8080,
		HealthCheckInterval: 30 * time.Second,
		ChaosEnabled:       true,
		AutoHealing:        true,
		LogLevel:           "info",
	}

	// TODO: Load from environment variables or config file
	return config
}

func initK8sClient() (*kubernetes.Clientset, error) {
	// Try in-cluster config first
	if config, err := rest.InClusterConfig(); err == nil {
		return kubernetes.NewForConfig(config)
	}

	// Fall back to kubeconfig file
	kubeconfig := os.Getenv("KUBECONFIG")
	if kubeconfig == "" {
		kubeconfig = os.Getenv("HOME") + "/.kube/config"
	}

	config, err := clientcmd.BuildConfigFromFlags("", kubeconfig)
	if err != nil {
		return nil, fmt.Errorf("failed to load kubeconfig: %v", err)
	}

	return kubernetes.NewForConfig(config)
}
