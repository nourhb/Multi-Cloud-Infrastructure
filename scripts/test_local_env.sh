#!/bin/bash

# Enhanced Local Environment Validation Test Script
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
DOCKER_REGISTRY="localhost:5000"
LOG_FILE="test_results.log"
TIMEOUT_SECONDS=30

# Test counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
WARNING_TESTS=0

# Initialize log file
init_logging() {
    echo "=== Multi-Cloud Infrastructure Test Results ===" > "$LOG_FILE"
    echo "Date: $(date)" >> "$LOG_FILE"
    echo "Environment: $(uname -s) $(uname -r)" >> "$LOG_FILE"
    echo "User: $(whoami)" >> "$LOG_FILE"
    echo "" >> "$LOG_FILE"
}

# Logging functions
log() {
    local message="[$(date +'%Y-%m-%d %H:%M:%S')] $1"
    echo -e "${GREEN}$message${NC}"
    echo "$message" >> "$LOG_FILE"
}

warn() {
    local message="[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1"
    echo -e "${YELLOW}$message${NC}"
    echo "$message" >> "$LOG_FILE"
}

error() {
    local message="[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1"
    echo -e "${RED}$message${NC}"
    echo "$message" >> "$LOG_FILE"
}

info() {
    local message="[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $1"
    echo -e "${BLUE}$message${NC}"
    echo "$message" >> "$LOG_FILE"
}

# Enhanced test function with timeout and detailed logging
run_test() {
    local test_name="$1"
    local test_command="$2"
    local timeout="${3:-$TIMEOUT_SECONDS}"
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    log "Running test: $test_name"
    echo "Command: $test_command" >> "$LOG_FILE"
    
    # Run test with timeout
    if timeout "$timeout" bash -c "$test_command" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS${NC}: $test_name"
        echo "Result: PASS" >> "$LOG_FILE"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "${RED}✗ FAIL${NC}: $test_name"
        echo "Result: FAIL" >> "$LOG_FILE"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
}

