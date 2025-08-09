#!/bin/bash

# Local Environment Setup Script
# Multi-Cloud Infrastructure PFE Project

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="multi-cloud-infra"
MINIKUBE_PROFILE="pfe-project"
MINIKUBE_CPUS=4
MINIKUBE_MEMORY=8192
MINIKUBE_DISK_SIZE="20g"
DOCKER_REGISTRY="localhost:5000"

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

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    local missing_tools=()
    
    # Check for Docker
    if ! command_exists docker; then
        missing_tools+=("Docker")
    fi
    
    # Check for Docker Compose
    if ! command_exists docker-compose; then
        missing_tools+=("Docker Compose")
    fi
    
    # Check for kubectl
    if ! command_exists kubectl; then
        missing_tools+=("kubectl")
    fi
    
    # Check for Minikube
    if ! command_exists minikube; then
        missing_tools+=("Minikube")
    fi
    
    # Check for Go
    if ! command_exists go; then
        missing_tools+=("Go")
    fi
    
    # Check for Python3
    if ! command_exists python3; then
        missing_tools+=("Python3")
    fi
    
    # Check for Node.js
    if ! command_exists node; then
        missing_tools+=("Node.js")
    fi
    
    # Check for Rust (cargo)
    if ! command_exists cargo; then
        missing_tools+=("Rust (cargo)")
    fi
    
    if [ ${#missing_tools[@]} -ne 0 ]; then
        error "Missing required tools: ${missing_tools[*]}"
        echo "Please install the missing tools and try again."
        echo ""
        echo "Installation guides:"
        echo "- Docker: https://docs.docker.com/get-docker/"
        echo "- Minikube: https://minikube.sigs.k8s.io/docs/start/"
        echo "- kubectl: https://kubernetes.io/docs/tasks/tools/"
        echo "- Go: https://golang.org/doc/install"
        echo "- Python3: https://www.python.org/downloads/"
        echo "- Node.js: https://nodejs.org/"
        echo "- Rust: https://rustup.rs/"
    fi
    
    log "All prerequisites are satisfied!"
}

# Setup Docker environment
setup_docker() {
    log "Setting up Docker environment..."
    
    # Start Docker if not running
    if ! docker info >/dev/null 2>&1; then
        log "Starting Docker..."
        if command_exists systemctl; then
            sudo systemctl start docker
        elif command_exists service; then
            sudo service docker start
        else
            error "Cannot start Docker automatically. Please start Docker manually."
        fi
    fi
    
    # Setup local Docker registry
    if ! docker ps | grep -q registry; then
        log "Setting up local Docker registry..."
        docker run -d --name registry -p 5000:5000 --restart=always registry:2
    else
        log "Docker registry is already running."
    fi
    
    # Configure Docker to trust local registry
    if [ -f /etc/docker/daemon.json ]; then
        if ! grep -q "insecure-registries" /etc/docker/daemon.json; then
            warn "Docker daemon.json exists but doesn't have insecure-registries configured."
            warn "You may need to add 'insecure-registries' to /etc/docker/daemon.json and restart Docker."
        fi
    else
        warn "Docker daemon.json not found. You may need to configure insecure-registries."
    fi
    
    log "Docker environment setup complete!"
}

# Setup Minikube cluster
setup_minikube() {
    log "Setting up Minikube cluster..."
    
    # Check if Minikube is already running
    if minikube status --profile="$MINIKUBE_PROFILE" | grep -q "Running"; then
        log "Minikube cluster is already running."
        return
    fi
    
    # Delete existing cluster if it exists but is not running
    if minikube status --profile="$MINIKUBE_PROFILE" | grep -q "Stopped"; then
        log "Deleting existing stopped cluster..."
        minikube delete --profile="$MINIKUBE_PROFILE"
    fi
    
    # Start Minikube with optimal configuration
    log "Starting Minikube cluster with $MINIKUBE_CPUS CPUs, ${MINIKUBE_MEMORY}MB RAM..."
    minikube start --profile="$MINIKUBE_PROFILE" \
        --cpus="$MINIKUBE_CPUS" \
        --memory="$MINIKUBE_MEMORY" \
        --disk-size="$MINIKUBE_DISK_SIZE" \
        --driver=docker \
        --insecure-registry="$DOCKER_REGISTRY" \
        --addons=ingress,metrics-server,registry
    
    # Enable additional addons
    log "Enabling Minikube addons..."
    minikube addons enable dashboard --profile="$MINIKUBE_PROFILE"
    minikube addons enable storage-provisioner --profile="$MINIKUBE_PROFILE"
    
    # Wait for cluster to be ready
    log "Waiting for cluster to be ready..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=ready node --all --timeout=300s
    
    log "Minikube cluster setup complete!"
    log "Cluster IP: $(minikube ip --profile="$MINIKUBE_PROFILE")"
}

# Build Docker images
build_images() {
    log "Building Docker images..."
    
    # Build orchestrator
    log "Building orchestrator image..."
    docker build -t "$DOCKER_REGISTRY/orchestrator:latest" ./orchestrator
    
    # Build AI predictor
    log "Building AI predictor image..."
    docker build -t "$DOCKER_REGISTRY/ai-predictor:latest" ./ai_predictor
    
    # Build WASM runtime
    log "Building WASM runtime image..."
    docker build -t "$DOCKER_REGISTRY/wasm-runtime:latest" ./wasm_runtime
    
    # Build self-healing
    log "Building self-healing image..."
    docker build -t "$DOCKER_REGISTRY/self-healing:latest" ./self_healing
    
    # Build dashboard
    log "Building dashboard image..."
    docker build -t "$DOCKER_REGISTRY/dashboard:latest" ./dashboard
    
    log "Docker images built successfully!"
}

# Push images to local registry
push_images() {
    log "Pushing images to local registry..."
    
    docker push "$DOCKER_REGISTRY/orchestrator:latest"
    docker push "$DOCKER_REGISTRY/ai-predictor:latest"
    docker push "$DOCKER_REGISTRY/wasm-runtime:latest"
    docker push "$DOCKER_REGISTRY/self-healing:latest"
    docker push "$DOCKER_REGISTRY/dashboard:latest"
    
    log "Images pushed to local registry successfully!"
}

# Deploy to Kubernetes
deploy_to_k8s() {
    log "Deploying to Kubernetes..."
    
    # Create namespaces
    log "Creating namespaces..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" apply -f config/k8s/namespace.yml
    
    # Deploy monitoring stack
    log "Deploying monitoring stack..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" apply -f config/k8s/monitoring/
    
    # Wait for monitoring to be ready
    log "Waiting for monitoring stack to be ready..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/prometheus -n monitoring
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/grafana -n monitoring
    
    # Deploy core services
    log "Deploying core services..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" apply -f config/k8s/services/
    
    # Wait for core services to be ready
    log "Waiting for core services to be ready..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/orchestrator -n multi-cloud-infra
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/ai-predictor -n multi-cloud-infra
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/wasm-runtime -n multi-cloud-infra
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/self-healing -n multi-cloud-infra
    minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=available --timeout=300s deployment/dashboard -n multi-cloud-infra
    
    log "Kubernetes deployment complete!"
}

# Setup port forwarding
setup_port_forwarding() {
    log "Setting up port forwarding..."
    
    # Start port forwarding in background
    minikube kubectl --profile="$MINIKUBE_PROFILE" port-forward -n multi-cloud-infra service/dashboard 3000:3000 &
    minikube kubectl --profile="$MINIKUBE_PROFILE" port-forward -n monitoring service/grafana 3001:3000 &
    minikube kubectl --profile="$MINIKUBE_PROFILE" port-forward -n monitoring service/prometheus 9090:9090 &
    
    log "Port forwarding started!"
    log "Dashboard: http://localhost:3000"
    log "Grafana: http://localhost:3001 (admin/admin123)"
    log "Prometheus: http://localhost:9090"
}

# Health check
health_check() {
    log "Performing health check..."
    
    # Check if all pods are running
    local failed_pods=$(minikube kubectl --profile="$MINIKUBE_PROFILE" get pods --all-namespaces --field-selector=status.phase!=Running --no-headers | wc -l)
    
    if [ "$failed_pods" -eq 0 ]; then
        log "All pods are running successfully!"
    else
        warn "Some pods are not running. Check with: minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces"
    fi
    
    # Check service endpoints
    log "Checking service endpoints..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" get endpoints --all-namespaces
}

# Display status
show_status() {
    log "Multi-Cloud Infrastructure Status"
    echo "=================================="
    echo ""
    echo "Minikube Cluster:"
    minikube status --profile="$MINIKUBE_PROFILE"
    echo ""
    echo "Cluster Resources:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get nodes -o wide
    echo ""
    echo "Deployed Services:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get pods --all-namespaces
    echo ""
    echo "Services:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get services --all-namespaces
    echo ""
    echo "Access URLs:"
    echo "- Dashboard: http://localhost:3000"
    echo "- Grafana: http://localhost:3001 (admin/admin123)"
    echo "- Prometheus: http://localhost:9090"
    echo "- Kubernetes Dashboard: http://localhost:8001/api/v1/namespaces/kubernetes-dashboard/services/http:kubernetes-dashboard:/proxy/"
    echo ""
    echo "Useful Commands:"
    echo "- View logs: minikube kubectl --profile=$MINIKUBE_PROFILE logs -f deployment/<service-name> -n multi-cloud-infra"
    echo "- Access shell: minikube kubectl --profile=$MINIKUBE_PROFILE exec -it <pod-name> -n multi-cloud-infra -- /bin/sh"
    echo "- Stop cluster: minikube stop --profile=$MINIKUBE_PROFILE"
    echo "- Delete cluster: minikube delete --profile=$MINIKUBE_PROFILE"
}

# Cleanup function
cleanup() {
    log "Cleaning up..."
    
    # Stop port forwarding
    pkill -f "kubectl.*port-forward" || true
    
    # Stop Minikube
    minikube stop --profile="$MINIKUBE_PROFILE" || true
    
    # Stop Docker registry
    docker stop registry || true
    docker rm registry || true
    
    log "Cleanup complete!"
}

# Main function
main() {
    log "Starting Multi-Cloud Infrastructure local setup..."
    log "Project: $PROJECT_NAME"
    log "Minikube Profile: $MINIKUBE_PROFILE"
    
    check_prerequisites
    setup_docker
    setup_minikube
    build_images
    push_images
    deploy_to_k8s
    setup_port_forwarding
    health_check
    show_status
    
    log "Local environment setup completed successfully!"
    log "You can now start developing your multi-cloud infrastructure!"
}

# Handle script arguments
case "${1:-}" in
    "check")
        check_prerequisites
        ;;
    "docker")
        setup_docker
        ;;
    "minikube")
        setup_minikube
        ;;
    "build")
        build_images
        ;;
    "push")
        push_images
        ;;
    "deploy")
        deploy_to_k8s
        ;;
    "forward")
        setup_port_forwarding
        ;;
    "health")
        health_check
        ;;
    "status")
        show_status
        ;;
    "cleanup")
        cleanup
        ;;
    "help"|"-h"|"--help")
        echo "Usage: $0 [command]"
        echo ""
        echo "Commands:"
        echo "  check     - Check prerequisites"
        echo "  docker    - Setup Docker environment"
        echo "  minikube  - Setup Minikube cluster"
        echo "  build     - Build Docker images"
        echo "  push      - Push images to registry"
        echo "  deploy    - Deploy to Kubernetes"
        echo "  forward   - Setup port forwarding"
        echo "  health    - Perform health check"
        echo "  status    - Show current status"
        echo "  cleanup   - Clean up environment"
        echo ""
        echo "If no command is provided, runs the full setup"
        ;;
    "")
        main
        ;;
    *)
        error "Unknown command: $1. Use 'help' for usage information."
        ;;
esac
