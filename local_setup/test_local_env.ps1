# PowerShell Local Environment Validation Test Script
# Multi-Cloud Infrastructure PFE Project

param(
    [switch]$SkipDocker,
    [switch]$SkipMinikube,
    [switch]$Verbose
)

# Configuration
$PROJECT_NAME = "multi-cloud-infra"
$MINIKUBE_PROFILE = "pfe-project"
$DOCKER_REGISTRY = "localhost:5000"
$LOG_FILE = "test_output\test_results.log"
$TIMEOUT_SECONDS = 30

# Test counters
$script:TOTAL_TESTS = 0
$script:PASSED_TESTS = 0
$script:FAILED_TESTS = 0
$script:WARNING_TESTS = 0

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"
$White = "White"

function Write-ColorOutput {
    param([string]$Message, [string]$Color = $White)
    Write-Host $Message -ForegroundColor $Color
}

function Test-Command {
    param([string]$Command)
    try {
        $null = Get-Command $Command -ErrorAction Stop
        return $true
    }
    catch {
        return $false
    }
}

function Test-WebRequest {
    param([string]$Uri, [int]$TimeoutSeconds = 10)
    try {
        $response = Invoke-WebRequest -Uri $Uri -UseBasicParsing -TimeoutSec $TimeoutSeconds -ErrorAction Stop
        return $response.StatusCode -eq 200
    }
    catch {
        return $false
    }
}

function Test-Port {
    param([string]$HostName, [int]$Port, [int]$TimeoutSeconds = 5)
    try {
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $connect = $tcpClient.BeginConnect($HostName, $Port, $null, $null)
        $wait = $connect.AsyncWaitHandle.WaitOne($TimeoutSeconds * 1000, $false)
        if ($wait) {
            $tcpClient.EndConnect($connect)
            $tcpClient.Close()
            return $true
        }
        else {
            $tcpClient.Close()
            return $false
        }
    }
    catch {
        return $false
    }
}

