# Local Environment Setup Script for Windows
# Multi-Cloud Infrastructure PFE Project

param(
    [Parameter(Position=0)]
    [string]$Command = ""
)

# Configuration
$PROJECT_NAME = "multi-cloud-infra"
$MINIKUBE_PROFILE = "pfe-project"
$MINIKUBE_CPUS = 4
$MINIKUBE_MEMORY = 8192
$MINIKUBE_DISK_SIZE = "20g"
$DOCKER_REGISTRY = "localhost:5000"

# Logging functions
function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$timestamp] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$timestamp] WARNING: $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$timestamp] ERROR: $Message" -ForegroundColor Red
    exit 1
}

# Check if command exists
function Test-Command {
    param([string]$CommandName)
    return [bool](Get-Command $CommandName -ErrorAction SilentlyContinue)
}

# Check prerequisites
function Test-Prerequisites {
    Write-Log "Checking prerequisites..."
    
    $missingTools = @()
    
    # Check for Docker
    if (-not (Test-Command "docker")) {
        $missingTools += "Docker"
    }
    
    # Check for Docker Compose
    if (-not (Test-Command "docker-compose")) {
        $missingTools += "Docker Compose"
    }
    
    # Check for kubectl
    if (-not (Test-Command "kubectl")) {
        $missingTools += "kubectl"
    }
    
    # Check for Minikube
    if (-not (Test-Command "minikube")) {
        $missingTools += "Minikube"
    }
    
    # Check for Go
    if (-not (Test-Command "go")) {
        $missingTools += "Go"
    }
    
    # Check for Python3
    if (-not (Test-Command "python3")) {
        $missingTools += "Python3"
    }
    
    # Check for Node.js
    if (-not (Test-Command "node")) {
        $missingTools += "Node.js"
    }
    
    # Check for Rust (cargo)
    if (-not (Test-Command "cargo")) {
        $missingTools += "Rust (cargo)"
    }
    
    if ($missingTools.Count -gt 0) {
        Write-Error "Missing required tools: $($missingTools -join ', ')"
        Write-Host "Please install the missing tools and try again."
        Write-Host ""
        Write-Host "Installation guides:"
        Write-Host "- Docker: https://docs.docker.com/get-docker/"
        Write-Host "- Minikube: https://minikube.sigs.k8s.io/docs/start/"
        Write-Host "- kubectl: https://kubernetes.io/docs/tasks/tools/"
        Write-Host "- Go: https://golang.org/doc/install"
        Write-Host "- Python3: https://www.python.org/downloads/"
        Write-Host "- Node.js: https://nodejs.org/"
        Write-Host "- Rust: https://rustup.rs/"
    }
    
    Write-Log "All prerequisites are satisfied!"
}

# Setup Docker environment
function Set-DockerEnvironment {
    Write-Log "Setting up Docker environment..."
    
    # Check if Docker is running
    try {
        docker info | Out-Null
        Write-Log "Docker is running."
    }
    catch {
        Write-Error "Docker is not running. Please start Docker Desktop and try again."
    }
    
    # Setup local Docker registry
    $registryRunning = docker ps --filter "name=registry" --format "table {{.Names}}" | Select-String "registry"
    if (-not $registryRunning) {
        Write-Log "Setting up local Docker registry..."
        docker run -d --name registry -p 5000:5000 --restart=always registry:2
    }
    else {
        Write-Log "Docker registry is already running."
    }
    
    Write-Log "Docker environment setup complete!"
}

# Setup Minikube cluster
function Set-MinikubeCluster {
    Write-Log "Setting up Minikube cluster..."
    
    # Check if Minikube is already running
    $status = minikube status --profile=$MINIKUBE_PROFILE
    if ($status -match "Running") {
        Write-Log "Minikube cluster is already running."
        return
    }
    
    # Delete existing cluster if it exists but is not running
    if ($status -match "Stopped") {
        Write-Log "Deleting existing stopped cluster..."
        minikube delete --profile=$MINIKUBE_PROFILE
    }
    
    # Start Minikube with optimal configuration
    Write-Log "Starting Minikube cluster with $MINIKUBE_CPUS CPUs, ${MINIKUBE_MEMORY}MB RAM..."
    minikube start --profile=$MINIKUBE_PROFILE `
        --cpus=$MINIKUBE_CPUS `
        --memory=$MINIKUBE_MEMORY `
        --disk-size=$MINIKUBE_DISK_SIZE `
        --driver=docker `
        --insecure-registry=$DOCKER_REGISTRY `
        --addons=ingress,metrics-server,registry
    
    # Enable additional addons
    Write-Log "Enabling Minikube addons..."
    minikube addons enable dashboard --profile=$MINIKUBE_PROFILE
    minikube addons enable storage-provisioner --profile=$MINIKUBE_PROFILE
    
    # Wait for cluster to be ready
    Write-Log "Waiting for cluster to be ready..."
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=ready node --all --timeout=300s
    
    Write-Log "Minikube cluster setup complete!"
    $clusterIP = minikube ip --profile=$MINIKUBE_PROFILE
    Write-Log "Cluster IP: $clusterIP"
}