# Run test with warning (non-critical failure)
run_test_warning() {
    local test_name="$1"
    local test_command="$2"
    local timeout="${3:-$TIMEOUT_SECONDS}"
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    log "Running test: $test_name"
    echo "Command: $test_command" >> "$LOG_FILE"
    
    if timeout "$timeout" bash -c "$test_command" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS${NC}: $test_name"
        echo "Result: PASS" >> "$LOG_FILE"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "${YELLOW}⚠ WARNING${NC}: $test_name"
        echo "Result: WARNING" >> "$LOG_FILE"
        WARNING_TESTS=$((WARNING_TESTS + 1))
        return 1
    fi
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Enhanced Minikube verification
check_minikube_comprehensive() {
    log "=== Comprehensive Minikube Verification ==="
    
    # Check if Minikube is installed
    if ! command_exists minikube; then
        error "Minikube is not installed"
        echo "Please install Minikube from: https://minikube.sigs.k8s.io/docs/start/"
        return 1
    fi
    
    # Check Minikube version
    local minikube_version=$(minikube version --short 2>/dev/null || echo "unknown")
    info "Minikube version: $minikube_version"
    
    # Check if Minikube is running
    run_test "Minikube cluster is running" "minikube status --profile=$MINIKUBE_PROFILE | grep -q 'Running'"
    
    # Get cluster info with detailed output
    log "Getting cluster information..."
    local cluster_info=$(minikube kubectl --profile=$MINIKUBE_PROFILE cluster-info 2>/dev/null || echo "Failed to get cluster info")
    info "Cluster info: $cluster_info"
    echo "Cluster info: $cluster_info" >> "$LOG_FILE"
    
    # Check cluster accessibility
    run_test "Kubernetes cluster is accessible" "minikube kubectl --profile=$MINIKUBE_PROFILE cluster-info >/dev/null 2>&1"
    
    # Check if nodes are ready
    run_test "All nodes are ready" "minikube kubectl --profile=$MINIKUBE_PROFILE get nodes --no-headers | grep -v 'Ready' | wc -l | grep -q '^0$'"
    
    # Get detailed node information
    log "Node information:"
    minikube kubectl --profile=$MINIKUBE_PROFILE get nodes -o wide >> "$LOG_FILE" 2>&1 || true
    
    # Check cluster resources
    local node_count=$(minikube kubectl --profile=$MINIKUBE_PROFILE get nodes --no-headers | wc -l)
    info "Cluster has $node_count node(s)"
    
    # Check if namespaces exist
    run_test "multi-cloud-infra namespace exists" "minikube kubectl --profile=$MINIKUBE_PROFILE get namespace multi-cloud-infra >/dev/null 2>&1"
    run_test "monitoring namespace exists" "minikube kubectl --profile=$MINIKUBE_PROFILE get namespace monitoring >/dev/null 2>&1"
    
    # Check Minikube addons
    log "Checking Minikube addons..."
    local addons=$(minikube addons list --profile=$MINIKUBE_PROFILE 2>/dev/null || echo "Failed to list addons")
    info "Available addons: $addons"
    echo "Addons: $addons" >> "$LOG_FILE"
    
    # Check if essential addons are enabled
    run_test "Ingress addon is enabled" "minikube addons list --profile=$MINIKUBE_PROFILE | grep -q 'ingress.*enabled'"
    run_test "Metrics server is enabled" "minikube addons list --profile=$MINIKUBE_PROFILE | grep -q 'metrics-server.*enabled'"
    run_test "Registry addon is enabled" "minikube addons list --profile=$MINIKUBE_PROFILE | grep -q 'registry.*enabled'"
}

# Enhanced Docker container checks
check_docker_containers_comprehensive() {
    log "=== Comprehensive Docker Container Verification ==="
    
    # Check if Docker is running
    run_test "Docker daemon is running" "docker info >/dev/null 2>&1"
    
    # Get Docker version and info
    local docker_version=$(docker --version 2>/dev/null || echo "unknown")
    info "Docker version: $docker_version"
    
    # Check if docker-compose is available
    if command_exists docker-compose; then
        local compose_version=$(docker-compose --version 2>/dev/null || echo "unknown")
        info "Docker Compose version: $compose_version"
    else
        warn "Docker Compose not found"
    fi
    
    # Check if local registry is running
    run_test "Local Docker registry is running" "docker ps | grep -q registry"
    
    # Check all containers from docker-compose.yml
    log "Checking containers from docker-compose.yml..."
    
    # Check if docker-compose file exists
    if [ -f "docker-compose.yml" ]; then
        # Get list of services from docker-compose
        local services=$(docker-compose config --services 2>/dev/null || echo "")
        info "Services defined in docker-compose.yml: $services"
        
        # Check each service
        for service in $services; do
            run_test "Container $service is running" "docker ps | grep -q $service"
        done
        
        # Check container health
        log "Checking container health..."
        local unhealthy_containers=$(docker ps --filter "health=unhealthy" --format "table {{.Names}}\t{{.Status}}" 2>/dev/null || echo "")
        if [ -n "$unhealthy_containers" ]; then
            warn "Unhealthy containers found:"
            echo "$unhealthy_containers"
            echo "Unhealthy containers: $unhealthy_containers" >> "$LOG_FILE"
        else
            info "All containers are healthy"
        fi
        
        # Check container resource usage
        log "Container resource usage:"
        docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}" >> "$LOG_FILE" 2>&1 || true
        
    else
        warn "docker-compose.yml not found in current directory"
    fi
    
    # Check for specific containers (Prometheus, Grafana, etc.)
    run_test "Prometheus container is running" "docker ps | grep -q prometheus"
    run_test "Grafana container is running" "docker ps | grep -q grafana"
    run_test "Mock API container is running" "docker ps | grep -q mock-api"
    run_test "Redis container is running" "docker ps | grep -q redis"
    run_test "PostgreSQL container is running" "docker ps | grep -q postgres"
    
    # Check container logs for errors
    log "Checking container logs for errors..."
    local containers_with_errors=$(docker ps --format "{{.Names}}" | while read container; do
        if docker logs "$container" 2>&1 | grep -i "error\|fatal\|panic" >/dev/null 2>&1; then
            echo "$container"
        fi
    done)
    
    if [ -n "$containers_with_errors" ]; then
        warn "Containers with errors in logs: $containers_with_errors"
        echo "Containers with errors: $containers_with_errors" >> "$LOG_FILE"
    else
        info "No containers with errors in logs"
    fi
}

