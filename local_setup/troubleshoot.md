# Troubleshooting Guide
## Multi-Cloud Infrastructure PFE Project

This guide provides solutions for common issues encountered during local environment setup and testing.

## Table of Contents
- [Minikube Issues](#minikube-issues)
- [Docker Issues](#docker-issues)
- [Kubernetes Issues](#kubernetes-issues)
- [Network Issues](#network-issues)
- [Resource Issues](#resource-issues)
- [Service Issues](#service-issues)
- [Database Issues](#database-issues)
- [General Issues](#general-issues)

---

## Minikube Issues

### Minikube fails to start

**Error**: `minikube start` fails with insufficient memory or driver issues

**Causes**:
- Insufficient system memory (less than 8GB available)
- Docker driver not available
- Hypervisor conflicts
- Disk space issues

**Solutions**:
```bash
# Check available memory
free -h

# Increase Minikube memory allocation
minikube start --profile=pfe-project --memory=8192 --cpus=4 --disk-size=20g

# Use Docker driver explicitly
minikube start --profile=pfe-project --driver=docker --memory=8192 --cpus=4

# Clean up and restart
minikube delete --profile=pfe-project
minikube start --profile=pfe-project --memory=8192 --cpus=4
```

### Minikube cluster not accessible

**Error**: `kubectl cluster-info` returns connection refused

**Causes**:
- Minikube stopped unexpectedly
- Profile mismatch
- Network configuration issues

**Solutions**:
```bash
# Check Minikube status
minikube status --profile=pfe-project

# Restart Minikube
minikube stop --profile=pfe-project
minikube start --profile=pfe-project

# Verify cluster access
minikube kubectl --profile=pfe-project cluster-info

# Check if kubectl is configured correctly
kubectl config current-context
```

### Minikube addons not working

**Error**: Ingress, metrics-server, or registry addons not enabled

**Causes**:
- Addons not installed during startup
- Insufficient resources
- Configuration conflicts

**Solutions**:
```bash
# Enable required addons
minikube addons enable ingress --profile=pfe-project
minikube addons enable metrics-server --profile=pfe-project
minikube addons enable registry --profile=pfe-project

# Verify addon status
minikube addons list --profile=pfe-project

# Restart Minikube with addons
minikube stop --profile=pfe-project
minikube start --profile=pfe-project --addons=ingress,metrics-server,registry
```

---

## Docker Issues

### Docker daemon not running

**Error**: `docker info` returns "connection refused" or "file specified is not found"

**Causes**:
- Docker Desktop not started
- Docker service stopped
- Permission issues

**Solutions**:
```bash
# Start Docker Desktop (Windows/macOS)
# On Windows: Start Docker Desktop from Start Menu
# On macOS: open -a Docker

# Start Docker service (Linux)
sudo systemctl start docker
sudo systemctl enable docker

# Verify Docker is running
docker info

# Check Docker version
docker --version
```

### Docker containers failing to start

**Error**: Containers exit immediately or show "failed to start" errors

**Causes**:
- Port conflicts
- Image pull failures
- Insufficient resources
- Configuration errors

**Solutions**:
```bash
# Check for port conflicts
netstat -tulpn | grep :8080
netstat -tulpn | grep :9090
netstat -tulpn | grep :3001

# Pull images manually
docker pull redis:7-alpine
docker pull postgres:15-alpine
docker pull prom/prometheus:latest
docker pull grafana/grafana:latest

# Check container logs
docker logs <container-name>

# Restart Docker Compose services
docker-compose down
docker-compose up -d

# Check resource usage
docker stats --no-stream
```

### Docker image pull errors

**Error**: `failed to resolve reference` or `pull access denied`

**Causes**:
- Network connectivity issues
- Registry authentication problems
- Image not found

**Solutions**:
```bash
# Check network connectivity
ping docker.io

# Configure Docker registry mirrors (if needed)
# Edit /etc/docker/daemon.json
{
  "registry-mirrors": ["https://mirror.gcr.io"]
}

# Restart Docker daemon
sudo systemctl restart docker

# Try pulling with different tags
docker pull redis:7
docker pull postgres:15
```

---

## Kubernetes Issues

### Pods stuck in Pending state

**Error**: Pods show `Pending` status for extended periods

**Causes**:
- Insufficient resources
- Node not ready
- Image pull issues
- Storage problems

**Solutions**:
```bash
# Check pod details
kubectl describe pod <pod-name> -n <namespace>

# Check node resources
kubectl top nodes
kubectl describe nodes

# Check events
kubectl get events --all-namespaces --sort-by='.lastTimestamp'

# Scale down resource requests
# Edit deployment/pod YAML to reduce CPU/memory requests

# Check if nodes are ready
kubectl get nodes
```

### Pods in CrashLoopBackOff

**Error**: Pods restarting repeatedly with `CrashLoopBackOff` status

**Causes**:
- Application errors
- Configuration issues
- Resource limits exceeded
- Missing dependencies

**Solutions**:
```bash
# Check pod logs
kubectl logs <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace> --previous

# Check pod events
kubectl describe pod <pod-name> -n <namespace>

# Verify configuration
kubectl get configmap <configmap-name> -n <namespace> -o yaml
kubectl get secret <secret-name> -n <namespace> -o yaml

# Check resource limits
kubectl top pods -n <namespace>
```

### Image pull errors

**Error**: `ErrImagePull` or `ImagePullBackOff` status

**Causes**:
- Image not found in registry
- Authentication issues
- Network problems
- Wrong image name/tag

**Solutions**:
```bash
# Check image pull policy
kubectl get pod <pod-name> -n <namespace> -o yaml | grep imagePullPolicy

# Verify image exists
docker pull <image-name>:<tag>

# Use local images with Minikube
eval $(minikube docker-env --profile=pfe-project)
docker build -t <image-name>:<tag> .

# Check Minikube registry
minikube addons list --profile=pfe-project | grep registry
```

---

## Network Issues

### Services not accessible

**Error**: Cannot access services via `minikube service` or port forwarding

**Causes**:
- Service not created
- Port forwarding not established
- Network policy restrictions
- Firewall blocking

**Solutions**:
```bash
# Check service status
kubectl get services -n <namespace>

# Verify service endpoints
kubectl get endpoints -n <namespace>

# Start port forwarding
kubectl port-forward -n <namespace> service/<service-name> <local-port>:<service-port> &

# Use minikube service
minikube service <service-name> -n <namespace> --profile=pfe-project

# Check network policies
kubectl get networkpolicies --all-namespaces
```

### Port conflicts

**Error**: `bind: address already in use` or service not accessible

**Causes**:
- Multiple services using same port
- Port forwarding conflicts
- System services using ports

**Solutions**:
```bash
# Check port usage
netstat -tulpn | grep :8080
lsof -i :8080

# Kill conflicting processes
sudo kill -9 <pid>

# Use different ports
kubectl port-forward -n <namespace> service/<service-name> 8081:80 &

# Update service configuration
# Change targetPort in service YAML
```

---

## Resource Issues

### High CPU/Memory usage

**Error**: System becomes unresponsive or pods get OOMKilled

**Causes**:
- Too many containers running
- Resource limits too high
- Memory leaks
- Insufficient system resources

**Solutions**:
```bash
# Check system resources
htop
free -h
df -h

# Check container resource usage
docker stats --no-stream

# Check Kubernetes resource usage
kubectl top nodes
kubectl top pods --all-namespaces

# Reduce resource limits
# Edit deployment YAML files to lower CPU/memory requests

# Scale down deployments
kubectl scale deployment <deployment-name> -n <namespace> --replicas=1
```

### Disk space issues

**Error**: `no space left on device` or container creation fails

**Causes**:
- Docker images consuming space
- Log files accumulation
- Volume data growth

**Solutions**:
```bash
# Check disk usage
df -h
du -sh /var/lib/docker

# Clean up Docker
docker system prune -a
docker volume prune

# Clean up Kubernetes
kubectl delete pods --field-selector=status.phase=Failed --all-namespaces
kubectl delete pods --field-selector=status.phase=Succeeded --all-namespaces

# Clean up Minikube
minikube ssh --profile=pfe-project "sudo rm -rf /var/lib/minikube/containerd"
```

---

## Service Issues

### Prometheus not accessible

**Error**: Cannot access Prometheus on port 9090

**Causes**:
- Prometheus container not running
- Configuration errors
- Port conflicts
- Network issues

**Solutions**:
```bash
# Check Prometheus container
docker ps | grep prometheus

# Check Prometheus logs
docker logs <prometheus-container-name>

# Verify configuration
docker exec <prometheus-container-name> cat /etc/prometheus/prometheus.yml

# Test connectivity
curl -v http://localhost:9090/api/v1/status/config

# Restart Prometheus
docker-compose restart prometheus
```

### Grafana not accessible

**Error**: Cannot access Grafana on port 3001

**Causes**:
- Grafana container not running
- Database connection issues
- Configuration problems
- Port conflicts

**Solutions**:
```bash
# Check Grafana container
docker ps | grep grafana

# Check Grafana logs
docker logs <grafana-container-name>

# Verify database connection
docker exec <grafana-container-name> grafana-cli admin reset-admin-password admin123

# Test connectivity
curl -v http://localhost:3001/api/health

# Restart Grafana
docker-compose restart grafana
```

### Mock API not responding

**Error**: Mock API endpoints return errors or timeouts

**Causes**:
- MockServer container not running
- Configuration file issues
- Port conflicts
- Network problems

**Solutions**:
```bash
# Check MockServer container
docker ps | grep mock-api

# Check MockServer logs
docker logs <mock-api-container-name>

# Verify expectations file
docker exec <mock-api-container-name> cat /config/mock-expectations.json

# Test endpoints
curl -v http://localhost:1080/health
curl -v http://localhost:1080/aws/ec2/instances

# Restart MockServer
docker-compose restart mock-api
```

---

## Database Issues

### PostgreSQL connection failures

**Error**: Cannot connect to PostgreSQL or queries fail

**Causes**:
- PostgreSQL container not running
- Authentication issues
- Database not initialized
- Port conflicts

**Solutions**:
```bash
# Check PostgreSQL container
docker ps | grep postgres

# Check PostgreSQL logs
docker logs <postgres-container-name>

# Test connection
docker exec <postgres-container-name> pg_isready -U admin -d multi_cloud_infra

# Reset database
docker-compose down -v
docker-compose up -d postgres

# Initialize database manually
docker exec -i <postgres-container-name> psql -U admin -d multi_cloud_infra < init-scripts/init.sql
```

### Redis connection failures

**Error**: Cannot connect to Redis or operations fail

**Causes**:
- Redis container not running
- Authentication issues
- Memory limits exceeded
- Network problems

**Solutions**:
```bash
# Check Redis container
docker ps | grep redis

# Check Redis logs
docker logs <redis-container-name>

# Test connection
docker exec <redis-container-name> redis-cli ping

# Check Redis memory
docker exec <redis-container-name> redis-cli info memory

# Restart Redis
docker-compose restart redis
```

---

## Windows-Specific Issues

### PowerShell curl alias issue

**Error**: `curl` command behaves differently than expected

**Causes**:
- PowerShell aliases `curl` to `Invoke-WebRequest`
- Different syntax and behavior from Unix curl

**Solutions**:
```powershell
# Use Invoke-WebRequest instead of curl
Invoke-WebRequest -Uri "http://localhost:1080/health" -UseBasicParsing

# Use curl.exe if available
curl.exe -s http://localhost:1080/health

# Use WSL2 bash if available
wsl curl -s http://localhost:1080/health

# Test with the diagnosis script
.\diagnose_port.ps1 1080
```

### Health endpoint accessibility issues

**Error**: `http://localhost:1080/health` returns connection refused, 404, or timeout

**Causes**:
- Mock API container not running
- Port mapping issue in docker-compose.yml
- Firewall blocking port 1080
- Service not started properly
- Minikube tunnel not running for LoadBalancer services

**Solutions**:
```powershell
# Check if container is running
docker ps --filter "name=mock-api"

# Check container logs
docker logs multi-cloud-mock-api

# Restart the container
docker restart multi-cloud-mock-api

# Check port mapping
docker port multi-cloud-mock-api

# Test port connectivity
Test-NetConnection -ComputerName localhost -Port 1080

# Check if minikube tunnel is needed
minikube tunnel --dry-run

# Start minikube tunnel if needed
minikube tunnel

# Check Kubernetes services
kubectl get services --all-namespaces

# Test with Invoke-WebRequest
Invoke-WebRequest -Uri "http://localhost:1080/health" -UseBasicParsing | Select-Object -ExpandProperty StatusCode
```

### Port 1080 binding issues

**Error**: Port 1080 is not bound to the expected service

**Causes**:
- Wrong service is using port 1080
- Port conflict with other applications
- Docker container not properly configured

**Solutions**:
```powershell
# Check what's using port 1080
netstat -aon | findstr :1080

# Check Docker containers using port 1080
docker ps --format "{{.Names}}\t{{.Ports}}" | findstr :1080

# Kill process using port 1080 (if needed)
# Replace PID with actual process ID
taskkill /PID <PID> /F

# Restart Docker containers
docker-compose down
docker-compose up -d

# Verify port binding
docker port multi-cloud-mock-api
```

### Minikube tunnel issues

**Error**: LoadBalancer services are not accessible from localhost

**Causes**:
- Minikube tunnel is not running
- Tunnel process was interrupted
- Network conflicts

**Solutions**:
```powershell
# Check tunnel status
minikube tunnel --dry-run

# Start tunnel in background
Start-Process -FilePath "minikube" -ArgumentList "tunnel" -WindowStyle Hidden

# Or start tunnel in new window
minikube tunnel

# Check if tunnel is working
kubectl get services --all-namespaces

# Test service accessibility
minikube service <service-name> --url
```

### Windows-specific Docker issues

**Error**: Docker commands fail or containers don't start

**Causes**:
- Docker Desktop not running
- WSL2 integration issues
- Insufficient resources allocated to Docker Desktop

**Solutions**:
```powershell
# Check Docker Desktop status
docker info

# Start Docker Desktop if not running
Start-Process "Docker Desktop"

# Check WSL2 integration
wsl --list --verbose

# Increase Docker Desktop resources
# In Docker Desktop settings:
# - Memory: 8GB+
# - CPUs: 4+
# - Disk: 50GB+
```

### PowerShell execution policy

**Error**: Cannot run PowerShell scripts

**Causes**:
- Execution policy prevents script execution
- Script not signed

**Solutions**:
```powershell
# Check current execution policy
Get-ExecutionPolicy

# Set execution policy for current user
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser

# Run script with bypass
powershell -ExecutionPolicy Bypass -File test_local_env.ps1
```

### WSL2 integration issues

**Error**: Docker not accessible from WSL2 or commands fail

**Causes**:
- WSL2 not properly configured
- Docker Desktop WSL2 integration disabled
- Network connectivity issues

**Solutions**:
```powershell
# Enable WSL2 integration in Docker Desktop
# Settings > Resources > WSL Integration > Enable integration with my default WSL distro

# Update WSL2
wsl --update

# Restart WSL2
wsl --shutdown
wsl

# Check WSL2 version
wsl --list --verbose
```

## General Issues

### Script permission errors

**Error**: `Permission denied` when running shell scripts

**Causes**:
- Scripts not executable
- Wrong file permissions
- Windows line endings

**Solutions**:
```bash
# Make scripts executable
chmod +x *.sh
chmod +x scripts/*.sh

# Fix line endings (if on Windows)
dos2unix *.sh
dos2unix scripts/*.sh

# Run with bash explicitly
bash script-name.sh

# On Windows, use PowerShell scripts instead
.\test_local_env.ps1
```

### Environment variable issues

**Error**: Scripts fail due to missing environment variables

**Causes**:
- Variables not set
- Wrong variable names
- Path issues

**Solutions**:
```bash
# Check environment variables
env | grep -i minikube
env | grep -i docker

# Set variables explicitly
export MINIKUBE_PROFILE=pfe-project
export DOCKER_REGISTRY=localhost:5000

# Source environment file
source .env
```

### Test failures

**Error**: Validation tests fail with various errors

**Causes**:
- Services not ready
- Network timeouts
- Configuration issues
- Resource constraints

**Solutions**:
```bash
# Run tests with verbose output
./test_local_env.sh

# Check test logs
cat test_results.log

# Run individual test sections
# Edit test script to run specific functions

# Increase timeouts
# Modify TIMEOUT_SECONDS in test script

# Check service readiness
docker-compose ps
kubectl get pods --all-namespaces
```

---

## Quick Diagnostic Commands

### System Health Check
```bash
# Check all services status
echo "=== Docker Services ==="
docker-compose ps

echo "=== Kubernetes Pods ==="
kubectl get pods --all-namespaces

echo "=== System Resources ==="
free -h
df -h

echo "=== Network Ports ==="
netstat -tulpn | grep -E ':(80|8080|9090|3001|1080)'
```

### Service Connectivity Test
```bash
# Test all service endpoints
curl -s http://localhost:9090/api/v1/status/config | jq . || echo "Prometheus: FAIL"
curl -s http://localhost:3001/api/health | jq . || echo "Grafana: FAIL"
curl -s http://localhost:1080/health | jq . || echo "Mock API: FAIL"
docker exec multi-cloud-redis redis-cli ping || echo "Redis: FAIL"
docker exec multi-cloud-postgres pg_isready -U admin -d multi_cloud_infra || echo "PostgreSQL: FAIL"
```

### Log Analysis
```bash
# Check recent errors across all containers
docker ps --format "{{.Names}}" | xargs -I {} sh -c 'echo "=== {} ==="; docker logs {} --tail 10 | grep -i error'

# Check Kubernetes events
kubectl get events --all-namespaces --sort-by='.lastTimestamp' | tail -20
```

---

## Getting Help

If you continue to experience issues:

1. **Check the logs**: Review `test_results.log` for detailed error information
2. **Verify prerequisites**: Ensure all required tools are installed and up to date
3. **Clean restart**: Run `make clean` and restart the environment
4. **Check documentation**: Review the main README.md for setup instructions
5. **System requirements**: Ensure your system meets the minimum requirements (16GB RAM, 4-core CPU)

### Useful Resources
- [Minikube Documentation](https://minikube.sigs.k8s.io/docs/)
- [Docker Documentation](https://docs.docker.com/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)

---

*Last updated: $(date)*
