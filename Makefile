# Makefile for Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure
# PFE Project - Cloud and Virtualization Engineering

.PHONY: help setup build test deploy clean dev local-setup test-all test-orchestrator test-ai-predictor test-wasm-runtime test-self-healing test-dashboard capture-screenshots deploy-local

# Configuration
PROJECT_NAME := multi-cloud-infra
VERSION := 1.0.0
DOCKER_REGISTRY := localhost:5000

# Component directories
ORCHESTRATOR_DIR := orchestrator
AI_PREDICTOR_DIR := ai_predictor
WASM_RUNTIME_DIR := wasm_runtime
SELF_HEALING_DIR := self_healing
DASHBOARD_DIR := dashboard
INFRASTRUCTURE_DIR := infrastructure
LOCAL_SETUP_DIR := local_setup

# Colors for output
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
BLUE := \033[0;34m
NC := \033[0m # No Color

# Default target
.DEFAULT_GOAL := help

help: ## Show this help message
	@echo "$(BLUE)Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure$(NC)"
	@echo "$(BLUE)============================================================$(NC)"
	@echo ""
	@echo "$(GREEN)Available targets:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)Quick start:$(NC)"
	@echo "  make setup        # Initial setup and dependencies"
	@echo "  make build        # Build all components"
	@echo "  make test-all     # Run all tests"
	@echo "  make deploy-local # Deploy to local Minikube"
	@echo ""

setup: ## Initial project setup and dependency installation
	@echo "$(GREEN)Setting up project dependencies...$(NC)"
	@echo "$(YELLOW)Installing Go dependencies...$(NC)"
	cd $(ORCHESTRATOR_DIR) && go mod tidy
	cd $(SELF_HEALING_DIR) && go mod tidy
	@echo "$(YELLOW)Installing Python dependencies...$(NC)"
	cd $(AI_PREDICTOR_DIR) && pip install -r requirements.txt
	@echo "$(YELLOW)Installing Rust dependencies...$(NC)"
	cd $(WASM_RUNTIME_DIR) && cargo build
	@echo "$(YELLOW)Installing Node.js dependencies...$(NC)"
	cd $(DASHBOARD_DIR) && npm install
	@echo "$(GREEN)Setup complete!$(NC)"

build: ## Build all project components
	@echo "$(GREEN)Building all components...$(NC)"
	@echo "$(YELLOW)Building Orchestrator (Go)...$(NC)"
	cd $(ORCHESTRATOR_DIR) && go build -o bin/orchestrator .
	@echo "$(YELLOW)Building Self-Healing (Go)...$(NC)"
	cd $(SELF_HEALING_DIR) && go build -o bin/self-healing .
	@echo "$(YELLOW)Building AI Predictor (Python)...$(NC)"
	cd $(AI_PREDICTOR_DIR) && python -m py_compile main.py
	@echo "$(YELLOW)Building WASM Runtime (Rust)...$(NC)"
	cd $(WASM_RUNTIME_DIR) && cargo build --release
	@echo "$(YELLOW)Building Dashboard (React)...$(NC)"
	cd $(DASHBOARD_DIR) && npm run build
	@echo "$(GREEN)All components built successfully!$(NC)"

test-all: ## Run all tests across all components
	@echo "$(GREEN)Running comprehensive test suite...$(NC)"
	@$(MAKE) test-orchestrator
	@$(MAKE) test-ai-predictor
	@$(MAKE) test-wasm-runtime
	@$(MAKE) test-self-healing
	@$(MAKE) test-dashboard
	@$(MAKE) test-local-env
	@echo "$(GREEN)All tests completed!$(NC)"

test-orchestrator: ## Test the Go-based orchestrator
	@echo "$(YELLOW)Testing Orchestrator...$(NC)"
	cd $(ORCHESTRATOR_DIR) && go test -v ./...
	@echo "$(GREEN)Orchestrator tests passed!$(NC)"

test-ai-predictor: ## Test the Python-based AI predictor
	@echo "$(YELLOW)Testing AI Predictor...$(NC)"
	cd $(AI_PREDICTOR_DIR) && python -m pytest tests/ -v
	@echo "$(GREEN)AI Predictor tests passed!$(NC)"

test-wasm-runtime: ## Test the Rust-based WASM runtime
	@echo "$(YELLOW)Testing WASM Runtime...$(NC)"
	cd $(WASM_RUNTIME_DIR) && cargo test
	@echo "$(GREEN)WASM Runtime tests passed!$(NC)"

test-self-healing: ## Test the Go-based self-healing component
	@echo "$(YELLOW)Testing Self-Healing...$(NC)"
	cd $(SELF_HEALING_DIR) && go test -v ./...
	@echo "$(GREEN)Self-Healing tests passed!$(NC)"

test-dashboard: ## Test the React-based dashboard
	@echo "$(YELLOW)Testing Dashboard...$(NC)"
	cd $(DASHBOARD_DIR) && npm test -- --watchAll=false
	@echo "$(GREEN)Dashboard tests passed!$(NC)"

test-local-env: ## Test local development environment
	@echo "$(YELLOW)Testing local environment...$(NC)"
	cd $(LOCAL_SETUP_DIR) && make test-env-windows
	@echo "$(GREEN)Local environment tests passed!$(NC)"

deploy-local: ## Deploy all components to local Minikube
	@echo "$(GREEN)Deploying to local Minikube...$(NC)"
	@echo "$(YELLOW)Starting Minikube...$(NC)"
	minikube start --profile=pfe-project
	@echo "$(YELLOW)Deploying infrastructure...$(NC)"
	cd $(INFRASTRUCTURE_DIR) && terraform init && terraform apply -auto-approve
	@echo "$(YELLOW)Deploying Kubernetes manifests...$(NC)"
	kubectl apply -f config/k8s/
	@echo "$(YELLOW)Deploying components...$(NC)"
	@$(MAKE) deploy-orchestrator
	@$(MAKE) deploy-ai-predictor
	@$(MAKE) deploy-wasm-runtime
	@$(MAKE) deploy-self-healing
	@$(MAKE) deploy-dashboard
	@echo "$(GREEN)Local deployment complete!$(NC)"
	@echo "$(YELLOW)Access services:$(NC)"
	@echo "  Dashboard: http://localhost:3000"
	@echo "  Grafana: http://localhost:3001"
	@echo "  Prometheus: http://localhost:9090"

deploy-orchestrator: ## Deploy orchestrator to Kubernetes
	@echo "$(YELLOW)Deploying Orchestrator...$(NC)"
	kubectl apply -f $(ORCHESTRATOR_DIR)/k8s/
	@echo "$(GREEN)Orchestrator deployed!$(NC)"

deploy-ai-predictor: ## Deploy AI predictor to Kubernetes
	@echo "$(YELLOW)Deploying AI Predictor...$(NC)"
	kubectl apply -f $(AI_PREDICTOR_DIR)/k8s/
	@echo "$(GREEN)AI Predictor deployed!$(NC)"

deploy-wasm-runtime: ## Deploy WASM runtime to Kubernetes
	@echo "$(YELLOW)Deploying WASM Runtime...$(NC)"
	kubectl apply -f $(WASM_RUNTIME_DIR)/k8s/
	@echo "$(GREEN)WASM Runtime deployed!$(NC)"

deploy-self-healing: ## Deploy self-healing to Kubernetes
	@echo "$(YELLOW)Deploying Self-Healing...$(NC)"
	kubectl apply -f $(SELF_HEALING_DIR)/k8s/
	@echo "$(GREEN)Self-Healing deployed!$(NC)"

deploy-dashboard: ## Deploy dashboard to Kubernetes
	@echo "$(YELLOW)Deploying Dashboard...$(NC)"
	kubectl apply -f $(DASHBOARD_DIR)/k8s/
	@echo "$(GREEN)Dashboard deployed!$(NC)"

dev: ## Start development environment
	@echo "$(GREEN)Starting development environment...$(NC)"
	@$(MAKE) local-setup
	@echo "$(YELLOW)Starting component development servers...$(NC)"
	@echo "$(YELLOW)Orchestrator:$(NC) cd $(ORCHESTRATOR_DIR) && go run main.go"
	@echo "$(YELLOW)AI Predictor:$(NC) cd $(AI_PREDICTOR_DIR) && python main.py"
	@echo "$(YELLOW)WASM Runtime:$(NC) cd $(WASM_RUNTIME_DIR) && cargo run"
	@echo "$(YELLOW)Self-Healing:$(NC) cd $(SELF_HEALING_DIR) && go run main.go"
	@echo "$(YELLOW)Dashboard:$(NC) cd $(DASHBOARD_DIR) && npm start"
	@echo "$(GREEN)Development environment ready!$(NC)"

local-setup: ## Setup local development environment
	@echo "$(GREEN)Setting up local environment...$(NC)"
	cd $(LOCAL_SETUP_DIR) && docker-compose up -d
	@echo "$(YELLOW)Starting Minikube...$(NC)"
	minikube start --profile=pfe-project
	@echo "$(GREEN)Local environment ready!$(NC)"

capture-screenshots: ## Capture screenshots of web interfaces
	@echo "$(GREEN)Capturing screenshots...$(NC)"
	cd $(LOCAL_SETUP_DIR) && powershell -ExecutionPolicy Bypass -File capture_screenshots.ps1
	@echo "$(GREEN)Screenshots saved to $(LOCAL_SETUP_DIR)/test_output/$(NC)"

diagnose: ## Run port diagnosis
	@echo "$(GREEN)Running port diagnosis...$(NC)"
	cd $(LOCAL_SETUP_DIR) && powershell -ExecutionPolicy Bypass -File diagnose_port.ps1 1080
	@echo "$(GREEN)Diagnosis complete!$(NC)"

logs: ## Show logs for all components
	@echo "$(GREEN)Fetching component logs...$(NC)"
	@echo "$(YELLOW)Orchestrator logs:$(NC)"
	kubectl logs -l app=orchestrator --tail=50
	@echo "$(YELLOW)AI Predictor logs:$(NC)"
	kubectl logs -l app=ai-predictor --tail=50
	@echo "$(YELLOW)WASM Runtime logs:$(NC)"
	kubectl logs -l app=wasm-runtime --tail=50
	@echo "$(YELLOW)Self-Healing logs:$(NC)"
	kubectl logs -l app=self-healing --tail=50
	@echo "$(YELLOW)Dashboard logs:$(NC)"
	kubectl logs -l app=dashboard --tail=50

status: ## Show status of all components
	@echo "$(GREEN)Component Status:$(NC)"
	@echo "$(YELLOW)Kubernetes pods:$(NC)"
	kubectl get pods --all-namespaces
	@echo "$(YELLOW)Kubernetes services:$(NC)"
	kubectl get services --all-namespaces
	@echo "$(YELLOW)Docker containers:$(NC)"
	docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

clean: ## Clean up all build artifacts and containers
	@echo "$(GREEN)Cleaning up...$(NC)"
	@echo "$(YELLOW)Stopping Docker containers...$(NC)"
	cd $(LOCAL_SETUP_DIR) && docker-compose down
	@echo "$(YELLOW)Stopping Minikube...$(NC)"
	minikube stop --profile=pfe-project
	@echo "$(YELLOW)Cleaning build artifacts...$(NC)"
	find . -name "bin" -type d -exec rm -rf {} + 2>/dev/null || true
	find . -name "node_modules" -type d -exec rm -rf {} + 2>/dev/null || true
	find . -name "target" -type d -exec rm -rf {} + 2>/dev/null || true
	find . -name "__pycache__" -type d -exec rm -rf {} + 2>/dev/null || true
	@echo "$(GREEN)Cleanup complete!$(NC)"

lint: ## Run linting for all components
	@echo "$(GREEN)Running linting...$(NC)"
	@echo "$(YELLOW)Linting Go code...$(NC)"
	cd $(ORCHESTRATOR_DIR) && golangci-lint run
	cd $(SELF_HEALING_DIR) && golangci-lint run
	@echo "$(YELLOW)Linting Python code...$(NC)"
	cd $(AI_PREDICTOR_DIR) && flake8 . && black --check .
	@echo "$(YELLOW)Linting Rust code...$(NC)"
	cd $(WASM_RUNTIME_DIR) && cargo clippy
	@echo "$(YELLOW)Linting JavaScript code...$(NC)"
	cd $(DASHBOARD_DIR) && npm run lint
	@echo "$(GREEN)Linting complete!$(NC)"

security-scan: ## Run security scans
	@echo "$(GREEN)Running security scans...$(NC)"
	@echo "$(YELLOW)Scanning Go dependencies...$(NC)"
	cd $(ORCHESTRATOR_DIR) && gosec ./...
	cd $(SELF_HEALING_DIR) && gosec ./...
	@echo "$(YELLOW)Scanning Python dependencies...$(NC)"
	cd $(AI_PREDICTOR_DIR) && safety check
	@echo "$(YELLOW)Scanning Node.js dependencies...$(NC)"
	cd $(DASHBOARD_DIR) && npm audit
	@echo "$(GREEN)Security scans complete!$(NC)"

demo: ## Run the demo environment
	@echo "$(GREEN)Starting demo environment...$(NC)"
	cd demo && docker-compose up -d
	@echo "$(GREEN)Demo environment ready!$(NC)"
	@echo "$(YELLOW)Demo URLs:$(NC)"
	@echo "  Demo Dashboard: http://localhost:8080"
	@echo "  Demo API: http://localhost:8081"

docs: ## Generate documentation
	@echo "$(GREEN)Generating documentation...$(NC)"
	@echo "$(YELLOW)Generating API documentation...$(NC)"
	cd $(DASHBOARD_DIR) && npm run docs
	@echo "$(YELLOW)Generating architecture diagrams...$(NC)"
	cd docs && mermaid-cli -i architecture.mmd -o architecture.png
	@echo "$(GREEN)Documentation generated!$(NC)"

# Windows-specific targets
test-env-windows: ## Test local environment (Windows)
	@echo "$(GREEN)Testing local environment (Windows)...$(NC)"
	cd $(LOCAL_SETUP_DIR) && powershell -ExecutionPolicy Bypass -File test_local_env.ps1

# Development convenience targets
watch: ## Watch for changes and rebuild
	@echo "$(GREEN)Watching for changes...$(NC)"
	@echo "$(YELLOW)Use 'make dev' to start development servers$(NC)"

restart: ## Restart all services
	@echo "$(GREEN)Restarting all services...$(NC)"
	@$(MAKE) clean
	@$(MAKE) local-setup
	@$(MAKE) deploy-local

# Information targets
version: ## Show project version
	@echo "$(GREEN)Project: $(PROJECT_NAME)$(NC)"
	@echo "$(GREEN)Version: $(VERSION)$(NC)"

info: ## Show project information
	@echo "$(BLUE)Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure$(NC)"
	@echo "$(BLUE)============================================================$(NC)"
	@echo "$(GREEN)Project: $(PROJECT_NAME)$(NC)"
	@echo "$(GREEN)Version: $(VERSION)$(NC)"
	@echo "$(GREEN)Components:$(NC)"
	@echo "  - Orchestrator (Go/Kubernetes)"
	@echo "  - AI Predictor (Python/TensorFlow)"
	@echo "  - WASM Runtime (Rust/Wasmtime)"
	@echo "  - Self-Healing (Go/Chaos Engineering)"
	@echo "  - Dashboard (React/TypeScript)"
	@echo "  - Infrastructure (Terraform)"
	@echo "$(GREEN)Quick commands:$(NC)"
	@echo "  make setup        # Initial setup"
	@echo "  make build        # Build all components"
	@echo "  make test-all     # Run all tests"
	@echo "  make deploy-local # Deploy to local environment"
	@echo "  make demo         # Run demo environment"