# Enhanced sample deployment testing
check_sample_deployment_comprehensive() {
    log "=== Comprehensive Sample Deployment Testing ==="
    
    # Check if nginx-pod.yaml exists
    if [ ! -f "nginx-pod.yaml" ]; then
        error "nginx-pod.yaml not found"
        return 1
    fi
    
    # Deploy the sample nginx pod
    log "Deploying sample nginx pod..."
    run_test "Deploy nginx pod successfully" "minikube kubectl --profile=$MINIKUBE_PROFILE apply -f nginx-pod.yaml >/dev/null 2>&1"
    
    # Wait for pod to be ready
    log "Waiting for nginx pod to be ready..."
    run_test "Nginx pod becomes ready" "minikube kubectl --profile=$MINIKUBE_PROFILE wait --for=condition=ready pod/nginx-test-pod -n multi-cloud-infra --timeout=60s >/dev/null 2>&1"
    
    # Check pod status
    log "Checking nginx pod status..."
    local pod_status=$(minikube kubectl --profile=$MINIKUBE_PROFILE get pod nginx-test-pod -n multi-cloud-infra --no-headers 2>/dev/null || echo "Pod not found")
    info "Nginx pod status: $pod_status"
    echo "Nginx pod status: $pod_status" >> "$LOG_FILE"
    
    # Verify pod is running
    run_test "Nginx pod is in Running state" "minikube kubectl --profile=$MINIKUBE_PROFILE get pod nginx-test-pod -n multi-cloud-infra --no-headers | grep -q 'Running'"
    
    # Check pod readiness
    run_test "Nginx pod is ready (1/1)" "minikube kubectl --profile=$MINIKUBE_PROFILE get pod nginx-test-pod -n multi-cloud-infra --no-headers | awk '{print \$2}' | grep -q '1/1'"
    
    # Check pod logs
    log "Checking nginx pod logs..."
    local pod_logs=$(minikube kubectl --profile=$MINIKUBE_PROFILE logs nginx-test-pod -n multi-cloud-infra 2>/dev/null || echo "Failed to get logs")
    info "Nginx pod logs: $pod_logs"
    echo "Nginx pod logs: $pod_logs" >> "$LOG_FILE"
    
    # Check if service exists
    run_test "Nginx service exists" "minikube kubectl --profile=$MINIKUBE_PROFILE get service nginx-test-service -n multi-cloud-infra >/dev/null 2>&1"
    
    # Test service accessibility
    log "Testing nginx service accessibility..."
    
    # Start port forwarding for nginx service
    minikube kubectl --profile=$MINIKUBE_PROFILE port-forward -n multi-cloud-infra service/nginx-test-service 8080:80 >/dev/null 2>&1 &
    local nginx_pid=$!
    
    # Wait for port forwarding
    sleep 5
    
    # Test HTTP connectivity
    run_test "Nginx service is accessible via HTTP" "curl -s -o /dev/null -w '%{http_code}' http://localhost:8080 | grep -q '200'"
    
    # Test health endpoint
    run_test "Nginx health endpoint is accessible" "curl -s http://localhost:8080/health | grep -q 'healthy'"
    
    # Test metrics endpoint
    run_test "Nginx metrics endpoint is accessible" "curl -s http://localhost:8080/metrics | grep -q 'nginx_http_requests_total'"
    
    # Clean up port forwarding
    kill $nginx_pid 2>/dev/null || true
    
    # Test using minikube service command
    log "Testing with minikube service command..."
    local service_url=$(minikube service nginx-test-service -n multi-cloud-infra --url --profile=$MINIKUBE_PROFILE 2>/dev/null || echo "")
    if [ -n "$service_url" ]; then
        info "Service URL: $service_url"
        run_test "Nginx service accessible via minikube service" "curl -s -o /dev/null -w '%{http_code}' $service_url | grep -q '200'"
    else
        warn "Could not get service URL via minikube service"
    fi
}

