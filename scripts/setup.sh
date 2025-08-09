#!/bin/bash

# Multi-Cloud Infrastructure Setup Script
# PFE Project - Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="multi-cloud-infra"
PROJECT_VERSION="1.0.0"
MINIKUBE_PROFILE="pfe-project"

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1${NC}"
    exit 1
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    # Check Docker
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed. Please install Docker first."
    fi
    
    # Check Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        error "Docker Compose is not installed. Please install Docker Compose first."
    fi
    
    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        error "kubectl is not installed. Please install kubectl first."
    fi
    
    # Check Go
    if ! command -v go &> /dev/null; then
        error "Go is not installed. Please install Go 1.21+ first."
    fi
    
    # Check Python
    if ! command -v python3 &> /dev/null; then
        error "Python 3 is not installed. Please install Python 3.9+ first."
    fi
    
    # Check Rust (optional)
    if ! command -v cargo &> /dev/null; then
        warn "Rust is not installed. WASM runtime will be built via Docker."
    fi
    
    # Check Node.js
    if ! command -v node &> /dev/null; then
        error "Node.js is not installed. Please install Node.js 18+ first."
    fi
    
    log "All prerequisites are satisfied!"
}

# Setup local Kubernetes cluster
setup_kubernetes() {
    log "Setting up local Kubernetes cluster..."
    
    # Check if minikube is available
    if command -v minikube &> /dev/null; then
        info "Using Minikube for local Kubernetes cluster"
        
        # Start minikube if not running
        if ! minikube status --profile=$MINIKUBE_PROFILE | grep -q "Running"; then
            log "Starting Minikube cluster..."
            minikube start --profile=$MINIKUBE_PROFILE \
                --cpus=4 \
                --memory=8192 \
                --disk-size=20g \
                --driver=docker \
                --kubernetes-version=v1.28.0
        else
            log "Minikube cluster is already running"
        fi
        
        # Enable addons
        minikube addons enable ingress --profile=$MINIKUBE_PROFILE
        minikube addons enable metrics-server --profile=$MINIKUBE_PROFILE
        minikube addons enable storage-provisioner --profile=$MINIKUBE_PROFILE
        
    elif command -v kind &> /dev/null; then
        info "Using Kind for local Kubernetes cluster"
        
        # Create kind cluster if it doesn't exist
        if ! kind get clusters | grep -q "$PROJECT_NAME"; then
            log "Creating Kind cluster..."
            kind create cluster --name=$PROJECT_NAME \
                --config=- <<EOF
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "ingress-ready=true"
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    protocol: TCP
- role: worker
- role: worker
EOF
        else
            log "Kind cluster already exists"
        fi
        
    else
        error "Neither Minikube nor Kind is available. Please install one of them."
    fi
    
    log "Kubernetes cluster setup completed!"
}

# Setup cloud provider credentials
setup_cloud_credentials() {
    log "Setting up cloud provider credentials..."
    
    # Create .env file if it doesn't exist
    if [ ! -f .env ]; then
        log "Creating .env file..."
        cat > .env <<EOF
# Multi-Cloud Infrastructure Environment Variables
# PFE Project - Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure

# API Configuration
API_PORT=8080
METRICS_PORT=9090
LOG_LEVEL=info

# AWS Configuration
AWS_REGION=us-west-2
AWS_ACCESS_KEY_ID=your_aws_access_key
AWS_SECRET_ACCESS_KEY=your_aws_secret_key
AWS_EKS_CLUSTER_NAME=your_eks_cluster

# Azure Configuration
AZURE_SUBSCRIPTION_ID=your_subscription_id
AZURE_TENANT_ID=your_tenant_id
AZURE_CLIENT_ID=your_client_id
AZURE_CLIENT_SECRET=your_client_secret
AZURE_RESOURCE_GROUP=your_resource_group
AZURE_AKS_CLUSTER_NAME=your_aks_cluster

# GCP Configuration
GCP_PROJECT_ID=your_project_id
GCP_ZONE=us-central1-a
GCP_CLUSTER_NAME=your_gke_cluster
GCP_SERVICE_ACCOUNT=your_service_account

# Redis Configuration
REDIS_HOST=redis
REDIS_PORT=6379
REDIS_PASSWORD=
REDIS_DB=0

# Prometheus Configuration
PROMETHEUS_URL=http://prometheus:9090
PROMETHEUS_INTERVAL=30s

# Policy Configuration
POLICY_COST_OPTIMIZATION=true
POLICY_LATENCY_THRESHOLD=100.0
POLICY_HEALTH_THRESHOLD=0.8
POLICY_MAX_RETRIES=3
EOF
        warn "Please update the .env file with your actual cloud provider credentials"
    else
        log ".env file already exists"
    fi
    
    log "Cloud credentials setup completed!"
}

