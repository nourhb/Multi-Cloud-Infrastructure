#!/bin/bash

# Minikube Setup Script
# Multi-Cloud Infrastructure PFE Project

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
MINIKUBE_PROFILE="pfe-project"
MINIKUBE_CPUS=4
MINIKUBE_MEMORY=8192
MINIKUBE_DISK_SIZE="20g"
DOCKER_REGISTRY="localhost:5000"

# Logging functions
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

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
check_prerequisites() {
    log "Checking Minikube prerequisites..."
    
    local missing_tools=()
    
    # Check for Docker
    if ! command_exists docker; then
        missing_tools+=("Docker")
    fi
    
    # Check for kubectl
    if ! command_exists kubectl; then
        missing_tools+=("kubectl")
    fi
    
    # Check for Minikube
    if ! command_exists minikube; then
        missing_tools+=("Minikube")
    fi
    
    if [ ${#missing_tools[@]} -ne 0 ]; then
        error "Missing required tools: ${missing_tools[*]}"
        echo ""
        echo "Installation guides:"
        echo "- Docker: https://docs.docker.com/get-docker/"
        echo "- Minikube: https://minikube.sigs.k8s.io/docs/start/"
        echo "- kubectl: https://kubernetes.io/docs/tasks/tools/"
    fi
    
    # Check Docker is running
    if ! docker info >/dev/null 2>&1; then
        error "Docker is not running. Please start Docker and try again."
    fi
    
    log "All prerequisites are satisfied!"
}

# Check system resources
check_system_resources() {
    log "Checking system resources..."
    
    # Check available memory
    local available_memory=$(free -m | awk 'NR==2{printf "%.0f", $7}')
    local required_memory=8192
    
    if [ "$available_memory" -lt "$required_memory" ]; then
        warn "Available memory ($available_memory MB) is less than required ($required_memory MB)"
        warn "Minikube may not start properly or may be slow"
        read -p "Continue anyway? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    else
        info "Available memory: ${available_memory}MB (required: ${required_memory}MB)"
    fi
    
    # Check available disk space
    local available_disk=$(df -BG . | awk 'NR==2{print $4}' | sed 's/G//')
    local required_disk=20
    
    if [ "$available_disk" -lt "$required_disk" ]; then
        warn "Available disk space ($available_disk GB) is less than required ($required_disk GB)"
        warn "You may run out of disk space during development"
        read -p "Continue anyway? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    else
        info "Available disk space: ${available_disk}GB (required: ${required_disk}GB)"
    fi
}

# Setup Docker environment
setup_docker() {
    log "Setting up Docker environment..."
    
    # Check if local registry is running
    if ! docker ps | grep -q registry; then
        log "Starting local Docker registry..."
        docker run -d --name registry -p 5000:5000 --restart=always registry:2
    else
        log "Docker registry is already running."
    fi
    
    # Configure Docker to trust local registry (Linux/macOS)
    if [[ "$OSTYPE" == "linux-gnu"* ]] || [[ "$OSTYPE" == "darwin"* ]]; then
        if [ -f /etc/docker/daemon.json ]; then
            if ! grep -q "insecure-registries" /etc/docker/daemon.json; then
                warn "Docker daemon.json exists but doesn't have insecure-registries configured."
                warn "You may need to add 'insecure-registries' to /etc/docker/daemon.json and restart Docker."
            fi
        else
            warn "Docker daemon.json not found. You may need to configure insecure-registries."
        fi
    fi
    
    log "Docker environment setup complete!"
}

# Start Minikube cluster
start_minikube() {
    log "Starting Minikube cluster..."
    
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
    
    local start_command="minikube start --profile=$MINIKUBE_PROFILE \
        --cpus=$MINIKUBE_CPUS \
        --memory=$MINIKUBE_MEMORY \
        --disk-size=$MINIKUBE_DISK_SIZE \
        --driver=docker \
        --insecure-registry=$DOCKER_REGISTRY \
        --addons=ingress,metrics-server,registry"
    
    if ! eval "$start_command"; then
        error "Failed to start Minikube cluster. Check the error messages above."
    fi
    
    # Enable additional addons
    log "Enabling Minikube addons..."
    minikube addons enable dashboard --profile="$MINIKUBE_PROFILE"
    minikube addons enable storage-provisioner --profile="$MINIKUBE_PROFILE"
    
    # Wait for cluster to be ready
    log "Waiting for cluster to be ready..."
    if ! minikube kubectl --profile="$MINIKUBE_PROFILE" wait --for=condition=ready node --all --timeout=300s; then
        error "Cluster failed to become ready within timeout period."
    fi
    
    log "Minikube cluster started successfully!"
    info "Cluster IP: $(minikube ip --profile="$MINIKUBE_PROFILE")"
}

# Configure cluster
configure_cluster() {
    log "Configuring cluster..."
    
    # Create namespaces
    log "Creating namespaces..."
    minikube kubectl --profile="$MINIKUBE_PROFILE" apply -f ../config/k8s/namespace.yml
    
    # Configure resource quotas (optional)
    log "Setting up resource quotas..."
    cat <<EOF | minikube kubectl --profile="$MINIKUBE_PROFILE" apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: multi-cloud-infra
spec:
  hard:
    requests.cpu: "4"
    requests.memory: 8Gi
    limits.cpu: "8"
    limits.memory: 16Gi
    pods: "20"
EOF
    
    log "Cluster configuration complete!"
}

# Verify cluster health
verify_cluster() {
    log "Verifying cluster health..."
    
    # Check node status
    local ready_nodes=$(minikube kubectl --profile="$MINIKUBE_PROFILE" get nodes --no-headers | grep -c "Ready")
    local total_nodes=$(minikube kubectl --profile="$MINIKUBE_PROFILE" get nodes --no-headers | wc -l)
    
    if [ "$ready_nodes" -eq "$total_nodes" ]; then
        log "All nodes are ready ($ready_nodes/$total_nodes)"
    else
        error "Not all nodes are ready ($ready_nodes/$total_nodes)"
    fi
    
    # Check system pods
    local system_pods=$(minikube kubectl --profile="$MINIKUBE_PROFILE" get pods -n kube-system --no-headers | wc -l)
    local running_system_pods=$(minikube kubectl --profile="$MINIKUBE_PROFILE" get pods -n kube-system --no-headers | grep -c "Running")
    
    if [ "$running_system_pods" -eq "$system_pods" ]; then
        log "All system pods are running ($running_system_pods/$system_pods)"
    else
        warn "Not all system pods are running ($running_system_pods/$system_pods)"
    fi
    
    # Check cluster info
    log "Cluster information:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" cluster-info
    
    log "Cluster verification complete!"
}

# Display status
show_status() {
    log "Minikube Cluster Status"
    echo "========================"
    echo ""
    minikube status --profile="$MINIKUBE_PROFILE"
    echo ""
    echo "Cluster Resources:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get nodes -o wide
    echo ""
    echo "System Pods:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get pods -n kube-system
    echo ""
    echo "Namespaces:"
    minikube kubectl --profile="$MINIKUBE_PROFILE" get namespaces
    echo ""
    echo "Useful Commands:"
    echo "- Access cluster: minikube kubectl --profile=$MINIKUBE_PROFILE"
    echo "- Open dashboard: minikube dashboard --profile=$MINIKUBE_PROFILE"
    echo "- Stop cluster: minikube stop --profile=$MINIKUBE_PROFILE"
    echo "- Delete cluster: minikube delete --profile=$MINIKUBE_PROFILE"
}

# Cleanup function
cleanup() {
    log "Cleaning up Minikube environment..."
    
    # Stop Minikube
    minikube stop --profile="$MINIKUBE_PROFILE" || true
    
    # Stop Docker registry
    docker stop registry || true
    docker rm registry || true
    
    log "Cleanup complete!"
}

# Main function
main() {
    log "Starting Minikube setup for Multi-Cloud Infrastructure project..."
    log "Profile: $MINIKUBE_PROFILE"
    log "Resources: $MINIKUBE_CPUS CPUs, ${MINIKUBE_MEMORY}MB RAM, ${MINIKUBE_DISK_SIZE} disk"
    echo ""
    
    check_prerequisites
    check_system_resources
    setup_docker
    start_minikube
    configure_cluster
    verify_cluster
    show_status
    
    log "Minikube setup completed successfully!"
    log "You can now deploy your applications to the cluster."
}

# Handle script arguments
case "${1:-}" in
    "start")
        start_minikube
        ;;
    "stop")
        minikube stop --profile="$MINIKUBE_PROFILE"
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
        echo "  start    - Start Minikube cluster"
        echo "  stop     - Stop Minikube cluster"
        echo "  status   - Show cluster status"
        echo "  cleanup  - Clean up environment"
        echo "  help     - Show this help message"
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
