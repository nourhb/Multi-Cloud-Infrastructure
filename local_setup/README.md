# Local Development Environment Setup

This directory contains all the necessary components to set up a complete local development environment for the Multi-Cloud Infrastructure PFE project. The setup is optimized for typical developer laptops and provides a fully self-contained environment without external cloud dependencies.

## 📋 Table of Contents

- [Prerequisites](#prerequisites)
- [System Requirements](#system-requirements)
- [Quick Start](#quick-start)
- [Detailed Setup](#detailed-setup)
- [Usage](#usage)
- [Troubleshooting](#troubleshooting)
- [Cross-Platform Support](#cross-platform-support)
- [File Structure](#file-structure)
- [Development Workflow](#development-workflow)

## 🔧 Prerequisites

### Required Tools and Versions

| Tool | Minimum Version | Recommended Version | Installation Guide |
|------|----------------|-------------------|-------------------|
| **Docker** | 20.10.x | 24.x | [Docker Installation](https://docs.docker.com/get-docker/) |
| **Docker Compose** | 2.0.x | 2.20.x | [Docker Compose Installation](https://docs.docker.com/compose/install/) |
| **Minikube** | 1.28.x | 1.33.x | [Minikube Installation](https://minikube.sigs.k8s.io/docs/start/) |
| **kubectl** | 1.26.x | 1.28.x | [kubectl Installation](https://kubernetes.io/docs/tasks/tools/) |
| **Helm** | 3.10.x | 3.13.x | [Helm Installation](https://helm.sh/docs/intro/install/) |
| **Go** | 1.20.x | 1.21.x | [Go Installation](https://golang.org/doc/install) |
| **Python** | 3.9.x | 3.11.x | [Python Installation](https://www.python.org/downloads/) |
| **Node.js** | 16.x | 18.x | [Node.js Installation](https://nodejs.org/) |
| **Rust** | 1.68.x | 1.70.x | [Rust Installation](https://rustup.rs/) |

### Optional Tools

| Tool | Purpose | Installation |
|------|---------|--------------|
| **curl** | HTTP requests for testing | Usually pre-installed |
| **wget** | File downloads | Usually pre-installed |
| **git** | Version control | [Git Installation](https://git-scm.com/downloads) |

## 💻 System Requirements

### Minimum Requirements
- **CPU**: 4 cores (Intel/AMD)
- **RAM**: 8GB
- **Storage**: 20GB free space
- **OS**: Windows 10/11, macOS 10.15+, or Linux (Ubuntu 20.04+)

### Recommended Requirements
- **CPU**: 6+ cores
- **RAM**: 16GB
- **Storage**: 50GB free space
- **Network**: Stable internet connection for initial setup

### Platform-Specific Notes

#### Windows
- Use WSL2 (Windows Subsystem for Linux 2) for best performance
- Docker Desktop with WSL2 backend
- PowerShell 7+ or Git Bash

#### macOS
- Docker Desktop for Mac
- Homebrew for package management
- Terminal or iTerm2

#### Linux
- Docker Engine
- Systemd-based distribution recommended
- Standard terminal

## 🚀 Quick Start

### Option 1: Automated Setup (Recommended)

#### Windows (PowerShell)
```powershell
# Navigate to project directory
cd C:\Users\HP ELITE\OneDrive\Bureau\pfe\local_setup

# Run automated setup
make quick-start
```

#### Linux/macOS (Bash)
```bash
# Navigate to project directory
cd /path/to/pfe/local_setup

# Run automated setup
make quick-start
```

### Option 2: Step-by-Step Setup

```bash
# 1. Check prerequisites
make check-prerequisites

# 2. Setup environment
make setup

# 3. Start all services
make start

# 4. Run validation tests
make test-env

# 5. Access services
# Dashboard: http://localhost:3000
# Grafana: http://localhost:3001 (admin/admin123)
# Prometheus: http://localhost:9090
# Mock API: http://localhost:1080
```

## 🧪 Testing and Validation

### Running Tests

The local environment includes comprehensive validation tests to ensure all components are working correctly.

#### Quick Test (Linux/macOS)
```bash
# Run all validation tests
make test-env

# View test results
cat test_output/test_results.log
```

#### Quick Test (Windows)
```powershell
# Run Windows-specific validation tests
make test-env-windows

# Or run directly with PowerShell
.\test_local_env.ps1

# View test results
Get-Content test_output\test_results.log

# Capture screenshots of web interfaces
make capture-screenshots

# Run port diagnosis
make diagnose
```

#### Detailed Testing
```bash
# Run specific test sections
./test_local_env.sh help

# Available commands:
# ./test_local_env.sh summary  - Show test summary only
# ./test_local_env.sh logs     - Show test log file
# ./test_local_env.sh clean    - Clean up test resources
```

#### Test Coverage

The validation script checks:

1. **Minikube Verification**
   - Cluster status and accessibility
   - Node readiness and resources
   - Namespace existence
   - Addon status (ingress, metrics-server, registry)

2. **Docker Container Verification**
   - Container health and status
   - Service availability
   - Resource usage monitoring
   - Log analysis for errors

3. **Kubernetes Deployment Testing**
   - Sample nginx pod deployment
   - Service accessibility
   - Pod readiness and health
   - Port forwarding verification

4. **Service Accessibility Testing**
   - Prometheus metrics endpoint
   - Grafana dashboard access
   - Mock API endpoints
   - Database connectivity

5. **Resource Usage Monitoring**
   - CPU and memory usage
   - Disk space monitoring
   - Container resource limits

6. **Common Issues Detection**
   - Pending/failed pods
   - Image pull errors
   - CrashLoopBackOff detection
   - OOMKilled pods

### Test Output Example

```bash
$ make test-env

[2024-01-01 12:00:00] Starting Enhanced Multi-Cloud Infrastructure Local Environment Validation
[2024-01-01 12:00:00] Project: multi-cloud-infra
[2024-01-01 12:00:00] Minikube Profile: pfe-project
[2024-01-01 12:00:00] Log file: test_results.log

=== Comprehensive Minikube Verification ===
[2024-01-01 12:00:01] Running test: Minikube cluster is running
✓ PASS: Minikube cluster is running
[2024-01-01 12:00:01] Running test: Kubernetes cluster is accessible
✓ PASS: Kubernetes cluster is accessible
[2024-01-01 12:00:02] Running test: All nodes are ready
✓ PASS: All nodes are ready

=== Comprehensive Docker Container Verification ===
[2024-01-01 12:00:03] Running test: Docker daemon is running
✓ PASS: Docker daemon is running
[2024-01-01 12:00:03] Running test: Prometheus container is running
✓ PASS: Prometheus container is running
[2024-01-01 12:00:04] Running test: Grafana container is running
✓ PASS: Grafana container is running

=== Comprehensive Sample Deployment Testing ===
[2024-01-01 12:00:05] Running test: Deploy nginx pod successfully
✓ PASS: Deploy nginx pod successfully
[2024-01-01 12:00:06] Running test: Nginx pod becomes ready
✓ PASS: Nginx pod becomes ready
[2024-01-01 12:00:07] Running test: Nginx service is accessible via HTTP
✓ PASS: Nginx service is accessible via HTTP

=== Comprehensive Service Accessibility Testing ===
[2024-01-01 12:00:08] Running test: Prometheus is accessible via HTTP
✓ PASS: Prometheus is accessible via HTTP
[2024-01-01 12:00:09] Running test: Grafana is accessible via HTTP
✓ PASS: Grafana is accessible via HTTP
[2024-01-01 12:00:10] Running test: Mock API health endpoint is accessible
✓ PASS: Mock API health endpoint is accessible

=== Enhanced Test Summary ===

Total tests run: 25
Passed: 25
Failed: 0
Warnings: 0
Success rate: 100%

🎉 All tests passed! Your local environment is ready for development.

Access your services:
- Dashboard: http://localhost:3000
- Grafana: http://localhost:3001 (admin/admin123)
- Prometheus: http://localhost:9090
- Mock API: http://localhost:1080
- Nginx Test: http://localhost:8080

Test results saved to: test_results.log
```

### Troubleshooting Tests

If tests fail, follow these steps:

1. **Check the logs**: Review `test_output/test_results.log` for detailed error information
2. **Verify prerequisites**: Ensure all required tools are installed and up to date
3. **Clean restart**: Run `make test-clean` and restart the environment
4. **Check documentation**: Review `troubleshoot.md` for common issues and solutions

#### Common Test Issues

| Issue | Solution |
|-------|----------|
| Minikube not running | `minikube start --profile=pfe-project` |
| Docker containers failing | `docker-compose down && docker-compose up -d` |
| Port conflicts | Check for processes using ports 8080, 9090, 3001, 1080 |
| Resource constraints | Increase Minikube memory: `minikube start --memory=8192` |

### Service Verification Commands

#### Manual Service Testing (Linux/macOS)
```bash
# Test Nginx accessibility
curl -s http://localhost:8080/health

# Test Prometheus API
curl -s http://localhost:9090/api/v1/status/config

# Test Grafana health
curl -s http://localhost:3001/api/health

# Test Mock API
curl -s http://localhost:1080/health

# Test Redis connectivity
docker exec multi-cloud-redis redis-cli ping

# Test PostgreSQL connectivity
docker exec multi-cloud-postgres pg_isready -U admin -d multi_cloud_infra
```

#### Manual Service Testing (Windows)
```powershell
# Test Nginx accessibility
Invoke-WebRequest -Uri "http://localhost:8080/health" -UseBasicParsing | Select-Object -ExpandProperty StatusCode

# Test Prometheus API
Invoke-WebRequest -Uri "http://localhost:9090/api/v1/status/config" -UseBasicParsing | Select-Object -ExpandProperty StatusCode

# Test Grafana health
Invoke-WebRequest -Uri "http://localhost:3001/api/health" -UseBasicParsing | Select-Object -ExpandProperty StatusCode

# Test Mock API
Invoke-WebRequest -Uri "http://localhost:1080/health" -UseBasicParsing | Select-Object -ExpandProperty StatusCode

# Test Redis connectivity
docker exec multi-cloud-redis redis-cli ping

# Test PostgreSQL connectivity
docker exec multi-cloud-postgres pg_isready -U admin -d multi_cloud_infra
```

### Visual Confirmation

The project includes screenshot capture functionality to visually verify that web interfaces are accessible.

#### Capture Screenshots (Windows)
```powershell
# Capture screenshots of all web interfaces
make capture-screenshots

# Or run directly
.\capture_screenshots.ps1

# Screenshots will be saved to:
# - test_output/health_endpoint.png
# - test_output/prometheus.png
# - test_output/grafana.png
```

#### Screenshot Requirements
- **nircmd** (recommended): Download from https://www.nirsoft.net/utils/nircmd.html
- **System.Drawing** (fallback): Available in most PowerShell installations
- **Manual verification** (fallback): Opens browser for manual checking

### Advanced Troubleshooting

#### Port Diagnosis
```powershell
# Diagnose port 1080 issues
make diagnose

# Or run directly with custom port
.\diagnose_port.ps1 1080

# Check specific issues
.\diagnose_port.ps1 1080 -Verbose
```

#### Common Issues and Solutions

**Health endpoint not accessible:**
```powershell
# Check if minikube tunnel is needed
minikube tunnel --dry-run

# Start tunnel if needed
minikube tunnel

# Check container status
docker ps --filter "name=mock-api"

# Check container logs
docker logs multi-cloud-mock-api
```

**PowerShell curl alias:**
```powershell
# Use Invoke-WebRequest instead of curl
Invoke-WebRequest -Uri "http://localhost:1080/health" -UseBasicParsing

# Or use curl.exe
curl.exe http://localhost:1080/health
```

**Port conflicts:**
```powershell
# Check what's using port 1080
netstat -aon | findstr :1080

# Kill conflicting process (replace PID)
taskkill /PID <PID> /F
```

#### Manual Service Testing (Windows)
```powershell
# Test Mock API health endpoint
Invoke-WebRequest -Uri "http://localhost:1080/health" -UseBasicParsing

# Test Prometheus API
Invoke-WebRequest -Uri "http://localhost:9090/api/v1/status/config" -UseBasicParsing

# Test Grafana health
Invoke-WebRequest -Uri "http://localhost:3001/api/health" -UseBasicParsing

# Test Mock API AWS endpoint
Invoke-WebRequest -Uri "http://localhost:1080/aws/ec2/instances" -UseBasicParsing

# Test Redis connectivity
docker exec multi-cloud-redis redis-cli ping

# Test PostgreSQL connectivity
docker exec multi-cloud-postgres pg_isready -U admin -d multi_cloud_infra

# Use the diagnosis script for comprehensive testing
.\diagnose_port.ps1 1080 -Verbose
```

#### Browser Access
- **Grafana Dashboard**: http://localhost:3001 (admin/admin123)
- **Prometheus UI**: http://localhost:9090
- **Mock API Documentation**: http://localhost:1080/mockserver/dashboard
- **MinIO Console**: http://localhost:9001 (minioadmin/minio123)
- **Kibana**: http://localhost:5601
- **Jaeger Tracing**: http://localhost:16686
- **Vault UI**: http://localhost:8200
make setup

# 3. Start all services
make start

# 4. Deploy to Kubernetes
make deploy

# 5. Setup port forwarding
make port-forward

# 6. Run validation tests
make test
```

## 📖 Detailed Setup

### 1. Prerequisites Check

Before starting, ensure all required tools are installed:

```bash
# Check if tools are available
docker --version
docker-compose --version
kubectl version --client
minikube version
helm version
go version
python3 --version
node --version
cargo --version
```

### 2. Minikube Configuration

The project uses a custom Minikube profile with optimized settings:

```bash
# Start Minikube with optimal configuration
./minikube_setup.sh start

# Configuration details:
# - Profile: pfe-project
# - CPUs: 4 cores
# - Memory: 8GB RAM
# - Disk: 20GB
# - Driver: Docker
# - Addons: Ingress, Metrics Server, Registry
```

### 3. Docker Environment

A local Docker registry is used for storing custom images:

```bash
# Start local registry
docker run -d --name registry -p 5000:5000 --restart=always registry:2

# Registry URL: localhost:5000
# Used for: orchestrator, ai-predictor, wasm-runtime, self-healing, dashboard
```

### 4. Infrastructure Services

Docker Compose provides mock services for development:

```bash
# Start infrastructure services
docker-compose up -d

# Services included:
# - Redis (caching)
# - PostgreSQL (database)
# - MinIO (object storage)
# - Elasticsearch + Kibana (logging)
# - Jaeger (tracing)
# - Vault (secrets)
# - Mock API (cloud provider simulation)
```

### 5. Kubernetes Deployment

Deploy the application stack to Kubernetes:

```bash
# Deploy namespaces and monitoring
make deploy

# Verify deployment
kubectl get pods --all-namespaces
```

## 🎯 Usage

### Common Commands

```bash
# Start development environment
make dev

# Check status
make status

# View logs
make logs

# Run tests
make test

# Stop environment
make stop

# Clean up
make clean
```

### Accessing Services

Once deployed, access the following services:

| Service | URL | Credentials | Purpose |
|---------|-----|-------------|---------|
| **Dashboard** | http://localhost:3000 | - | Main application UI |
| **Grafana** | http://localhost:3001 | admin/admin123 | Monitoring dashboards |
| **Prometheus** | http://localhost:9090 | - | Metrics collection |
| **MinIO Console** | http://localhost:9001 | minioadmin/minio123 | Object storage management |
| **Kibana** | http://localhost:5601 | - | Log visualization |
| **Jaeger** | http://localhost:16686 | - | Distributed tracing |
| **Vault** | http://localhost:8200 | dev-token-123 | Secrets management |

### Testing Deployment

Test the environment with the sample Nginx pod:

```bash
# Deploy test pod
kubectl apply -f nginx-pod.yaml

# Check pod status
kubectl get pods -n multi-cloud-infra

# Test connectivity
kubectl port-forward -n multi-cloud-infra service/nginx-test-service 8080:80 &
curl http://localhost:8080/health
```

## 🔧 Troubleshooting

### Common Issues and Solutions

#### 1. Minikube Startup Issues

**Problem**: Minikube fails to start
```bash
# Error: "Failed to start minikube cluster"
```

**Solutions**:
```bash
# Check Docker is running
docker info

# Delete existing cluster
minikube delete --profile=pfe-project

# Start with fewer resources
minikube start --profile=pfe-project --cpus=2 --memory=4096

# Check system resources
free -h
df -h
```

#### 2. Docker Registry Issues

**Problem**: Cannot pull images from local registry
```bash
# Error: "Failed to pull image"
```

**Solutions**:
```bash
# Check registry is running
docker ps | grep registry

# Restart registry
docker stop registry
docker rm registry
docker run -d --name registry -p 5000:5000 --restart=always registry:2

# Configure Docker daemon (Linux/macOS)
echo '{"insecure-registries": ["localhost:5000"]}' | sudo tee /etc/docker/daemon.json
sudo systemctl restart docker
```

#### 3. Port Conflicts

**Problem**: Ports already in use
```bash
# Error: "Address already in use"
```

**Solutions**:
```bash
# Check port usage
netstat -tulpn | grep :3000
netstat -tulpn | grep :9090

# Kill conflicting processes
sudo lsof -ti:3000 | xargs kill -9
sudo lsof -ti:9090 | xargs kill -9

# Use different ports
kubectl port-forward -n multi-cloud-infra service/dashboard 3001:3000
```

#### 4. Resource Exhaustion

**Problem**: System becomes slow or unresponsive
```bash
# Symptoms: High CPU/memory usage, slow response
```

**Solutions**:
```bash
# Check resource usage
top
htop

# Reduce Minikube resources
minikube stop --profile=pfe-project
minikube start --profile=pfe-project --cpus=2 --memory=4096

# Stop unnecessary services
docker-compose stop elasticsearch kibana jaeger
```

#### 5. Pod Startup Failures

**Problem**: Pods stuck in Pending or CrashLoopBackOff
```bash
# Check pod status
kubectl get pods --all-namespaces
```

**Solutions**:
```bash
# Check pod events
kubectl describe pod <pod-name> -n <namespace>

# Check pod logs
kubectl logs <pod-name> -n <namespace>

# Check node resources
kubectl top nodes
kubectl describe nodes

# Restart problematic pods
kubectl delete pod <pod-name> -n <namespace>
```

### Platform-Specific Issues

#### Windows (WSL2)

**Problem**: Docker not accessible from WSL2
```bash
# Solution: Ensure Docker Desktop is configured for WSL2
# In Docker Desktop settings:
# - Enable "Use the WSL 2 based engine"
# - Enable "Enable integration with my default WSL distro"
```

**Problem**: Minikube fails with hypervisor error
```bash
# Solution: Use Docker driver
minikube start --driver=docker --profile=pfe-project
```

#### macOS

**Problem**: Docker Desktop resource limits
```bash
# Solution: Increase Docker Desktop resources
# In Docker Desktop settings:
# - Memory: 8GB+
# - CPUs: 4+
# - Disk: 50GB+
```

**Problem**: Minikube timeout on startup
```bash
# Solution: Increase timeout
minikube start --profile=pfe-project --wait-timeout=10m
```

#### Linux

**Problem**: Permission denied for Docker
```bash
# Solution: Add user to docker group
sudo usermod -aG docker $USER
newgrp docker
```

**Problem**: Systemd service conflicts
```bash
# Solution: Stop conflicting services
sudo systemctl stop kubelet
sudo systemctl disable kubelet
```

### Getting Help

If you encounter issues not covered here:

1. **Check logs**: `make logs`
2. **Run diagnostics**: `make test`
3. **Check system resources**: `make status`
4. **Review configuration**: Check all YAML files in `config/`
5. **Search issues**: Look for similar problems in the troubleshooting section

## 🌐 Cross-Platform Support

### Windows Support

- **WSL2**: Recommended for best performance
- **Docker Desktop**: Required with WSL2 backend
- **PowerShell**: Use PowerShell 7+ for better compatibility
- **Git Bash**: Alternative terminal option

### macOS Support

- **Docker Desktop**: Native support
- **Homebrew**: Package management
- **Terminal**: Built-in terminal or iTerm2
- **Rosetta**: For Apple Silicon Macs

### Linux Support

- **Docker Engine**: Native installation
- **Systemd**: Service management
- **Package managers**: apt, yum, dnf
- **Terminal**: Any modern terminal emulator

### Environment Variables

The setup automatically detects the platform and configures accordingly:

```bash
# Platform detection
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    # Linux configuration
elif [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS configuration
elif [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]]; then
    # Windows configuration
fi
```

## 📁 File Structure

```
local_setup/
├── README.md                 # This file - setup instructions
├── Makefile                  # Build automation and common tasks
├── minikube_setup.sh         # Minikube cluster management
├── docker-compose.yml        # Infrastructure services
├── nginx-pod.yaml           # Sample Kubernetes deployment
├── mock-config/             # Mock API configurations
│   └── mock-expectations.json
└── init-scripts/            # Database initialization
    └── init.sql
```

### File Purposes

- **`README.md`**: Complete setup and troubleshooting guide
- **`Makefile`**: Automation for common development tasks
- **`minikube_setup.sh`**: Minikube cluster lifecycle management
- **`docker-compose.yml`**: Local infrastructure services
- **`nginx-pod.yaml`**: Sample deployment for testing
- **`mock-config/`**: Mock services configuration
- **`init-scripts/`**: Database and service initialization

## 🔄 Development Workflow

### Daily Development

```bash
# Start work
make dev

# Make changes to code
# ... edit files ...

# Test changes
make test

# View logs
make logs

# Stop work
make stop
```

### Adding New Services

1. **Create Dockerfile** in service directory
2. **Add to Makefile** build targets
3. **Create Kubernetes manifests** in `config/k8s/services/`
4. **Update docker-compose.yml** if needed
5. **Test deployment** with `make deploy`

### Debugging

```bash
# Check service status
make status

# View specific logs
kubectl logs -f deployment/<service> -n multi-cloud-infra

# Access service shell
kubectl exec -it <pod-name> -n multi-cloud-infra -- /bin/sh

# Port forward for debugging
kubectl port-forward -n multi-cloud-infra service/<service> <local-port>:<service-port>
```

### Performance Optimization

- **Resource monitoring**: Use `make status` regularly
- **Clean up**: Run `make clean` periodically
- **Image optimization**: Use multi-stage Dockerfiles
- **Caching**: Leverage Docker layer caching

## 📞 Support

For additional support:

1. **Documentation**: Check the main project README
2. **Issues**: Review troubleshooting section above
3. **Logs**: Use `make logs` for detailed information
4. **Community**: Check project discussions and issues

---

**Note**: This local setup is designed to be completely self-contained and does not require any external cloud resources. All services run locally for development and testing purposes.