# Build Docker images
function Build-DockerImages {
    Write-Log "Building Docker images..."
    
    # Build orchestrator
    Write-Log "Building orchestrator image..."
    docker build -t "$DOCKER_REGISTRY/orchestrator:latest" ./orchestrator
    
    # Build AI predictor
    Write-Log "Building AI predictor image..."
    docker build -t "$DOCKER_REGISTRY/ai-predictor:latest" ./ai_predictor
    
    # Build WASM runtime
    Write-Log "Building WASM runtime image..."
    docker build -t "$DOCKER_REGISTRY/wasm-runtime:latest" ./wasm_runtime
    
    # Build self-healing
    Write-Log "Building self-healing image..."
    docker build -t "$DOCKER_REGISTRY/self-healing:latest" ./self_healing
    
    # Build dashboard
    Write-Log "Building dashboard image..."
    docker build -t "$DOCKER_REGISTRY/dashboard:latest" ./dashboard
    
    Write-Log "Docker images built successfully!"
}

# Push images to local registry
function Push-DockerImages {
    Write-Log "Pushing images to local registry..."
    
    docker push "$DOCKER_REGISTRY/orchestrator:latest"
    docker push "$DOCKER_REGISTRY/ai-predictor:latest"
    docker push "$DOCKER_REGISTRY/wasm-runtime:latest"
    docker push "$DOCKER_REGISTRY/self-healing:latest"
    docker push "$DOCKER_REGISTRY/dashboard:latest"
    
    Write-Log "Images pushed to local registry successfully!"
}

# Deploy to Kubernetes
function Deploy-Kubernetes {
    Write-Log "Deploying to Kubernetes..."
    
    # Create namespaces
    Write-Log "Creating namespaces..."
    minikube kubectl --profile=$MINIKUBE_PROFILE apply -f config/k8s/namespace.yml
    
    # Deploy monitoring stack
    Write-Log "Deploying monitoring stack..."
    minikube kubectl --profile=$MINIKUBE_PROFILE apply -f config/k8s/monitoring/
    
    # Wait for monitoring to be ready
    Write-Log "Waiting for monitoring stack to be ready..."
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/prometheus -n monitoring
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/grafana -n monitoring
    
    # Deploy core services
    Write-Log "Deploying core services..."
    minikube kubectl --profile=$MINIKUBE_PROFILE apply -f config/k8s/services/
    
    # Wait for core services to be ready
    Write-Log "Waiting for core services to be ready..."
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/orchestrator -n multi-cloud-infra
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/ai-predictor -n multi-cloud-infra
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/wasm-runtime -n multi-cloud-infra
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/self-healing -n multi-cloud-infra
    minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=available --timeout=300s deployment/dashboard -n multi-cloud-infra
    
    Write-Log "Kubernetes deployment complete!"
}

# Setup port forwarding
function Set-PortForwarding {
    Write-Log "Setting up port forwarding..."
    
    # Start port forwarding in background
    Start-Process -NoNewWindow -FilePath "minikube" -ArgumentList "kubectl --profile=$MINIKUBE_PROFILE port-forward -n multi-cloud-infra service/dashboard 3000:3000"
    Start-Process -NoNewWindow -FilePath "minikube" -ArgumentList "kubectl --profile=$MINIKUBE_PROFILE port-forward -n monitoring service/grafana 3001:3000"
    Start-Process -NoNewWindow -FilePath "minikube" -ArgumentList "kubectl --profile=$MINIKUBE_PROFILE port-forward -n monitoring service/prometheus 9090:9090"
    
    Write-Log "Port forwarding started!"
    Write-Log "Dashboard: http://localhost:3000"
    Write-Log "Grafana: http://localhost:3001 (admin/admin123)"
    Write-Log "Prometheus: http://localhost:9090"
}

