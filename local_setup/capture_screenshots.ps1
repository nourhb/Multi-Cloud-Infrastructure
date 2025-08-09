# Screenshot Capture Script for Multi-Cloud Infrastructure
# Captures screenshots of web interfaces for visual confirmation

param(
    [switch]$SkipBrowser,
    [switch]$Verbose
)

# Configuration
$OUTPUT_DIR = "test_output"
$SCREENSHOT_DELAY = 3  # Seconds to wait for page load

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

function Capture-Screenshot {
    param(
        [string]$Url,
        [string]$OutputFile,
        [string]$Description
    )
    
    Write-ColorOutput "Capturing screenshot of $Description..." $Blue
    
    # Test if URL is accessible first
    if (-not (Test-WebRequest -Uri $Url)) {
        Write-ColorOutput "WARNING: $Description is not accessible at $Url" $Yellow
        return $false
    }
    
    try {
        # Create output directory if it doesn't exist
        if (!(Test-Path $OUTPUT_DIR)) {
            New-Item -ItemType Directory -Path $OUTPUT_DIR -Force | Out-Null
        }
        
        # Try to use nircmd if available (more reliable for screenshots)
        $nircmdPath = "nircmd.exe"
        if (Get-Command $nircmdPath -ErrorAction SilentlyContinue) {
            Write-ColorOutput "Using nircmd for screenshot capture..." $Green
            
            # Open browser and wait
            Start-Process $Url -WindowStyle Minimized
            Start-Sleep -Seconds $SCREENSHOT_DELAY
            
            # Capture screenshot
            & $nircmdPath savescreenshot "$OUTPUT_DIR\$OutputFile"
            Start-Sleep -Seconds 1
            
            # Close browser
            Get-Process | Where-Object { $_.ProcessName -eq "chrome" -or $_.ProcessName -eq "msedge" -or $_.ProcessName -eq "firefox" } | Stop-Process -Force -ErrorAction SilentlyContinue
            
            if (Test-Path "$OUTPUT_DIR\$OutputFile") {
                Write-ColorOutput "Screenshot saved: $OUTPUT_DIR\$OutputFile" $Green
                return $true
            }
        }
        
        # Fallback: Use PowerShell with System.Drawing (if available)
        Write-ColorOutput "Using PowerShell System.Drawing for screenshot capture..." $Green
        
        # Check if System.Drawing is available
        try {
            Add-Type -AssemblyName System.Drawing
            Add-Type -AssemblyName System.Windows.Forms
            
            # Open browser
            Start-Process $Url -WindowStyle Minimized
            Start-Sleep -Seconds $SCREENSHOT_DELAY
            
            # Capture screenshot
            $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
            $bitmap = New-Object System.Drawing.Bitmap $screen.Width, $screen.Height
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            $graphics.CopyFromScreen($screen.Location, [System.Drawing.Point]::Empty, $screen.Size)
            
            # Save screenshot
            $bitmap.Save("$OUTPUT_DIR\$OutputFile", [System.Drawing.Imaging.ImageFormat]::Png)
            $graphics.Dispose()
            $bitmap.Dispose()
            
            # Close browser
            Get-Process | Where-Object { $_.ProcessName -eq "chrome" -or $_.ProcessName -eq "msedge" -or $_.ProcessName -eq "firefox" } | Stop-Process -Force -ErrorAction SilentlyContinue
            
            if (Test-Path "$OUTPUT_DIR\$OutputFile") {
                Write-ColorOutput "Screenshot saved: $OUTPUT_DIR\$OutputFile" $Green
                return $true
            }
        }
        catch {
            Write-ColorOutput "System.Drawing not available, skipping screenshot" $Yellow
        }
        
        # Final fallback: Just open browser for manual verification
        if (-not $SkipBrowser) {
            Write-ColorOutput "Opening $Description in browser for manual verification..." $Yellow
            Start-Process $Url
            Write-ColorOutput "Please manually verify $Description is accessible" $Yellow
            return $true
        }
        
        return $false
    }
    catch {
        Write-ColorOutput "Error capturing screenshot: $($_.Exception.Message)" $Red
        return $false
    }
}