# Enhanced service accessibility testing
check_service_accessibility_comprehensive() {
    log "=== Comprehensive Service Accessibility Testing ==="
    
    # Test Prometheus accessibility
    log "Testing Prometheus accessibility..."
    run_test "Prometheus is accessible via HTTP" "curl -s -o /dev/null -w '%{http_code}' http://localhost:9090 | grep -q '200'"
    
    # Test Prometheus API
    run_test "Prometheus API is accessible" "curl -s http://localhost:9090/api/v1/status/config | grep -q 'yaml'"
    
    # Test Prometheus targets
    run_test "Prometheus targets endpoint is accessible" "curl -s http://localhost:9090/api/v1/targets | grep -q 'activeTargets'"
    
    # Test Grafana accessibility
    log "Testing Grafana accessibility..."
    run_test "Grafana is accessible via HTTP" "curl -s -o /dev/null -w '%{http_code}' http://localhost:3001 | grep -q '200'"
    
    # Test Grafana API
    run_test "Grafana API is accessible" "curl -s http://localhost:3001/api/health | grep -q 'ok'"
    
    # Test Dashboard accessibility (if available)
    log "Testing Dashboard accessibility..."
    run_test_warning "Dashboard is accessible via HTTP" "curl -s -o /dev/null -w '%{http_code}' http://localhost:3000 | grep -q '200'"
    
    # Test Mock API accessibility
    log "Testing Mock API accessibility..."
    run_test "Mock API health endpoint is accessible" "curl -s http://localhost:1080/health | grep -q 'healthy'"
    run_test "Mock API AWS EC2 endpoint is accessible" "curl -s http://localhost:1080/aws/ec2/instances | grep -q 'instances'"
    run_test "Mock API Azure VM endpoint is accessible" "curl -s http://localhost:1080/azure/vm/instances | grep -q 'instances'"
    run_test "Mock API GCP Compute endpoint is accessible" "curl -s http://localhost:1080/gcp/compute/instances | grep -q 'instances'"
    
    # Test Redis connectivity
    log "Testing Redis connectivity..."
    run_test "Redis is accessible" "docker exec multi-cloud-redis redis-cli ping | grep -q 'PONG'"
    
    # Test PostgreSQL connectivity
    log "Testing PostgreSQL connectivity..."
    run_test "PostgreSQL is accessible" "docker exec multi-cloud-postgres pg_isready -U admin -d multi_cloud_infra"
    
    # Test database queries
    run_test "PostgreSQL can execute queries" "docker exec -i multi-cloud-postgres psql -U admin -d multi_cloud_infra -c 'SELECT version();' >/dev/null 2>&1"
}

# Enhanced resource usage monitoring
check_resource_usage_comprehensive() {
    log "=== Comprehensive Resource Usage Monitoring ==="
    
    # Check Minikube resource usage
    log "Checking Minikube resource usage..."
    
    # Get node resource usage
    local node_usage=$(minikube kubectl --profile=$MINIKUBE_PROFILE top nodes --no-headers 2>/dev/null || echo "Failed to get node usage")
    info "Node resource usage: $node_usage"
    echo "Node usage: $node_usage" >> "$LOG_FILE"
    
    # Parse CPU and memory usage
    local node_cpu=$(echo "$node_usage" | awk '{print $3}' | sed 's/m//' 2>/dev/null || echo "0")
    local node_memory=$(echo "$node_usage" | awk '{print $5}' | sed 's/Mi//' 2>/dev/null || echo "0")
    
    info "Node CPU usage: ${node_cpu}m"
    info "Node Memory usage: ${node_memory}Mi"
    
    # Check if resource usage is reasonable (less than 80% of allocated)
    if [ "$node_cpu" -lt 3200 ] 2>/dev/null; then  # 4 cores = 4000m, 80% = 3200m
        echo -e "${GREEN}✓ PASS${NC}: CPU usage is within acceptable limits"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${YELLOW}⚠ WARNING${NC}: CPU usage is high (${node_cpu}m)"
        WARNING_TESTS=$((WARNING_TESTS + 1))
    fi
    
    if [ "$node_memory" -lt 6553 ] 2>/dev/null; then  # 8GB = 8192Mi, 80% = 6553Mi
        echo -e "${GREEN}✓ PASS${NC}: Memory usage is within acceptable limits"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${YELLOW}⚠ WARNING${NC}: Memory usage is high (${node_memory}Mi)"
        WARNING_TESTS=$((WARNING_TESTS + 1))
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 2))
    
    # Check pod resource usage
    log "Checking pod resource usage..."
    local pod_usage=$(minikube kubectl --profile=$MINIKUBE_PROFILE top pods --all-namespaces --no-headers 2>/dev/null || echo "Failed to get pod usage")
    info "Pod resource usage: $pod_usage"
    echo "Pod usage: $pod_usage" >> "$LOG_FILE"
    
    # Check Docker container resource usage
    log "Checking Docker container resource usage..."
    local container_stats=$(docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}" 2>/dev/null || echo "Failed to get container stats")
    info "Container resource usage: $container_stats"
    echo "Container stats: $container_stats" >> "$LOG_FILE"
    
    # Check disk usage
    log "Checking disk usage..."
    local disk_usage=$(df -h . 2>/dev/null || echo "Failed to get disk usage")
    info "Disk usage: $disk_usage"
    echo "Disk usage: $disk_usage" >> "$LOG_FILE"
    
    # Check available memory
    log "Checking system memory..."
    local memory_info=$(free -h 2>/dev/null || echo "Failed to get memory info")
    info "System memory: $memory_info"
    echo "Memory info: $memory_info" >> "$LOG_FILE"
}

