# Windows Environment Test Script
# Multi-Cloud Infrastructure PFE Project

param(
    [switch]$SkipDocker,
    [switch]$SkipMinikube,
    [switch]$Verbose
)

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

function Test-Command {
    param([string]$Command)
    try {
        Get-Command $Command -ErrorAction Stop | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

function Test-Docker {
    Write-ColorOutput "Testing Docker..." $Blue
    
    if (-not (Test-Command "docker")) {
        Write-ColorOutput "✗ FAIL: Docker is not installed or not in PATH" $Red
        return $false
    }
    
    try {
        $dockerVersion = docker --version 2>&1
        Write-ColorOutput "✓ PASS: Docker version: $dockerVersion" $Green
        
        # Test if Docker daemon is running
        $dockerInfo = docker info 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-ColorOutput "✓ PASS: Docker daemon is running" $Green
            return $true
        } else {
            Write-ColorOutput "✗ FAIL: Docker daemon is not running" $Red
            Write-ColorOutput "   Please start Docker Desktop and try again" $Yellow
            return $false
        }
    }
    catch {
        Write-ColorOutput "✗ FAIL: Docker test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-DockerCompose {
    Write-ColorOutput "Testing Docker Compose..." $Blue
    
    if (-not (Test-Command "docker-compose")) {
        Write-ColorOutput "✗ FAIL: Docker Compose is not installed or not in PATH" $Red
        return $false
    }
    
    try {
        $composeVersion = docker-compose --version 2>&1
        Write-ColorOutput "✓ PASS: Docker Compose version: $composeVersion" $Green
        return $true
    }
    catch {
        Write-ColorOutput "✗ FAIL: Docker Compose test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-Kubectl {
    Write-ColorOutput "Testing kubectl..." $Blue
    
    if (-not (Test-Command "kubectl")) {
        Write-ColorOutput "✗ FAIL: kubectl is not installed or not in PATH" $Red
        return $false
    }
    
    try {
        $kubectlVersion = kubectl version --client 2>&1
        Write-ColorOutput "✓ PASS: kubectl version: $kubectlVersion" $Green
        return $true
    }
    catch {
        Write-ColorOutput "✗ FAIL: kubectl test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-Minikube {
    Write-ColorOutput "Testing Minikube..." $Blue
    
    if (-not (Test-Command "minikube")) {
        Write-ColorOutput "⚠ WARNING: Minikube is not installed" $Yellow
        Write-ColorOutput "   You can install it from: https://minikube.sigs.k8s.io/docs/start/" $Yellow
        return $false
    }
    
    try {
        $minikubeVersion = minikube version 2>&1
        Write-ColorOutput "✓ PASS: Minikube version: $minikubeVersion" $Green
        return $true
    }
    catch {
        Write-ColorOutput "✗ FAIL: Minikube test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-InfrastructureServices {
    Write-ColorOutput "Testing Infrastructure Services..." $Blue
    
    if (-not (Test-Docker)) {
        Write-ColorOutput "✗ FAIL: Cannot test infrastructure services - Docker not available" $Red
        return $false
    }
    
    try {
        Write-ColorOutput "Starting infrastructure services..." $Yellow
        docker-compose up -d --quiet-pull
        
        if ($LASTEXITCODE -eq 0) {
            Write-ColorOutput "✓ PASS: Infrastructure services started successfully" $Green
            
            # Wait a moment for services to be ready
            Start-Sleep -Seconds 5
            
            # Check if services are running
            $runningServices = docker-compose ps --services --filter "status=running"
            Write-ColorOutput "Running services: $runningServices" $Green
            
            return $true
        } else {
            Write-ColorOutput "✗ FAIL: Failed to start infrastructure services" $Red
            return $false
        }
    }
    catch {
        Write-ColorOutput "✗ FAIL: Infrastructure services test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-SampleDeployment {
    Write-ColorOutput "Testing Sample Deployment..." $Blue
    
    if (-not (Test-Kubectl)) {
        Write-ColorOutput "✗ FAIL: Cannot test deployment - kubectl not available" $Red
        return $false
    }
    
    try {
        # Check if we have a Kubernetes cluster
        $clusterInfo = kubectl cluster-info 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-ColorOutput "⚠ WARNING: No Kubernetes cluster available" $Yellow
            Write-ColorOutput "   You can start Minikube with: minikube start" $Yellow
            return $false
        }
        
        Write-ColorOutput "✓ PASS: Kubernetes cluster is available" $Green
        
        # Try to deploy the sample nginx pod
        Write-ColorOutput "Deploying sample nginx pod..." $Yellow
        kubectl apply -f nginx-pod.yaml 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            Write-ColorOutput "✓ PASS: Sample nginx pod deployed successfully" $Green
            
            # Wait for pod to be ready
            Start-Sleep -Seconds 10
            
            # Check pod status
            $podStatus = kubectl get pods -n multi-cloud-infra nginx-test-pod 2>&1
            Write-ColorOutput "Pod status: $podStatus" $Green
            
            return $true
        } else {
            Write-ColorOutput "✗ FAIL: Failed to deploy sample pod" $Red
            return $false
        }
    }
    catch {
        Write-ColorOutput "✗ FAIL: Sample deployment test failed: $($_.Exception.Message)" $Red
        return $false
    }
}

function Show-ServiceUrls {
    Write-ColorOutput "`nService URLs (when running):" $Blue
    Write-ColorOutput "Dashboard: http://localhost:3000" $Yellow
    Write-ColorOutput "Grafana: http://localhost:3001 (admin/admin123)" $Yellow
    Write-ColorOutput "Prometheus: http://localhost:9090" $Yellow
    Write-ColorOutput "MinIO Console: http://localhost:9001 (minioadmin/minio123)" $Yellow
    Write-ColorOutput "Kibana: http://localhost:5601" $Yellow
    Write-ColorOutput "Jaeger: http://localhost:16686" $Yellow
    Write-ColorOutput "Vault: http://localhost:8200" $Yellow
}

function Show-Troubleshooting {
    Write-ColorOutput "`nTroubleshooting Tips:" $Blue
    Write-ColorOutput "1. If Docker Desktop is not running, start it manually" $Yellow
    Write-ColorOutput "2. If Minikube is not installed, install it from the official website" $Yellow
    Write-ColorOutput "3. Check the README.md for detailed setup instructions" $Yellow
    Write-ColorOutput "4. Ensure you have sufficient system resources (8GB+ RAM recommended)" $Yellow
}

# Main execution
Write-ColorOutput "================================================" $Blue
Write-ColorOutput "Multi-Cloud Infrastructure - Windows Test" $Blue
Write-ColorOutput "================================================" $Blue

$totalTests = 0
$passedTests = 0

# Test prerequisites
$totalTests++
if (Test-Docker) { $passedTests++ }

$totalTests++
if (Test-DockerCompose) { $passedTests++ }

$totalTests++
if (Test-Kubectl) { $passedTests++ }

$totalTests++
if (Test-Minikube) { $passedTests++ }

# Test infrastructure services if Docker is available
if (-not $SkipDocker) {
    $totalTests++
    if (Test-InfrastructureServices) { $passedTests++ }
}

# Test sample deployment if kubectl is available
if (-not $SkipMinikube) {
    $totalTests++
    if (Test-SampleDeployment) { $passedTests++ }
}

# Show results
Write-ColorOutput "`n================================================" $Blue
Write-ColorOutput "Test Results: $passedTests/$totalTests tests passed" $(if ($passedTests -eq $totalTests) { $Green } else { $Yellow })
Write-ColorOutput "================================================" $Blue

if ($passedTests -eq $totalTests) {
    Write-ColorOutput "🎉 All tests passed! Your environment is ready." $Green
} else {
    Write-ColorOutput "⚠ Some tests failed. Please check the issues above." $Yellow
}

Show-ServiceUrls
Show-Troubleshooting

# Cleanup
if (-not $SkipDocker) {
    Write-ColorOutput "`nCleaning up test resources..." $Blue
    docker-compose down 2>&1 | Out-Null
    kubectl delete -f nginx-pod.yaml 2>&1 | Out-Null
}

Write-ColorOutput "`nTest completed!" $Blue
