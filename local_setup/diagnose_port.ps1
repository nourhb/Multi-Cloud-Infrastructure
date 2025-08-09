# Port Diagnosis Script for Multi-Cloud Infrastructure
# Tests port connectivity and provides troubleshooting steps

param(
    [int]$Port = 1080,
    [string]$HostName = "localhost",
    [switch]$Verbose
)

# Configuration
$OUTPUT_DIR = "test_output"
$LOG_FILE = "$OUTPUT_DIR\diagnose.log"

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

function Initialize-Logging {
    if (!(Test-Path $OUTPUT_DIR)) {
        New-Item -ItemType Directory -Path $OUTPUT_DIR -Force | Out-Null
    }
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    @"
=== Port Diagnosis Report ===
Date: $timestamp
Port: $Port
Host: $HostName

"@ | Out-File -FilePath $LOG_FILE -Encoding UTF8
}

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] $Message"
    Write-ColorOutput $logMessage $Green
    Add-Content -Path $LOG_FILE -Value $logMessage
}

function Test-PortConnectivity {
    param([string]$HostName, [int]$Port)
    try {
        $connection = Test-NetConnection -ComputerName $HostName -Port $Port -InformationLevel Quiet -WarningAction SilentlyContinue
        return $connection.TcpTestSucceeded
    }
    catch {
        return $false
    }
}

function Get-ProcessUsingPort {
    param([int]$Port)
    try {
        $netstat = netstat -aon | Select-String ":$Port\s"
        if ($netstat) {
            $processIds = $netstat | ForEach-Object {
                $parts = $_.Line -split '\s+'
                $processId = $parts[-1]
                try {
                    $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
                    return @{
                        ProcessId = $processId
                        ProcessName = $process.ProcessName
                        ProcessPath = $process.Path
                        NetstatLine = $_.Line
                    }
                }
                catch {
                    return @{
                        ProcessId = $processId
                        ProcessName = "Unknown"
                        ProcessPath = "Unknown"
                        NetstatLine = $_.Line
                    }
                }
            }
            return $processIds
        }
        return $null
    }
    catch {
        return $null
    }
}

function Test-DockerContainer {
    param([int]$Port)
    try {
        $containers = docker ps --format "{{.Names}}\t{{.Ports}}" | Select-String ":$Port->"
        if ($containers) {
            return $containers | ForEach-Object {
                $parts = $_.Line -split '\t'
                return @{
                    ContainerName = $parts[0]
                    PortMapping = $parts[1]
                }
            }
        }
        return $null
    }
    catch {
        return $null
    }
}

function Test-ServiceHealth {
    param([string]$Url)
    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
        return @{
            Success = $true
            StatusCode = $response.StatusCode
            Content = $response.Content.Substring(0, [Math]::Min(200, $response.Content.Length))
        }
    }
    catch {
        return @{
            Success = $false
            StatusCode = $_.Exception.Response.StatusCode.value__
            Error = $_.Exception.Message
        }
    }
}

function Test-MinikubeTunnel {
    try {
        $tunnelStatus = minikube tunnel --dry-run 2>$null
        if ($tunnelStatus -match "tunnel is not running") {
            return @{ Running = $false; Status = "Not running" }
        }
        elseif ($tunnelStatus -match "tunnel is running") {
            return @{ Running = $true; Status = "Running" }
        }
        else {
            return @{ Running = $null; Status = "Unknown" }
        }
    }
    catch {
        return @{ Running = $null; Status = "Error checking tunnel" }
    }
}

function Test-KubernetesServices {
    try {
        $services = kubectl get services --all-namespaces --output=wide 2>$null
        if ($services) {
            return $services | Select-String "LoadBalancer\|NodePort" | ForEach-Object {
                $parts = $_.Line -split '\s+'
                return @{
                    Namespace = $parts[0]
                    Name = $parts[1]
                    Type = $parts[2]
                    Ports = $parts[5]
                }
            }
        }
        return $null
    }
    catch {
        return $null
    }
}