# Build components
build_components() {
    log "Building project components..."
    
    # Build orchestrator
    log "Building orchestrator..."
    cd orchestrator
    go mod tidy
    go build -o bin/orchestrator .
    cd ..
    
    # Build self-healing
    log "Building self-healing..."
    cd self_healing
    go mod tidy
    go build -o bin/self-healing .
    cd ..
    
    # Install Python dependencies
    log "Installing AI predictor dependencies..."
    cd ai_predictor
    pip install -r requirements.txt
    cd ..
    
    # Install Node.js dependencies
    log "Installing dashboard dependencies..."
    cd dashboard
    npm install
    cd ..
    
    # Build WASM runtime (if Rust is available)
    if command -v cargo &> /dev/null; then
        log "Building WASM runtime..."
        cd wasm_runtime
        cargo build --release
        cd ..
    else
        warn "Skipping WASM runtime build (Rust not available)"
    fi
    
    log "Component build completed!"
}

# Setup monitoring stack
setup_monitoring() {
    log "Setting up monitoring stack..."
    
    # Create monitoring namespace
    kubectl apply -f config/k8s/namespace.yml
    
    # Deploy Prometheus
    log "Deploying Prometheus..."
    kubectl apply -f config/k8s/prometheus.yml
    
    # Deploy Grafana
    log "Deploying Grafana..."
    kubectl apply -f config/k8s/grafana.yml
    
    # Wait for monitoring components to be ready
    log "Waiting for monitoring components to be ready..."
    kubectl wait --for=condition=ready pod -l app=prometheus -n monitoring --timeout=300s
    kubectl wait --for=condition=ready pod -l app=grafana -n monitoring --timeout=300s
    
    log "Monitoring stack setup completed!"
}

# Setup chaos engineering
setup_chaos_engineering() {
    log "Setting up chaos engineering..."
    
    # Deploy LitmusChaos
    log "Deploying LitmusChaos..."
    kubectl apply -f https://litmuschaos.github.io/litmus/2.12.0/rbac.yaml
    kubectl apply -f https://litmuschaos.github.io/litmus/2.12.0/crds.yaml
    kubectl apply -f https://litmuschaos.github.io/litmus/2.12.0/namespaced-scope/litmus-namespaced-scope.yaml
    
    # Wait for LitmusChaos to be ready
    log "Waiting for LitmusChaos to be ready..."
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=litmus -n litmus --timeout=300s
    
    log "Chaos engineering setup completed!"
}

# Setup development environment
setup_dev_environment() {
    log "Setting up development environment..."
    
    # Create necessary directories
    mkdir -p logs metrics data models cache functions
    
    # Set up pre-commit hooks
    if command -v pre-commit &> /dev/null; then
        log "Setting up pre-commit hooks..."
        pre-commit install
    fi
    
    # Set up development tools
    log "Setting up development tools..."
    
    # Install Go tools
    go install github.com/golangci/golangci-lint/cmd/golangci-lint@latest
    go install github.com/securecodewarrior/gosec/v2/cmd/gosec@latest
    
    # Install Python tools
    pip install black flake8 mypy pytest pytest-cov
    
    # Install Node.js tools
    npm install -g eslint prettier typescript
    
    log "Development environment setup completed!"
}

