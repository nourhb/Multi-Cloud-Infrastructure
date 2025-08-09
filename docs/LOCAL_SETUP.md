# Local Environment Setup Guide

This guide will help you set up a complete local development environment for the Multi-Cloud Infrastructure PFE project using Minikube, Docker, and Kubernetes.

## Prerequisites

Before starting, ensure you have the following tools installed:

### Required Tools

1. **Docker Desktop** (Windows/Mac) or **Docker Engine** (Linux)
   - Download from: https://docs.docker.com/get-docker/
   - Ensure Docker is running

2. **Minikube**
   - Download from: https://minikube.sigs.k8s.io/docs/start/
   - Install kubectl as well (usually included with Minikube)

3. **Go** (1.21+)
   - Download from: https://golang.org/doc/install

4. **Python** (3.9+)
   - Download from: https://www.python.org/downloads/

5. **Node.js** (18+)
   - Download from: https://nodejs.org/

6. **Rust** (1.70+)
   - Download from: https://rustup.rs/

### System Requirements

- **CPU**: 4+ cores recommended
- **RAM**: 8GB+ recommended
- **Disk**: 20GB+ free space
- **OS**: Windows 10/11, macOS 10.15+, or Linux

## Quick Start

### Option 1: Automated Setup (Recommended)

#### Windows (PowerShell)
```powershell
# Navigate to project directory
cd C:\Users\HP ELITE\OneDrive\Bureau\pfe

# Run the setup script
.\scripts\local-setup.ps1

# Or run specific commands
.\scripts\local-setup.ps1 check      # Check prerequisites
.\scripts\local-setup.ps1 minikube   # Setup Minikube only
.\scripts\local-setup.ps1 build      # Build Docker images only
```

#### Linux/macOS (Bash)
```bash
# Navigate to project directory
cd /path/to/pfe

# Run the setup script
./scripts/local-setup.sh

# Or run specific commands
./scripts/local-setup.sh check      # Check prerequisites
./scripts/local-setup.sh minikube   # Setup Minikube only
./scripts/local-setup.sh build      # Build Docker images only
```

### Option 2: Manual Setup

If you prefer to set up components manually, follow these steps:

#### 1. Start Minikube Cluster

```bash
# Start Minikube with optimal resources
minikube start --profile=pfe-project \
  --cpus=4 \
  --memory=8192 \
  --disk-size=20g \
  --driver=docker \
  --insecure-registry=localhost:5000 \
  --addons=ingress,metrics-server,registry

# Enable additional addons
minikube addons enable dashboard --profile=pfe-project
minikube addons enable storage-provisioner --profile=pfe-project
```

#### 2. Setup Local Docker Registry

```bash
# Start local registry
docker run -d --name registry -p 5000:5000 --restart=always registry:2
```

#### 3. Build and Push Docker Images

```bash
# Build all images
docker build -t localhost:5000/orchestrator:latest ./orchestrator
docker build -t localhost:5000/ai-predictor:latest ./ai_predictor
docker build -t localhost:5000/wasm-runtime:latest ./wasm_runtime
docker build -t localhost:5000/self-healing:latest ./self_healing
docker build -t localhost:5000/dashboard:latest ./dashboard

# Push to local registry
docker push localhost:5000/orchestrator:latest
docker push localhost:5000/ai-predictor:latest
docker push localhost:5000/wasm-runtime:latest
docker push localhost:5000/self-healing:latest
docker push localhost:5000/dashboard:latest
```

#### 4. Deploy to Kubernetes

```bash
# Create namespaces
minikube kubectl --profile=pfe-project apply -f config/k8s/namespace.yml

# Deploy monitoring stack
minikube kubectl --profile=pfe-project apply -f config/k8s/monitoring/

# Deploy core services
minikube kubectl --profile=pfe-project apply -f config/k8s/services/
```

#### 5. Setup Port Forwarding

```bash
# Setup port forwarding for services
minikube kubectl --profile=pfe-project port-forward -n multi-cloud-infra service/dashboard 3000:3000 &
minikube kubectl --profile=pfe-project port-forward -n monitoring service/grafana 3001:3000 &
minikube kubectl --profile=pfe-project port-forward -n monitoring service/prometheus 9090:9090 &
```

## Configuration

### Minikube Configuration

The project uses a custom Minikube profile called `pfe-project` with the following configuration:

- **CPUs**: 4 cores
- **Memory**: 8GB RAM
- **Disk**: 20GB
- **Driver**: Docker
- **Addons**: Ingress, Metrics Server, Registry

### Docker Registry

A local Docker registry runs on `localhost:5000` to store custom images. This allows Kubernetes to pull images without needing to push to a remote registry.

### Kubernetes Namespaces

The project uses the following namespaces:

- `multi-cloud-infra`: Core application services
- `monitoring`: Prometheus, Grafana, and monitoring tools
- `chaos-engineering`: Chaos engineering experiments

## Accessing Services

Once deployed, you can access the following services:

### Web Interfaces

- **Dashboard**: http://localhost:3000
  - Main application dashboard
  - Multi-cloud resource management
  - Real-time metrics visualization

- **Grafana**: http://localhost:3001
  - Username: `admin`
  - Password: `admin123`
  - Pre-configured dashboards for monitoring

- **Prometheus**: http://localhost:9090
  - Metrics collection and querying
  - Alert management

- **Kubernetes Dashboard**: http://localhost:8001/api/v1/namespaces/kubernetes-dashboard/services/http:kubernetes-dashboard:/proxy/
  - Kubernetes cluster management
  - Pod and service monitoring

### API Endpoints