# Enhanced common issues detection
check_common_issues_comprehensive() {
    log "=== Comprehensive Common Issues Detection ==="
    
    # Check for pending pods
    local pending_pods=$(minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Pending --no-headers | wc -l)
    
    if [ "$pending_pods" -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: No pending pods"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: $pending_pods pod(s) are pending"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        warn "Pending pods:"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Pending
        echo "Pending pods details:" >> "$LOG_FILE"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Pending >> "$LOG_FILE" 2>&1 || true
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    # Check for failed pods
    local failed_pods=$(minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Failed --no-headers | wc -l)
    
    if [ "$failed_pods" -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: No failed pods"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: $failed_pods pod(s) have failed"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        warn "Failed pods:"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Failed
        echo "Failed pods details:" >> "$LOG_FILE"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --field-selector=status.phase=Failed >> "$LOG_FILE" 2>&1 || true
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    # Check for image pull errors
    local image_pull_errors=$(minikube kubectl --profile=$MINIKUBE_PROFILE get events --all-namespaces --field-selector=reason=Failed 2>/dev/null | grep -i "image" | wc -l)
    
    if [ "$image_pull_errors" -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: No image pull errors"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: $image_pull_errors image pull error(s) detected"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        warn "Image pull errors:"
        minikube kubectl --profile=$MINIKUBE_PROFILE get events --all-namespaces --field-selector=reason=Failed 2>/dev/null | grep -i "image"
        echo "Image pull errors:" >> "$LOG_FILE"
        minikube kubectl --profile=$MINIKUBE_PROFILE get events --all-namespaces --field-selector=reason=Failed 2>/dev/null | grep -i "image" >> "$LOG_FILE" || true
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    # Check for CrashLoopBackOff pods
    local crashloop_pods=$(minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep -c "CrashLoopBackOff" || echo "0")
    
    if [ "$crashloop_pods" -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: No CrashLoopBackOff pods"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: $crashloop_pods pod(s) in CrashLoopBackOff"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        warn "CrashLoopBackOff pods:"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep "CrashLoopBackOff"
        echo "CrashLoopBackOff pods:" >> "$LOG_FILE"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep "CrashLoopBackOff" >> "$LOG_FILE" || true
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    # Check for OOMKilled pods
    local oomkilled_pods=$(minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep -c "OOMKilled" || echo "0")
    
    if [ "$oomkilled_pods" -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: No OOMKilled pods"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: $oomkilled_pods pod(s) were OOMKilled"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        warn "OOMKilled pods:"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep "OOMKilled"
        echo "OOMKilled pods:" >> "$LOG_FILE"
        minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces --no-headers 2>/dev/null | grep "OOMKilled" >> "$LOG_FILE" || true
    fi
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
}

# Enhanced summary with detailed logging
show_enhanced_summary() {
    log "=== Enhanced Test Summary ==="
    echo ""
    echo "Total tests run: $TOTAL_TESTS"
    echo -e "Passed: ${GREEN}$PASSED_TESTS${NC}"
    echo -e "Failed: ${RED}$FAILED_TESTS${NC}"
    echo -e "Warnings: ${YELLOW}$WARNING_TESTS${NC}"
    
    # Calculate success rate
    if [ "$TOTAL_TESTS" -gt 0 ]; then
        local success_rate=$((PASSED_TESTS * 100 / TOTAL_TESTS))
        echo "Success rate: $success_rate%"
    fi
    
    # Log summary to file
    echo "" >> "$LOG_FILE"
    echo "=== TEST SUMMARY ===" >> "$LOG_FILE"
    echo "Total tests run: $TOTAL_TESTS" >> "$LOG_FILE"
    echo "Passed: $PASSED_TESTS" >> "$LOG_FILE"
    echo "Failed: $FAILED_TESTS" >> "$LOG_FILE"
    echo "Warnings: $WARNING_TESTS" >> "$LOG_FILE"
    if [ "$TOTAL_TESTS" -gt 0 ]; then
        echo "Success rate: $success_rate%" >> "$LOG_FILE"
    fi
    
    echo ""
    if [ "$FAILED_TESTS" -eq 0 ] && [ "$WARNING_TESTS" -eq 0 ]; then
        echo -e "${GREEN}🎉 All tests passed! Your local environment is ready for development.${NC}"
        echo "🎉 All tests passed! Your local environment is ready for development." >> "$LOG_FILE"
    elif [ "$FAILED_TESTS" -eq 0 ]; then
        echo -e "${YELLOW}⚠ Tests completed with warnings. Your environment is mostly ready.${NC}"
        echo "⚠ Tests completed with warnings. Your environment is mostly ready." >> "$LOG_FILE"
    else
        echo -e "${RED}❌ Some tests failed. Please check the issues above and fix them.${NC}"
        echo "❌ Some tests failed. Please check the issues above and fix them." >> "$LOG_FILE"
    fi
    
    echo ""
    echo "Access your services:"
    echo "- Dashboard: http://localhost:3000"
    echo "- Grafana: http://localhost:3001 (admin/admin123)"
    echo "- Prometheus: http://localhost:9090"
    echo "- Mock API: http://localhost:1080"
    echo "- Nginx Test: http://localhost:8080"
    echo ""
    echo "To start port forwarding:"
    echo "minikube kubectl --profile=$MINIKUBE_PROFILE port-forward -n multi-cloud-infra service/dashboard 3000:3000 &"
    echo "minikube kubectl --profile=$MINIKUBE_PROFILE port-forward -n monitoring service/grafana 3001:3000 &"
    echo "minikube kubectl --profile=$MINIKUBE_PROFILE port-forward -n monitoring service/prometheus 9090:9090 &"
    echo ""
    echo "Test results saved to: $LOG_FILE"
    
    # Log service URLs to file
    echo "" >> "$LOG_FILE"
    echo "=== SERVICE URLs ===" >> "$LOG_FILE"
    echo "Dashboard: http://localhost:3000" >> "$LOG_FILE"
    echo "Grafana: http://localhost:3001 (admin/admin123)" >> "$LOG_FILE"
    echo "Prometheus: http://localhost:9090" >> "$LOG_FILE"
    echo "Mock API: http://localhost:1080" >> "$LOG_FILE"
    echo "Nginx Test: http://localhost:8080" >> "$LOG_FILE"
    
    if [ "$FAILED_TESTS" -gt 0 ]; then
        echo ""
        echo "Common troubleshooting steps:"
        echo "1. Ensure Minikube is running: minikube status --profile=$MINIKUBE_PROFILE"
        echo "2. Check pod status: minikube kubectl --profile=$MINIKUBE_PROFILE get pods --all-namespaces"
        echo "3. Check pod logs: minikube kubectl --profile=$MINIKUBE_PROFILE logs <pod-name> -n <namespace>"
        echo "4. Check container status: docker ps"
        echo "5. Restart the environment: ./scripts/local-setup.sh"
        echo "6. View detailed logs: cat $LOG_FILE"
    fi
}

# Main function with enhanced checks
main() {
    log "Starting Enhanced Multi-Cloud Infrastructure Local Environment Validation"
    log "Project: $PROJECT_NAME"
    log "Minikube Profile: $MINIKUBE_PROFILE"
    log "Log file: $LOG_FILE"
    echo ""
    
    # Initialize logging
    init_logging
    
    # Run enhanced checks
    check_minikube_comprehensive
    echo ""
    
    check_docker_containers_comprehensive
    echo ""
    
    check_sample_deployment_comprehensive
    echo ""
    
    check_service_accessibility_comprehensive
    echo ""
    
    check_resource_usage_comprehensive
    echo ""
    
    check_common_issues_comprehensive
    echo ""
    
    show_enhanced_summary
}

# Handle script arguments
case "${1:-}" in
    "help"|"-h"|"--help")
        echo "Usage: $0 [command]"
        echo ""
        echo "Commands:"
        echo "  help     - Show this help message"
        echo "  summary  - Show test summary only"
        echo "  logs     - Show test log file"
        echo "  clean    - Clean up test resources"
        echo ""
        echo "If no command is provided, runs all enhanced validation tests"
        echo "Test results are saved to: $LOG_FILE"
        ;;
    "summary")
        show_enhanced_summary
        ;;
    "logs")
        if [ -f "$LOG_FILE" ]; then
            cat "$LOG_FILE"
        else
            echo "Log file not found: $LOG_FILE"
        fi
        ;;
    "clean")
        log "Cleaning up test resources..."
        minikube kubectl --profile=$MINIKUBE_PROFILE delete -f nginx-pod.yaml 2>/dev/null || true
        docker-compose down 2>/dev/null || true
        log "Cleanup completed"
        ;;
    "")
        main
        ;;
    *)
        error "Unknown command: $1. Use 'help' for usage information."
        ;;
esac