# Run tests
run_tests() {
    log "Running tests..."
    
    # Run Go tests
    log "Running Go tests..."
    cd orchestrator && go test -v ./... && cd ..
    cd self_healing && go test -v ./... && cd ..
    
    # Run Python tests
    log "Running Python tests..."
    cd ai_predictor && python -m pytest tests/ -v && cd ..
    
    # Run Node.js tests
    log "Running Node.js tests..."
    cd dashboard && npm test -- --watchAll=false && cd ..
    
    # Run Rust tests (if available)
    if command -v cargo &> /dev/null; then
        log "Running Rust tests..."
        cd wasm_runtime && cargo test && cd ..
    fi
    
    log "All tests passed!"
}

# Start development environment
start_dev_environment() {
    log "Starting development environment..."
    
    # Start Docker Compose services
    log "Starting Docker Compose services..."
    docker-compose up -d
    
    # Wait for services to be ready
    log "Waiting for services to be ready..."
    sleep 30
    
    # Check service health
    log "Checking service health..."
    
    services=(
        "http://localhost:8080/health"  # Orchestrator
        "http://localhost:8081/health"  # AI Predictor
        "http://localhost:8082/health"  # WASM Runtime
        "http://localhost:8083/health"  # Self-Healing
        "http://localhost:3000/"        # Dashboard
        "http://localhost:9090/"        # Prometheus
        "http://localhost:3001/"        # Grafana
    )
    
    for service in "${services[@]}"; do
        if curl -f -s "$service" > /dev/null; then
            log "✓ Service is healthy: $service"
        else
            warn "✗ Service is not responding: $service"
        fi
    done
    
    log "Development environment started successfully!"
    log "Access points:"
    log "  - Dashboard: http://localhost:3000"
    log "  - Grafana: http://localhost:3001 (admin/admin)"
    log "  - Prometheus: http://localhost:9090"
    log "  - Orchestrator API: http://localhost:8080"
    log "  - AI Predictor API: http://localhost:8081"
    log "  - WASM Runtime API: http://localhost:8082"
    log "  - Self-Healing API: http://localhost:8083"
}

# Main setup function
main() {
    log "Starting Multi-Cloud Infrastructure setup..."
    log "Project: $PROJECT_NAME v$PROJECT_VERSION"
    
    # Check prerequisites
    check_prerequisites
    
    # Setup components
    setup_kubernetes
    setup_cloud_credentials
    build_components
    setup_monitoring
    setup_chaos_engineering
    setup_dev_environment
    
    # Run tests
    run_tests
    
    # Start development environment
    start_dev_environment
    
    log "Setup completed successfully!"
    log "You can now start developing your multi-cloud infrastructure!"
    
    # Show next steps
    echo
    log "Next steps:"
    echo "1. Update .env file with your cloud provider credentials"
    echo "2. Configure your cloud provider access"
    echo "3. Deploy workloads using the dashboard"
    echo "4. Monitor system health and performance"
    echo "5. Run chaos engineering experiments"
    echo
    log "For more information, see the documentation in the docs/ directory"
}

# Handle script arguments
case "${1:-}" in
    "kubernetes")
        setup_kubernetes
        ;;
    "credentials")
        setup_cloud_credentials
        ;;
    "build")
        build_components
        ;;
    "monitoring")
        setup_monitoring
        ;;
    "chaos")
        setup_chaos_engineering
        ;;
    "dev")
        setup_dev_environment
        ;;
    "test")
        run_tests
        ;;
    "start")
        start_dev_environment
        ;;
    "help"|"-h"|"--help")
        echo "Usage: $0 [command]"
        echo
        echo "Commands:"
        echo "  kubernetes  - Setup local Kubernetes cluster"
        echo "  credentials - Setup cloud provider credentials"
        echo "  build       - Build all components"
        echo "  monitoring  - Setup monitoring stack"
        echo "  chaos       - Setup chaos engineering"
        echo "  dev         - Setup development environment"
        echo "  test        - Run all tests"
        echo "  start       - Start development environment"
        echo "  help        - Show this help message"
        echo
        echo "If no command is provided, runs the full setup"
        ;;
    "")
        main
        ;;
    *)
        error "Unknown command: $1. Use 'help' for usage information."
        ;;
esac
