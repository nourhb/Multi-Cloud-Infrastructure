# Makefile for Local Development Environment
# Multi-Cloud Infrastructure PFE Project

.PHONY: help start stop status test clean build deploy logs setup

# Configuration
PROJECT_NAME := multi-cloud-infra
MINIKUBE_PROFILE := pfe-project
DOCKER_REGISTRY := localhost:5000

# Colors for output
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
NC := \033[0m # No Color

# Default target
help:
	@echo "$(GREEN)Multi-Cloud Infrastructure Local Development$(NC)"
	@echo "================================================"
	@echo ""
	@echo "$(YELLOW)Available targets:$(NC)"
	@echo "  setup     - Initialize local development environment"
	@echo "  start     - Start all services (Minikube + Docker Compose)"
	@echo "  stop      - Stop all services"
	@echo "  status    - Show status of all services"
	@echo "  test      - Run validation tests"
	@echo "  build     - Build Docker images"
	@echo "  deploy    - Deploy to Kubernetes"
	@echo "  logs      - View logs from services"
	@echo "  clean     - Clean up environment"
	@echo "  minikube  - Manage Minikube cluster"
	@echo "  compose   - Manage Docker Compose services"
	@echo ""

# Setup local environment
setup: check-prerequisites
	@echo "$(GREEN)Setting up local development environment...$(NC)"
	@chmod +x minikube_setup.sh
	@chmod +x ../scripts/test_local_env.sh
	@./minikube_setup.sh
	@echo "$(GREEN)Local environment setup complete!$(NC)"

# Start all services
start: start-minikube start-compose
	@echo "$(GREEN)All services started!$(NC)"
	@echo "$(YELLOW)Access URLs:$(NC)"
	@echo "  - Dashboard: http://localhost:3000"
	@echo "  - Grafana: http://localhost:3001 (admin/admin123)"
	@echo "  - Prometheus: http://localhost:9090"
	@echo "  - MinIO Console: http://localhost:9001 (minioadmin/minio123)"
	@echo "  - Kibana: http://localhost:5601"
	@echo "  - Jaeger: http://localhost:16686"
	@echo "  - Vault: http://localhost:8200"

# Stop all services
stop: stop-compose stop-minikube
	@echo "$(GREEN)All services stopped!$(NC)"

# Show status
status:
	@echo "$(GREEN)=== Minikube Status ===$(NC)"
	@./minikube_setup.sh status
	@echo ""
	@echo "$(GREEN)=== Docker Compose Status ===$(NC)"
	@docker-compose ps

# Run validation tests
test: test-env

# Enhanced test environment validation
test-env:
	@echo "$(GREEN)Running enhanced validation tests...$(NC)"
	@mkdir -p test_output
	@../scripts/test_local_env.sh
	@echo "$(GREEN)Test results saved to test_output/test_results.log$(NC)"
	@echo "$(YELLOW)View detailed results: cat test_output/test_results.log$(NC)"

# Windows-specific test environment validation
test-env-windows:
	@echo "$(GREEN)Running Windows validation tests...$(NC)"
	@mkdir -p test_output
	@powershell -ExecutionPolicy Bypass -File test_local_env.ps1
	@echo "$(GREEN)Test results saved to test_output/test_results.log$(NC)"
	@echo "$(YELLOW)View detailed results: Get-Content test_output/test_results.log$(NC)"

# Capture screenshots of web interfaces
capture-screenshots:
	@echo "$(GREEN)Capturing screenshots of web interfaces...$(NC)"
	@mkdir -p test_output
	@powershell -ExecutionPolicy Bypass -File capture_screenshots.ps1
	@echo "$(GREEN)Screenshots saved to test_output/$(NC)"
	@echo "$(YELLOW)View screenshots: test_output/health_endpoint.png, prometheus.png, grafana.png$(NC)"

# Port diagnosis
diagnose:
	@echo "$(GREEN)Running port diagnosis...$(NC)"
	@mkdir -p test_output
	@powershell -ExecutionPolicy Bypass -File diagnose_port.ps1 1080 -Verbose
	@echo "$(GREEN)Diagnosis report saved to test_output/diagnose.log$(NC)"

# Clean up test artifacts
test-clean:
	@echo "$(GREEN)Cleaning up test artifacts...$(NC)"
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) delete -f nginx-pod.yaml 2>/dev/null || true
	@rm -f test_results.log
	@rm -rf test_output
	@echo "$(GREEN)Test cleanup complete!$(NC)"

# Build Docker images
build:
	@echo "$(GREEN)Building Docker images...$(NC)"
	@docker build -t $(DOCKER_REGISTRY)/orchestrator:latest ../orchestrator
	@docker build -t $(DOCKER_REGISTRY)/ai-predictor:latest ../ai_predictor
	@docker build -t $(DOCKER_REGISTRY)/wasm-runtime:latest ../wasm_runtime
	@docker build -t $(DOCKER_REGISTRY)/self-healing:latest ../self_healing
	@docker build -t $(DOCKER_REGISTRY)/dashboard:latest ../dashboard
	@echo "$(GREEN)Docker images built successfully!$(NC)"

# Deploy to Kubernetes
deploy: build
	@echo "$(GREEN)Deploying to Kubernetes...$(NC)"
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) apply -f ../config/k8s/namespace.yml
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) apply -f ../config/k8s/monitoring/
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) apply -f ../config/k8s/services/
	@echo "$(GREEN)Deployment complete!$(NC)"