function Initialize-Logging {
    $logDir = Split-Path $LOG_FILE -Parent
    if (!(Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $envInfo = "$($env:OS) $($env:PROCESSOR_ARCHITECTURE)"
    $userInfo = $env:USERNAME
    
    @"
=== Multi-Cloud Infrastructure Test Results ===
Date: $timestamp
Environment: $envInfo
User: $userInfo

"@ | Out-File -FilePath $LOG_FILE -Encoding UTF8
}

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] $Level`: $Message"
    Write-ColorOutput $logMessage $Green
    Add-Content -Path $LOG_FILE -Value $logMessage
}

function Write-Warning {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] WARNING: $Message"
    Write-ColorOutput $logMessage $Yellow
    Add-Content -Path $LOG_FILE -Value $logMessage
}

function Write-Error {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] ERROR: $Message"
    Write-ColorOutput $logMessage $Red
    Add-Content -Path $LOG_FILE -Value $logMessage
}

function Run-Test {
    param([string]$TestName, [scriptblock]$TestCommand, [int]$Timeout = $TIMEOUT_SECONDS)
    $script:TOTAL_TESTS++
    Write-Log "Running test: $TestName"
    try {
        $result = & $TestCommand
        if ($result) {
            Write-ColorOutput "PASS: $TestName" $Green
            $script:PASSED_TESTS++
            return $true
        }
        else {
            Write-ColorOutput "FAIL: $TestName" $Red
            $script:FAILED_TESTS++
            return $false
        }
    }
    catch {
        Write-ColorOutput "FAIL: $TestName" $Red
        Write-ColorOutput "  Error: $($_.Exception.Message)" $Red
        $script:FAILED_TESTS++
        return $false
    }
}

function Run-TestWarning {
    param([string]$TestName, [scriptblock]$TestCommand, [int]$Timeout = $TIMEOUT_SECONDS)
    $script:TOTAL_TESTS++
    Write-Log "Running test: $TestName"
    try {
        $result = & $TestCommand
        if ($result) {
            Write-ColorOutput "PASS: $TestName" $Green
            $script:PASSED_TESTS++
            return $true
        }
        else {
            Write-ColorOutput "WARNING: $TestName" $Yellow
            $script:WARNING_TESTS++
            return $false
        }
    }
    catch {
        Write-ColorOutput "WARNING: $TestName" $Yellow
        Write-ColorOutput "  Error: $($_.Exception.Message)" $Yellow
        $script:WARNING_TESTS++
        return $false
    }
}

function Test-Docker {
    Write-Log "Testing Docker availability..."
    return Test-Command "docker"
}

function Test-DockerContainers {
    Write-Log "Testing Docker containers from docker-compose.yml..."
    try {
        $containers = docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>$null
        if ($containers -and $containers.Count -gt 1) {
            Write-Log "Found running containers:"
            $containers | ForEach-Object { Write-Log "  $_" }
            return $true
        }
        return $false
    }
    catch {
        return $false
    }
}

function Test-Minikube {
    Write-Log "Testing Minikube status..."
    try {
        $clusterInfo = kubectl cluster-info 2>$null
        if ($clusterInfo -and $clusterInfo -match "Kubernetes control plane") {
            Write-Log "Minikube cluster is running"
            return $true
        }
        return $false
    }
    catch {
        return $false
    }
}

function Test-NginxPod {
    Write-Log "Testing Nginx pod deployment..."
    try {
        # Deploy nginx pod if not exists
        $existingPod = kubectl get pod nginx-test 2>$null
        if (-not $existingPod -or $existingPod -match "NotFound") {
            Write-Log "Deploying nginx test pod..."
            kubectl apply -f nginx-pod.yaml 2>$null | Out-Null
            Start-Sleep -Seconds 10
        }
        
        # Check pod status
        $podStatus = kubectl get pod nginx-test --no-headers 2>$null
        if ($podStatus -and $podStatus -match "1/1\s+Running") {
            Write-Log "Nginx pod is running (1/1 READY)"
            return $true
        }
        return $false
    }
    catch {
        return $false
    }
}

function Test-ServiceAccessibility {
    Write-Log "Testing service accessibility..."
    
    # Test localhost:1080 health endpoint
    $localhost1080 = Test-WebRequest -Uri "http://localhost:1080/health" -TimeoutSeconds 5
    if ($localhost1080) {
        Write-Log "localhost:1080/health is accessible"
        return $true
    }
    
    # Try Minikube service URL if localhost fails
    Write-Log "localhost:1080 failed, trying Minikube service URL..."
    try {
        $serviceUrl = minikube service nginx --url 2>$null
        if ($serviceUrl) {
            $minikubeService = Test-WebRequest -Uri $serviceUrl -TimeoutSeconds 5
            if ($minikubeService) {
                Write-Log "Minikube service URL is accessible: $serviceUrl"
                return $true
            }
        }
        
        # Check if minikube tunnel is needed
        Write-Log "Checking if minikube tunnel is needed..."
        $tunnelStatus = minikube tunnel --dry-run 2>$null
        if ($tunnelStatus -match "tunnel is not running") {
            Write-Warning "Minikube tunnel is not running. Consider running: minikube tunnel"
        }
    }
    catch {
        Write-Warning "Could not determine Minikube service URL"
    }
    
    return $false
}

function Test-PrometheusGrafana {
    Write-Log "Testing Prometheus and Grafana accessibility..."
    
    # Test Prometheus
    $prometheusAccessible = Test-WebRequest -Uri "http://localhost:9090/api/v1/status/config" -TimeoutSeconds 5
    if ($prometheusAccessible) {
        Write-Log "Prometheus is accessible at http://localhost:9090"
    }
    else {
        Write-Warning "Prometheus not accessible at localhost:9090"
    }
    
    # Test Grafana
    $grafanaAccessible = Test-WebRequest -Uri "http://localhost:3001/api/health" -TimeoutSeconds 5
    if ($grafanaAccessible) {
        Write-Log "Grafana is accessible at http://localhost:3001"
    }
    else {
        Write-Warning "Grafana not accessible at localhost:3001"
    }
    
    return $prometheusAccessible -or $grafanaAccessible
}

function Test-Port1080Binding {
    Write-Log "Testing port 1080 binding..."
    
    # Check if port 1080 is open
    $portOpen = Test-Port -HostName "localhost" -Port 1080
    if (-not $portOpen) {
        Write-Warning "Port 1080 is not open"
        return $false
    }
    
    # Check which service is bound to port 1080
    try {
        $netstat = netstat -ano | Select-String ":1080"
        if ($netstat) {
            Write-Log "Port 1080 is bound by: $($netstat.Line)"
            
            # Check if it's a Docker container
            $dockerContainers = docker ps --format "{{.Names}}\t{{.Ports}}" | Select-String "1080"
            if ($dockerContainers) {
                Write-Log "Port 1080 is bound by Docker container: $($dockerContainers.Line)"
                return $true
            }
        }
    }
    catch {
        Write-Warning "Could not determine what's bound to port 1080"
    }
    
    return $portOpen
}

function Test-ResourceUsage {
    Write-Log "Testing resource usage..."
    
    try {
        # Check Docker resource usage
        $dockerStats = docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}" 2>$null
        if ($dockerStats) {
            Write-Log "Docker resource usage:"
            $dockerStats | ForEach-Object { Write-Log "  $_" }
        }
        
        # Check Minikube resource usage
        $minikubeStatus = minikube status --profile=$MINIKUBE_PROFILE 2>$null
        if ($minikubeStatus) {
            Write-Log "Minikube status:"
            $minikubeStatus | ForEach-Object { Write-Log "  $_" }
        }
        
        return $true
    }
    catch {
        Write-Warning "Could not check resource usage"
        return $false
    }
}

function Show-TestSummary {
    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Test Summary" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Total Tests: $($script:TOTAL_TESTS)" $White
    Write-ColorOutput "Passed: $($script:PASSED_TESTS)" $Green
    Write-ColorOutput "Failed: $($script:FAILED_TESTS)" $Red
    Write-ColorOutput "Warnings: $($script:WARNING_TESTS)" $Yellow
    
    $successRate = if ($script:TOTAL_TESTS -gt 0) { [math]::Round(($script:PASSED_TESTS / $script:TOTAL_TESTS) * 100, 1) } else { 0 }
    Write-ColorOutput "Success Rate: $successRate%" $White
    
    Write-Host ""
    if ($script:FAILED_TESTS -eq 0) {
        Write-ColorOutput "All critical tests passed! Environment is ready." $Green
    }
    else {
        Write-ColorOutput "Some tests failed. Check troubleshoot.md for solutions." $Red
    }
    
    # Log summary
    Add-Content -Path $LOG_FILE -Value ""
    Add-Content -Path $LOG_FILE -Value "=== Test Summary ==="
    Add-Content -Path $LOG_FILE -Value "Total Tests: $($script:TOTAL_TESTS)"
    Add-Content -Path $LOG_FILE -Value "Passed: $($script:PASSED_TESTS)"
    Add-Content -Path $LOG_FILE -Value "Failed: $($script:FAILED_TESTS)"
    Add-Content -Path $LOG_FILE -Value "Warnings: $($script:WARNING_TESTS)"
    Add-Content -Path $LOG_FILE -Value "Success Rate: $successRate%"
}

function Show-ServiceUrls {
    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Service URLs" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Mock API Health: http://localhost:1080/health" $White
    Write-ColorOutput "Prometheus: http://localhost:9090" $White
    Write-ColorOutput "Grafana: http://localhost:3001 (admin/admin123)" $White
    Write-ColorOutput "Redis: localhost:6379" $White
    Write-ColorOutput "PostgreSQL: localhost:5432" $White
    Write-ColorOutput "MinIO: http://localhost:9000 (minioadmin/minioadmin)" $White
    Write-ColorOutput "Elasticsearch: http://localhost:9200" $White
    Write-ColorOutput "Kibana: http://localhost:5601" $White
    Write-ColorOutput "Jaeger: http://localhost:16686" $White
    Write-ColorOutput "Vault: http://localhost:8200" $White
    Write-Host ""
    Write-ColorOutput "For Minikube services, use: minikube service <service-name>" $Yellow
    Write-ColorOutput "For tunnel access: minikube tunnel" $Yellow
}

function Show-Troubleshooting {
    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Troubleshooting" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "If tests fail, check:" $White
    Write-ColorOutput "1. Docker Desktop is running" $White
    Write-ColorOutput "2. Minikube is started: minikube start --profile=$MINIKUBE_PROFILE" $White
    Write-ColorOutput "3. Docker containers are running: docker-compose up -d" $White
    Write-ColorOutput "4. Port 1080 is not blocked by firewall" $White
    Write-ColorOutput "5. See troubleshoot.md for detailed solutions" $White
    Write-Host ""
    Write-ColorOutput "Run diagnosis: .\diagnose_port.ps1 1080" $Yellow
}

function Main {
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Multi-Cloud Infrastructure Environment Test" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-Host ""
    
    # Initialize logging
    Initialize-Logging
    Write-Log "Starting comprehensive environment validation"
    
    # Check prerequisites
    if (-not $SkipDocker) {
        Run-Test "Docker availability" { Test-Docker }
        Run-Test "Docker containers running" { Test-DockerContainers }
    }
    
    if (-not $SkipMinikube) {
        Run-Test "Minikube running" { Test-Minikube }
        Run-Test "Nginx pod deployment" { Test-NginxPod }
    }
    
    # Service accessibility tests
    Run-Test "Service accessibility (localhost:1080)" { Test-ServiceAccessibility }
    Run-TestWarning "Prometheus/Grafana accessibility" { Test-PrometheusGrafana }
    Run-Test "Port 1080 binding check" { Test-Port1080Binding }
    
    # Resource usage
    Run-TestWarning "Resource usage monitoring" { Test-ResourceUsage }
    
    # Show results
    Show-TestSummary
    Show-ServiceUrls
    Show-Troubleshooting
    
    Write-Log "Test completed. Results saved to $LOG_FILE"
    Write-Host ""
    Write-ColorOutput "View detailed results: Get-Content $LOG_FILE" $Yellow
}

# Handle command line arguments
if ($args -contains "help" -or $args -contains "--help" -or $args -contains "-h") {
    Write-ColorOutput "Usage: .\test_local_env.ps1 [options]" $White
    Write-ColorOutput "Options:" $White
    Write-ColorOutput "  -SkipDocker     Skip Docker-related tests" $White
    Write-ColorOutput "  -SkipMinikube   Skip Minikube-related tests" $White
    Write-ColorOutput "  -Verbose        Enable verbose output" $White
    Write-ColorOutput "  help            Show this help message" $White
    exit 0
}

if ($args -contains "summary" -or $args -contains "--summary") {
    if (Test-Path $LOG_FILE) {
        Write-ColorOutput "Last test results:" $White
        Get-Content $LOG_FILE | Select-Object -Last 20
    }
    else {
        Write-ColorOutput "No test results found. Run the test first." $Yellow
    }
    exit 0
}

if ($args -contains "logs" -or $args -contains "--logs") {
    if (Test-Path $LOG_FILE) {
        Write-ColorOutput "Full test log:" $White
        Get-Content $LOG_FILE
    }
    else {
        Write-ColorOutput "No test log found. Run the test first." $Yellow
    }
    exit 0
}

if ($args -contains "clean" -or $args -contains "--clean") {
    Write-ColorOutput "Cleaning up test artifacts..." $Yellow
    if (Test-Path $LOG_FILE) {
        Remove-Item $LOG_FILE -Force
        Write-ColorOutput "Removed $LOG_FILE" $Green
    }
    try {
        kubectl delete pod nginx-test 2>$null | Out-Null
        Write-ColorOutput "Removed nginx test pod" $Green
    }
    catch {
        Write-ColorOutput "No nginx test pod to remove" $Yellow
    }
    Write-ColorOutput "Cleanup complete!" $Green
    exit 0
}

# Run main test
Main