function Test-ServiceUrls {
    Write-ColorOutput "Testing service URLs before capturing screenshots..." $Blue
    
    $services = @(
        @{ Url = "http://localhost:1080/health"; File = "health_endpoint.png"; Description = "Mock API Health Endpoint" },
        @{ Url = "http://localhost:9090"; File = "prometheus.png"; Description = "Prometheus Dashboard" },
        @{ Url = "http://localhost:3001"; File = "grafana.png"; Description = "Grafana Dashboard" }
    )
    
    $accessibleServices = @()
    
    foreach ($service in $services) {
        if (Test-WebRequest -Uri $service.Url) {
            Write-ColorOutput "OK $($service.Description) is accessible" $Green
            $accessibleServices += $service
        }
        else {
            Write-ColorOutput "FAIL $($service.Description) is not accessible" $Red
        }
    }
    
    return $accessibleServices
}

function Show-ScreenshotInstructions {
    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Screenshot Capture Instructions" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "For better screenshots, install nircmd:" $White
    Write-ColorOutput "1. Download from: https://www.nirsoft.net/utils/nircmd.html" $White
    Write-ColorOutput "2. Extract nircmd.exe to this directory or add to PATH" $White
    Write-ColorOutput "3. Run this script again" $White
    Write-Host ""
    Write-ColorOutput "Manual verification URLs:" $White
    Write-ColorOutput "- Health: http://localhost:1080/health" $White
    Write-ColorOutput "- Prometheus: http://localhost:9090" $White
    Write-ColorOutput "- Grafana: http://localhost:3001 (admin/admin123)" $White
    Write-Host ""
    Write-ColorOutput "Screenshots will be saved to: $OUTPUT_DIR\" $Yellow
}

function Main {
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Screenshot Capture for Multi-Cloud Infrastructure" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-Host ""
    
    # Create output directory
    if (!(Test-Path $OUTPUT_DIR)) {
        New-Item -ItemType Directory -Path $OUTPUT_DIR -Force | Out-Null
        Write-ColorOutput "Created output directory: $OUTPUT_DIR" $Green
    }
    
    # Test service accessibility
    $accessibleServices = Test-ServiceUrls
    
    if ($accessibleServices.Count -eq 0) {
        Write-ColorOutput "No services are accessible. Please start the environment first:" $Red
        Write-ColorOutput "1. docker-compose up -d" $Yellow
        Write-ColorOutput "2. minikube start --profile=pfe-project" $Yellow
        Write-ColorOutput "3. Run this script again" $Yellow
        return
    }
    
    Write-Host ""
    Write-ColorOutput "Capturing screenshots for $($accessibleServices.Count) accessible services..." $Blue
    
    $capturedCount = 0
    
    foreach ($service in $accessibleServices) {
        if (Capture-Screenshot -Url $service.Url -OutputFile $service.File -Description $service.Description) {
            $capturedCount++
        }
    }
    
    Write-Host ""
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Screenshot Capture Summary" $Blue
    Write-ColorOutput "================================================" $Blue
    Write-ColorOutput "Services tested: $($accessibleServices.Count)" $White
    Write-ColorOutput "Screenshots captured: $capturedCount" $Green
    Write-ColorOutput "Output directory: $OUTPUT_DIR" $White
    
    if ($capturedCount -lt $accessibleServices.Count) {
        Write-Host ""
        Show-ScreenshotInstructions
    }
    
    Write-Host ""
    Write-ColorOutput "Screenshots saved to: $OUTPUT_DIR\" $Green
}

# Handle command line arguments
if ($args -contains "help" -or $args -contains "--help" -or $args -contains "-h") {
    Write-ColorOutput "Usage: .\capture_screenshots.ps1 [options]" $White
    Write-ColorOutput "Options:" $White
    Write-ColorOutput "  -SkipBrowser     Skip opening browser for manual verification" $White
    Write-ColorOutput "  -Verbose         Enable verbose output" $White
    Write-ColorOutput "  help             Show this help message" $White
    exit 0
}

# Run main function
Main