function Show-PortDiagnosis {
    param([int]$Port, [string]$HostName = "localhost")

    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Port Diagnosis for $HostName`:$Port" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-Host ""

    # Test port connectivity
    $isPortOpen = Test-PortConnectivity -HostName $HostName -Port $Port
    Write-Log "Testing port connectivity..."

    if ($isPortOpen) {
        Write-ColorOutput "✓ Port $Port is accessible" $Green
        Write-Log "Port $Port is accessible"
    }
    else {
        Write-ColorOutput "✗ Port $Port is not accessible" $Red
        Write-Log "Port $Port is not accessible"
    }

    # Check what's using the port
    Write-Log "Checking processes using port $Port..."
    $processes = Get-ProcessUsingPort -Port $Port
    if ($processes) {
        Write-ColorOutput "Processes using port ${Port}:" $Yellow
        Write-Log "Found processes using port $Port"
        foreach ($process in $processes) {
            Write-ColorOutput "  PID: $($process.ProcessId), Name: $($process.ProcessName), Path: $($process.ProcessPath)" $White
            Write-Log "  PID: $($process.ProcessId), Name: $($process.ProcessName), Path: $($process.ProcessPath)"
        }
    }
    else {
        Write-ColorOutput "No processes found using port $Port" $Yellow
        Write-Log "No processes found using port $Port"
    }

    # Check Docker containers
    Write-Log "Checking Docker containers using port $Port..."
    $containers = Test-DockerContainer -Port $Port
    if ($containers) {
        Write-ColorOutput "Docker containers using port ${Port}:" $Yellow
        Write-Log "Found Docker containers using port $Port"
        foreach ($container in $containers) {
            Write-ColorOutput "  Container: $($container.ContainerName), Ports: $($container.PortMapping)" $White
            Write-Log "  Container: $($container.ContainerName), Ports: $($container.PortMapping)"
        }
    }
    else {
        Write-ColorOutput "No Docker containers found using port $Port" $Yellow
        Write-Log "No Docker containers found using port $Port"
    }

    # Test service health if port is open
    if ($isPortOpen) {
        Write-Log "Testing service health at $HostName`:$Port..."
        $healthUrl = "http://$HostName`:$Port/health"
        $healthResult = Test-ServiceHealth -Url $healthUrl
        
        if ($healthResult.Success) {
            Write-ColorOutput "✓ Health endpoint accessible: $healthUrl" $Green
            Write-Log "Health endpoint accessible: $healthUrl (Status: $($healthResult.StatusCode))"
            Write-Log "Response preview: $($healthResult.Content)"
        }
        else {
            Write-ColorOutput "✗ Health endpoint not accessible: $healthUrl" $Red
            Write-Log "Health endpoint not accessible: $healthUrl (Error: $($healthResult.Error))"
        }
    }

    # Check Minikube tunnel status
    Write-Log "Checking Minikube tunnel status..."
    $tunnelStatus = Test-MinikubeTunnel
    if ($tunnelStatus.Running -eq $true) {
        Write-ColorOutput "✓ Minikube tunnel is running" $Green
        Write-Log "Minikube tunnel is running"
    }
    elseif ($tunnelStatus.Running -eq $false) {
        Write-ColorOutput "✗ Minikube tunnel is not running" $Red
        Write-Log "Minikube tunnel is not running"
    }
    else {
        Write-ColorOutput "? Minikube tunnel status unknown" $Yellow
        Write-Log "Minikube tunnel status unknown: $($tunnelStatus.Status)"
    }

    # Check Kubernetes services
    Write-Log "Checking Kubernetes services..."
    $k8sServices = Test-KubernetesServices
    if ($k8sServices) {
        Write-ColorOutput "Kubernetes LoadBalancer/NodePort services:" $Yellow
        Write-Log "Found Kubernetes services"
        foreach ($service in $k8sServices) {
            Write-ColorOutput "  $($service.Namespace)/$($service.Name) ($($service.Type)): $($service.Ports)" $White
            Write-Log "  $($service.Namespace)/$($service.Name) ($($service.Type)): $($service.Ports)"
        }
    }
    else {
        Write-ColorOutput "No Kubernetes LoadBalancer/NodePort services found" $Yellow
        Write-Log "No Kubernetes LoadBalancer/NodePort services found"
    }

    return @{
        PortOpen = $isPortOpen
        Processes = $processes
        Containers = $containers
        TunnelRunning = $tunnelStatus.Running
        K8sServices = $k8sServices
    }
}