# Health check
function Test-Health {
    Write-Log "Performing health check..."
    
    # Check if all pods are running
    $failedPods = minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase!=Running --no-headers | Measure-Object -Line
    $failedCount = $failedPods.Lines
    
    if ($failedCount -eq 0) {
        Write-Log "All pods are running successfully!"
    }
    else {
        Write-Warning "Some pods are not running. Check with: minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces"
    }
    
    # Check service endpoints
    Write-Log "Checking service endpoints..."
    minikube kubectl --profile=$MINIKUBE_PROFILE get endpoints --all-namespaces
}

# Display status
function Show-Status {
    Write-Log "Multi-Cloud Infrastructure Status"
    Write-Host "=================================="
    Write-Host ""
    Write-Host "Minikube Cluster:"
    minikube status --profile=$MINIKUBE_PROFILE
    Write-Host ""
    Write-Host "Cluster Resources:"
    minikube kubectl --profile=$MINIKUBE_PROFILE get nodes -o wide
    Write-Host ""
    Write-Host "Deployed Services:"
    minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces
    Write-Host ""
    Write-Host "Services:"
    minikube kubectl --profile=$MINIKUBE_PROFILE get services --all-namespaces
    Write-Host ""
    Write-Host "Access URLs:"
    Write-Host "- Dashboard: http://localhost:3000"
    Write-Host "- Grafana: http://localhost:3001 (admin/admin123)"
    Write-Host "- Prometheus: http://localhost:9090"
    Write-Host "- Kubernetes Dashboard: http://localhost:8001/api/v1/namespaces/kubernetes-dashboard/services/http:kubernetes-dashboard:/proxy/"
    Write-Host ""
    Write-Host "Useful Commands:"
    Write-Host "- View logs: minikube kubectl --profile=$MINIKUBE_PROFILE logs -f deployment/<service-name> -n multi-cloud-infra"
    Write-Host "- Access shell: minikube kubectl --profile=$MINIKUBE_PROFILE exec -it <pod-name> -n multi-cloud-infra -- /bin/sh"
    Write-Host "- Stop cluster: minikube stop --profile=$MINIKUBE_PROFILE"
    Write-Host "- Delete cluster: minikube delete --profile=$MINIKUBE_PROFILE"
}

# Cleanup function
function Remove-Environment {
    Write-Log "Cleaning up..."
    
    # Stop Minikube
    minikube stop --profile=$MINIKUBE_PROFILE
    
    # Stop Docker registry
    docker stop registry
    docker rm registry
    
    Write-Log "Cleanup complete!"
}

# Main function
function Start-Setup {
    Write-Log "Starting Multi-Cloud Infrastructure local setup..."
    Write-Log "Project: $PROJECT_NAME"
    Write-Log "Minikube Profile: $MINIKUBE_PROFILE"
    
    Test-Prerequisites
    Set-DockerEnvironment
    Set-MinikubeCluster
    Build-DockerImages
    Push-DockerImages
    Deploy-Kubernetes
    Set-PortForwarding
    Test-Health
    Show-Status
    
    Write-Log "Local environment setup completed successfully!"
    Write-Log "You can now start developing your multi-cloud infrastructure!"
}

# Handle script arguments
switch ($Command.ToLower()) {
    "check" {
        Test-Prerequisites
    }
    "docker" {
        Set-DockerEnvironment
    }
    "minikube" {
        Set-MinikubeCluster
    }
    "build" {
        Build-DockerImages
    }
    "push" {
        Push-DockerImages
    }
    "deploy" {
        Deploy-Kubernetes
    }
    "forward" {
        Set-PortForwarding
    }
    "health" {
        Test-Health
    }
    "status" {
        Show-Status
    }
    "cleanup" {
        Remove-Environment
    }
    "help" {
        Write-Host "Usage: .\local-setup.ps1 [command]"
        Write-Host ""
        Write-Host "Commands:"
        Write-Host "  check     - Check prerequisites"
        Write-Host "  docker    - Setup Docker environment"
        Write-Host "  minikube  - Setup Minikube cluster"
        Write-Host "  build     - Build Docker images"
        Write-Host "  push      - Push images to registry"
        Write-Host "  deploy    - Deploy to Kubernetes"
        Write-Host "  forward   - Setup port forwarding"
        Write-Host "  health    - Perform health check"
        Write-Host "  status    - Show current status"
        Write-Host "  cleanup   - Clean up environment"
        Write-Host ""
        Write-Host "If no command is provided, runs the full setup"
    }
    "" {
        Start-Setup
    }
    default {
        Write-Error "Unknown command: $Command. Use 'help' for usage information."
    }
}