# View logs
logs:
	@echo "$(GREEN)=== Minikube Logs ===$(NC)"
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) logs -f deployment/orchestrator -n multi-cloud-infra &
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) logs -f deployment/ai-predictor -n multi-cloud-infra &
	@echo "$(GREEN)=== Docker Compose Logs ===$(NC)"
	@docker-compose logs -f

# Clean up environment
clean: stop
	@echo "$(GREEN)Cleaning up environment...$(NC)"
	@./minikube_setup.sh cleanup
	@docker-compose down -v
	@docker system prune -f
	@echo "$(GREEN)Cleanup complete!$(NC)"

# Minikube management
minikube:
	@echo "$(GREEN)Minikube Management$(NC)"
	@echo "Usage: make minikube-<command>"
	@echo ""
	@echo "Commands:"
	@echo "  minikube-start  - Start Minikube cluster"
	@echo "  minikube-stop   - Stop Minikube cluster"
	@echo "  minikube-status - Show cluster status"
	@echo "  minikube-cleanup - Clean up cluster"

minikube-start:
	@./minikube_setup.sh start

minikube-stop:
	@./minikube_setup.sh stop

minikube-status:
	@./minikube_setup.sh status

minikube-cleanup:
	@./minikube_setup.sh cleanup

# Docker Compose management
compose:
	@echo "$(GREEN)Docker Compose Management$(NC)"
	@echo "Usage: make compose-<command>"
	@echo ""
	@echo "Commands:"
	@echo "  compose-start  - Start Docker Compose services"
	@echo "  compose-stop   - Stop Docker Compose services"
	@echo "  compose-status - Show service status"
	@echo "  compose-logs   - View service logs"

compose-start:
	@echo "$(GREEN)Starting Docker Compose services...$(NC)"
	@docker-compose up -d
	@echo "$(GREEN)Docker Compose services started!$(NC)"

compose-stop:
	@echo "$(GREEN)Stopping Docker Compose services...$(NC)"
	@docker-compose down
	@echo "$(GREEN)Docker Compose services stopped!$(NC)"

compose-status:
	@echo "$(GREEN)Docker Compose Status:$(NC)"
	@docker-compose ps

compose-logs:
	@echo "$(GREEN)Docker Compose Logs:$(NC)"
	@docker-compose logs -f

# Helper targets
start-minikube:
	@echo "$(GREEN)Starting Minikube cluster...$(NC)"
	@./minikube_setup.sh start

stop-minikube:
	@echo "$(GREEN)Stopping Minikube cluster...$(NC)"
	@./minikube_setup.sh stop

start-compose:
	@echo "$(GREEN)Starting Docker Compose services...$(NC)"
	@docker-compose up -d

stop-compose:
	@echo "$(GREEN)Stopping Docker Compose services...$(NC)"
	@docker-compose down

# Check prerequisites
check-prerequisites:
	@echo "$(GREEN)Checking prerequisites...$(NC)"
	@command -v docker >/dev/null 2>&1 || { echo "$(RED)Docker is required but not installed.$(NC)"; exit 1; }
	@command -v docker-compose >/dev/null 2>&1 || { echo "$(RED)Docker Compose is required but not installed.$(NC)"; exit 1; }
	@command -v kubectl >/dev/null 2>&1 || { echo "$(RED)kubectl is required but not installed.$(NC)"; exit 1; }
	@command -v minikube >/dev/null 2>&1 || { echo "$(RED)Minikube is required but not installed.$(NC)"; exit 1; }
	@echo "$(GREEN)All prerequisites are satisfied!$(NC)"

# Port forwarding
port-forward:
	@echo "$(GREEN)Setting up port forwarding...$(NC)"
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) port-forward -n multi-cloud-infra service/dashboard 3000:3000 &
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) port-forward -n monitoring service/grafana 3001:3000 &
	@minikube kubectl --profile=$(MINIKUBE_PROFILE) port-forward -n monitoring service/prometheus 9090:9090 &
	@echo "$(GREEN)Port forwarding started!$(NC)"

# Health check
health-check:
	@echo "$(GREEN)Running health checks...$(NC)"
	@curl -f http://localhost:3000 >/dev/null 2>&1 && echo "$(GREEN)✓ Dashboard is accessible$(NC)" || echo "$(RED)✗ Dashboard is not accessible$(NC)"
	@curl -f http://localhost:3001 >/dev/null 2>&1 && echo "$(GREEN)✓ Grafana is accessible$(NC)" || echo "$(RED)✗ Grafana is not accessible$(NC)"
	@curl -f http://localhost:9090 >/dev/null 2>&1 && echo "$(GREEN)✓ Prometheus is accessible$(NC)" || echo "$(RED)✗ Prometheus is not accessible$(NC)"
	@curl -f http://localhost:9001 >/dev/null 2>&1 && echo "$(GREEN)✓ MinIO Console is accessible$(NC)" || echo "$(RED)✗ MinIO Console is not accessible$(NC)"

# Development workflow
dev: start deploy port-forward
	@echo "$(GREEN)Development environment ready!$(NC)"
	@echo "$(YELLOW)Next steps:$(NC)"
	@echo "  1. Access the dashboard at http://localhost:3000"
	@echo "  2. Monitor with Grafana at http://localhost:3001"
	@echo "  3. Run tests with: make test"
	@echo "  4. View logs with: make logs"

# Quick start for new developers
quick-start: setup dev
	@echo "$(GREEN)Quick start complete!$(NC)"
	@echo "$(YELLOW)Your development environment is ready.$(NC)"