function Show-TroubleshootingSteps {
    param([hashtable]$Diagnosis)

    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Troubleshooting Steps" $Blue
    Write-ColorOutput "================================================" $Blue

    if (-not $Diagnosis.PortOpen) {
        Write-ColorOutput "Port is not accessible. Try these steps:" $Red
        Write-Log "Providing troubleshooting steps for inaccessible port"
        
        Write-ColorOutput "1. Check if Docker containers are running:" $White
        Write-ColorOutput "   docker-compose up -d" $Yellow
        Write-Log "   Suggested: docker-compose up -d"
        
        Write-ColorOutput "2. Check if Minikube is running:" $White
        Write-ColorOutput "   minikube start --profile=pfe-project" $Yellow
        Write-Log "   Suggested: minikube start --profile=pfe-project"
        
        Write-ColorOutput "3. Check if port is blocked by firewall:" $White
        Write-ColorOutput "   Test-NetConnection -ComputerName localhost -Port 1080" $Yellow
        Write-Log "   Suggested: Test-NetConnection -ComputerName localhost -Port 1080"
        
        Write-ColorOutput "4. Check Docker container logs:" $White
        Write-ColorOutput "   docker logs multi-cloud-mock-api" $Yellow
        Write-Log "   Suggested: docker logs multi-cloud-mock-api"
    }
    else {
        Write-ColorOutput "Port is accessible. Additional checks:" $Green
        Write-Log "Port is accessible, providing additional checks"
        
        if ($Diagnosis.TunnelRunning -eq $false) {
            Write-ColorOutput "1. Start Minikube tunnel for LoadBalancer services:" $White
            Write-ColorOutput "   minikube tunnel" $Yellow
            Write-Log "   Suggested: minikube tunnel"
        }
        
        Write-ColorOutput "2. Check service logs:" $White
        Write-ColorOutput "   docker logs multi-cloud-mock-api" $Yellow
        Write-Log "   Suggested: docker logs multi-cloud-mock-api"
        
        Write-ColorOutput "3. Test service manually:" $White
        Write-ColorOutput "   Invoke-WebRequest -Uri http://localhost:1080/health -UseBasicParsing" $Yellow
        Write-Log "   Suggested: Invoke-WebRequest -Uri http://localhost:1080/health -UseBasicParsing"
    }

    Write-ColorOutput "4. Check Kubernetes services:" $White
    Write-ColorOutput "   kubectl get services --all-namespaces" $Yellow
    Write-Log "   Suggested: kubectl get services --all-namespaces"
    
    Write-ColorOutput "5. Check Kubernetes pods:" $White
    Write-ColorOutput "   kubectl get pods --all-namespaces" $Yellow
    Write-Log "   Suggested: kubectl get pods --all-namespaces"
}