- **Orchestrator API**: http://localhost:8080
- **AI Predictor API**: http://localhost:8081
- **WASM Runtime API**: http://localhost:8082
- **Self-Healing API**: http://localhost:8083

## Development Workflow

### Using Makefile

The project includes a comprehensive Makefile for common operations:

```bash
# Setup and start development environment
make setup
make dev

# Build components
make build

# Run tests
make test

# Deploy to Kubernetes
make deploy

# View logs
make logs

# Stop environment
make stop

# Clean up
make clean
```

### Using Minikube Commands

```bash
# Check cluster status
minikube status --profile=pfe-project

# View cluster resources
minikube kubectl --profile=pfe-project get nodes -o wide

# View all pods
minikube kubectl --profile=pfe-project get pods --all-namespaces

# View service logs
minikube kubectl --profile=pfe-project logs -f deployment/orchestrator -n multi-cloud-infra

# Access pod shell
minikube kubectl --profile=pfe-project exec -it <pod-name> -n multi-cloud-infra -- /bin/sh

# Stop cluster
minikube stop --profile=pfe-project

# Delete cluster
minikube delete --profile=pfe-project
```

## Troubleshooting

### Common Issues

#### 1. Docker Registry Connection Issues

If you encounter issues with the local Docker registry:

```bash
# Check if registry is running
docker ps | grep registry

# Restart registry if needed
docker stop registry
docker rm registry
docker run -d --name registry -p 5000:5000 --restart=always registry:2
```

#### 2. Minikube Resource Issues

If Minikube fails to start due to insufficient resources:

```bash
# Delete existing cluster
minikube delete --profile=pfe-project

# Start with fewer resources
minikube start --profile=pfe-project \
  --cpus=2 \
  --memory=4096 \
  --disk-size=10g
```

#### 3. Port Forwarding Issues

If port forwarding fails:

```bash
# Check if ports are already in use
netstat -an | grep :3000
netstat -an | grep :3001
netstat -an | grep :9090

# Kill existing port forwarding processes
pkill -f "kubectl.*port-forward"
```

#### 4. Pod Startup Issues

If pods fail to start:

```bash
# Check pod status
minikube kubectl --profile=pfe-project get pods --all-namespaces

# Check pod events
minikube kubectl --profile=pfe-project describe pod <pod-name> -n <namespace>

# Check pod logs
minikube kubectl --profile=pfe-project logs <pod-name> -n <namespace>
```

### Performance Optimization

#### 1. Increase Minikube Resources

If you have more system resources available:

```bash
# Start with more resources
minikube start --profile=pfe-project \
  --cpus=6 \
  --memory=12288 \
  --disk-size=30g
```

#### 2. Enable Docker BuildKit

For faster Docker builds:

```bash
# Enable BuildKit
export DOCKER_BUILDKIT=1

# Or set in Docker daemon configuration
echo '{"features":{"buildkit":true}}' | sudo tee /etc/docker/daemon.json
```

#### 3. Use Local Storage

For better performance, consider using local storage instead of emptyDir:

```yaml
# In Kubernetes manifests, replace emptyDir with:
volumes:
- name: data-volume
  hostPath:
    path: /tmp/multi-cloud-data
    type: DirectoryOrCreate
```

## Monitoring and Observability

### Prometheus Metrics

All services expose Prometheus metrics on `/metrics` endpoints:

- Orchestrator: http://localhost:8080/metrics
- AI Predictor: http://localhost:8081/metrics
- WASM Runtime: http://localhost:8082/metrics
- Self-Healing: http://localhost:8083/metrics

### Grafana Dashboards

Pre-configured dashboards are available in Grafana:

1. **Multi-Cloud Infrastructure Overview**
   - Cluster health scores
   - Resource utilization
   - Service performance metrics

2. **Kubernetes Cluster Metrics**
   - Node resource usage
   - Pod metrics
   - Service endpoints

### Logging

Logs can be accessed through:

```bash
# View logs for specific services
minikube kubectl --profile=pfe-project logs -f deployment/orchestrator -n multi-cloud-infra
minikube kubectl --profile=pfe-project logs -f deployment/ai-predictor -n multi-cloud-infra
minikube kubectl --profile=pfe-project logs -f deployment/wasm-runtime -n multi-cloud-infra
minikube kubectl --profile=pfe-project logs -f deployment/self-healing -n multi-cloud-infra
```

## Security Considerations

### Local Development Security

1. **Docker Registry**: The local registry is configured for development only
2. **Minikube**: Uses default Kubernetes security settings
3. **Credentials**: Cloud provider credentials are stored as Kubernetes secrets
4. **Network**: Services communicate within the Kubernetes cluster

### Production Considerations

For production deployment:

1. Use a proper container registry (ECR, ACR, GCR)
2. Implement proper RBAC and network policies
3. Use secrets management (HashiCorp Vault, AWS Secrets Manager)
4. Enable TLS for all communications
5. Implement proper monitoring and alerting

## Next Steps

After setting up the local environment:

1. **Explore the Dashboard**: Navigate to http://localhost:3000 to see the main application
2. **Check Monitoring**: Visit Grafana at http://localhost:3001 to view metrics
3. **Review Logs**: Use kubectl to check service logs
4. **Run Tests**: Execute `make test` to run all tests
5. **Start Development**: Begin implementing features in your preferred component

## Support

If you encounter issues:

1. Check the troubleshooting section above
2. Review the logs for specific error messages
3. Ensure all prerequisites are properly installed
4. Verify Docker and Minikube are running correctly
5. Check the project documentation in the `docs/` directory

For additional help, refer to:
- [Minikube Documentation](https://minikube.sigs.k8s.io/docs/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Docker Documentation](https://docs.docker.com/)