function Show-SystemInfo {
    Write-Log "Gathering system information..."
    
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "System Information" $Blue
    Write-ColorOutput "================================================" $Blue
    
    # OS Info
    $osInfo = Get-ComputerInfo | Select-Object WindowsProductName, WindowsVersion, TotalPhysicalMemory
    Write-ColorOutput "OS: $($osInfo.WindowsProductName) $($osInfo.WindowsVersion)" $White
    Write-Log "OS: $($osInfo.WindowsProductName) $($osInfo.WindowsVersion)"
    
    # Memory
    $memoryGB = [math]::Round($osInfo.TotalPhysicalMemory / 1GB, 1)
    Write-ColorOutput "Memory: $memoryGB GB" $White
    Write-Log "Memory: $memoryGB GB"
    
    # Docker Info
    try {
        $dockerVersion = docker --version 2>$null
        if ($dockerVersion) {
            Write-ColorOutput "Docker: $dockerVersion" $White
            Write-Log "Docker: $dockerVersion"
        }
    }
    catch {
        Write-ColorOutput "Docker: Not available" $Red
        Write-Log "Docker: Not available"
    }
    
    # Minikube Info
    try {
        $minikubeVersion = minikube version --short 2>$null
        if ($minikubeVersion) {
            Write-ColorOutput "Minikube: $minikubeVersion" $White
            Write-Log "Minikube: $minikubeVersion"
        }
    }
    catch {
        Write-ColorOutput "Minikube: Not available" $Red
        Write-Log "Minikube: Not available"
    }
    
    # kubectl Info
    try {
        $kubectlVersion = kubectl version --client --short 2>$null
        if ($kubectlVersion) {
            Write-ColorOutput "kubectl: $kubectlVersion" $White
            Write-Log "kubectl: $kubectlVersion"
        }
    }
    catch {
        Write-ColorOutput "kubectl: Not available" $Red
        Write-Log "kubectl: Not available"
    }
}

function Save-DiagnosisReport {
    param([hashtable]$Diagnosis)
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $report = "`n=== Diagnosis Summary ===`nDate: $timestamp`nPort: $Port`nHost: $HostName`n`nPort Accessible: $($Diagnosis.PortOpen)`nMinikube Tunnel Running: $($Diagnosis.TunnelRunning)`n`nProcesses Found: $($Diagnosis.Processes.Count)`nContainers Found: $($Diagnosis.Containers.Count)`nK8s Services Found: $($Diagnosis.K8sServices.Count)`n"
    
    Add-Content -Path $LOG_FILE -Value $report
    Write-ColorOutput "Diagnosis report saved to: ${LOG_FILE}" $Green
}

function Main {
    param([int]$Port, [string]$HostName = "localhost")
    
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Port Diagnosis for Multi-Cloud Infrastructure" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-Host ""
    
    # Initialize logging
    Initialize-Logging
    
    # Show system information
    Show-SystemInfo
    Write-Host ""
    
    # Perform port diagnosis
    $diagnosis = Show-PortDiagnosis -Port $Port -HostName $HostName
    
    # Show troubleshooting steps
    Show-TroubleshootingSteps -Diagnosis $diagnosis
    
    # Save diagnosis report
    Save-DiagnosisReport -Diagnosis $diagnosis
    
    Write-Host ""
    Write-ColorOutput "Diagnosis complete. Check ${LOG_FILE} for detailed report." $Green
}

# Handle command line arguments
if ($args -contains "help" -or $args -contains "--help" -or $args -contains "-h") {
    Write-ColorOutput "Usage: .\diagnose_port.ps1 [port] [hostname] [options]" $White
    Write-ColorOutput "Arguments:" $White
    Write-ColorOutput "  port              Port number to diagnose (default: 1080)" $White
    Write-ColorOutput "  hostname          Hostname to test (default: localhost)" $White
    Write-ColorOutput "Options:" $White
    Write-ColorOutput "  -Verbose          Enable verbose output" $White
    Write-ColorOutput "  help              Show this help message" $White
    Write-Host ""
    Write-ColorOutput "Examples:" $White
    Write-ColorOutput "  .\diagnose_port.ps1 1080" $Yellow
    Write-ColorOutput "  .\diagnose_port.ps1 8080 localhost" $Yellow
    exit 0
}

# Run main function
Main -Port $Port -HostName $HostName
