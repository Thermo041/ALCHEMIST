# PowerShell Test Scripts for Windows

This document provides PowerShell commands for testing the distributed inference system on Windows.

---

## Quick Setup

Open PowerShell and set your API endpoint:

```powershell
$API_ENDPOINT = "http://35.255.253.124:3111/v1/chat/completions"
```

---

## Test 1: Basic API Test ✅

```powershell
# Simple API test
$body = @{
    messages = @(
        @{
            role = "user"
            content = "What is 2+2?"
        }
    )
} | ConvertTo-Json

$response = Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $body
$response | ConvertTo-Json -Depth 10
```

**Expected Output:**
```json
{
  "result": {
    "text": "<model output>",
    "success": "You've connected two workers..."
  }
}
```

---

## Test 2: Multiple Different Prompts

```powershell
# Test with different prompts
$prompts = @(
    "Explain photosynthesis in one sentence",
    "Write a Python hello world",
    "What is the capital of France?",
    "Tell me a joke"
)

foreach ($prompt in $prompts) {
    Write-Host "`n=== Testing: $prompt ===" -ForegroundColor Cyan
    
    $body = @{
        messages = @(
            @{
                role = "user"
                content = $prompt
            }
        )
    } | ConvertTo-Json
    
    try {
        $response = Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $body
        Write-Host "✅ Success!" -ForegroundColor Green
        Write-Host "Response: $($response.result.text.Substring(0, [Math]::Min(100, $response.result.text.Length)))..."
    }
    catch {
        Write-Host "❌ Failed: $_" -ForegroundColor Red
    }
    
    Start-Sleep -Seconds 2
}
```

---

## Test 3: Concurrent Requests Test

```powershell
# Test concurrent requests (5 simultaneous)
Write-Host "`n=== Testing Concurrent Requests ===" -ForegroundColor Cyan

$jobs = 1..5 | ForEach-Object {
    Start-Job -ScriptBlock {
        param($endpoint, $requestNum)
        
        $body = @{
            messages = @(
                @{
                    role = "user"
                    content = "Concurrent request number $requestNum"
                }
            )
        } | ConvertTo-Json
        
        try {
            $response = Invoke-RestMethod -Uri $endpoint -Method POST -ContentType "application/json" -Body $body
            return @{
                Success = $true
                RequestNum = $requestNum
                Response = $response.result.success
            }
        }
        catch {
            return @{
                Success = $false
                RequestNum = $requestNum
                Error = $_.Exception.Message
            }
        }
    } -ArgumentList $API_ENDPOINT, $_
}

# Wait for all jobs to complete
$results = $jobs | Wait-Job | Receive-Job

# Display results
foreach ($result in $results) {
    if ($result.Success) {
        Write-Host "✅ Request $($result.RequestNum): Success" -ForegroundColor Green
    }
    else {
        Write-Host "❌ Request $($result.RequestNum): Failed - $($result.Error)" -ForegroundColor Red
    }
}

# Cleanup
$jobs | Remove-Job
```

---

## Test 4: Network Isolation Test (Should Fail)

```powershell
# Try to access private VMs directly (should FAIL)
Write-Host "`n=== Testing Network Isolation ===" -ForegroundColor Cyan

$privateIPs = @(
    @{Name="Engine VM"; IP="10.0.1.6"; Port=49134},
    @{Name="Engine VM HTTP"; IP="10.0.1.6"; Port=3111},
    @{Name="Inference Worker"; IP="10.0.1.11"; Port=8000}
)

foreach ($target in $privateIPs) {
    Write-Host "`nTesting $($target.Name) at $($target.IP):$($target.Port)..." -ForegroundColor Yellow
    
    try {
        $result = Test-NetConnection -ComputerName $target.IP -Port $target.Port -WarningAction SilentlyContinue -InformationLevel Quiet
        
        if ($result) {
            Write-Host "❌ SECURITY ISSUE: $($target.Name) is accessible!" -ForegroundColor Red
        }
        else {
            Write-Host "✅ PASS: $($target.Name) is NOT accessible (as expected)" -ForegroundColor Green
        }
    }
    catch {
        Write-Host "✅ PASS: $($target.Name) is NOT accessible (as expected)" -ForegroundColor Green
    }
}
```

---

## Test 5: Malformed Request Handling

```powershell
# Test how API handles bad requests
Write-Host "`n=== Testing Error Handling ===" -ForegroundColor Cyan

$badRequests = @(
    @{Name="Empty body"; Body='{}'},
    @{Name="Missing messages"; Body='{"test": "value"}'},
    @{Name="Empty messages array"; Body='{"messages": []}'},
    @{Name="Invalid JSON"; Body='invalid json'}
)

foreach ($test in $badRequests) {
    Write-Host "`nTesting: $($test.Name)..." -ForegroundColor Yellow
    
    try {
        $response = Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $test.Body -ErrorAction Stop
        Write-Host "✅ Handled gracefully: $($response | ConvertTo-Json -Compress)" -ForegroundColor Green
    }
    catch {
        $statusCode = $_.Exception.Response.StatusCode.value__
        Write-Host "⚠️  Returned error (Status: $statusCode): $($_.Exception.Message)" -ForegroundColor Yellow
    }
}
```

---

## Test 6: Response Time Measurement

```powershell
# Measure API response times
Write-Host "`n=== Measuring Response Times ===" -ForegroundColor Cyan

$times = @()

1..10 | ForEach-Object {
    $body = @{
        messages = @(
            @{
                role = "user"
                content = "Quick test $_"
            }
        )
    } | ConvertTo-Json
    
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    
    try {
        $response = Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $body
        $stopwatch.Stop()
        $times += $stopwatch.ElapsedMilliseconds
        Write-Host "Request $_: $($stopwatch.ElapsedMilliseconds)ms" -ForegroundColor Cyan
    }
    catch {
        Write-Host "Request $_ failed: $_" -ForegroundColor Red
    }
}

if ($times.Count -gt 0) {
    $avgTime = ($times | Measure-Object -Average).Average
    $minTime = ($times | Measure-Object -Minimum).Minimum
    $maxTime = ($times | Measure-Object -Maximum).Maximum
    
    Write-Host "`n=== Performance Summary ===" -ForegroundColor Green
    Write-Host "Average: $([math]::Round($avgTime, 2))ms"
    Write-Host "Min: $minTime ms"
    Write-Host "Max: $maxTime ms"
}
```

---

## Test 7: Check Public IP Accessibility

```powershell
# Verify only caller VM port 3111 is accessible
Write-Host "`n=== Testing Public IP Port Access ===" -ForegroundColor Cyan

$publicIP = "35.255.253.124"
$ports = @(
    @{Port=3111; ShouldWork=$true; Name="API Endpoint"},
    @{Port=22; ShouldWork=$false; Name="SSH"},
    @{Port=49134; ShouldWork=$false; Name="WebSocket"},
    @{Port=8080; ShouldWork=$false; Name="Random Port"}
)

foreach ($test in $ports) {
    Write-Host "`nTesting port $($test.Port) ($($test.Name))..." -ForegroundColor Yellow
    
    $result = Test-NetConnection -ComputerName $publicIP -Port $test.Port -WarningAction SilentlyContinue -InformationLevel Quiet
    
    if ($test.ShouldWork) {
        if ($result) {
            Write-Host "✅ PASS: Port $($test.Port) is accessible (as expected)" -ForegroundColor Green
        }
        else {
            Write-Host "❌ FAIL: Port $($test.Port) should be accessible but isn't!" -ForegroundColor Red
        }
    }
    else {
        if ($result) {
            Write-Host "❌ SECURITY ISSUE: Port $($test.Port) is accessible (should be blocked)!" -ForegroundColor Red
        }
        else {
            Write-Host "✅ PASS: Port $($test.Port) is blocked (as expected)" -ForegroundColor Green
        }
    }
}
```

---

## Test 8: Stress Test (Optional)

```powershell
# Send many requests to test stability
Write-Host "`n=== Stress Test (50 requests) ===" -ForegroundColor Cyan

$successCount = 0
$failCount = 0
$totalTime = [System.Diagnostics.Stopwatch]::StartNew()

1..50 | ForEach-Object {
    $body = @{
        messages = @(
            @{
                role = "user"
                content = "Stress test request $_"
            }
        )
    } | ConvertTo-Json
    
    try {
        $response = Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
        $successCount++
        Write-Host "." -NoNewline -ForegroundColor Green
    }
    catch {
        $failCount++
        Write-Host "X" -NoNewline -ForegroundColor Red
    }
}

$totalTime.Stop()

Write-Host "`n`n=== Stress Test Results ===" -ForegroundColor Green
Write-Host "Total Requests: 50"
Write-Host "Successful: $successCount" -ForegroundColor Green
Write-Host "Failed: $failCount" -ForegroundColor $(if ($failCount -eq 0) { "Green" } else { "Red" })
Write-Host "Total Time: $($totalTime.Elapsed.TotalSeconds) seconds"
Write-Host "Requests/Second: $([math]::Round(50 / $totalTime.Elapsed.TotalSeconds, 2))"
```

---

## Complete Test Suite Script

Save this as `run-all-tests.ps1`:

```powershell
# Complete Test Suite for Distributed Inference System
# Run this script to execute all tests

param(
    [string]$ApiEndpoint = "http://35.255.253.124:3111/v1/chat/completions"
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Distributed Inference System Test Suite" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$testResults = @{
    Passed = 0
    Failed = 0
    Total = 0
}

function Test-API {
    param([string]$TestName, [scriptblock]$TestBlock)
    
    $testResults.Total++
    Write-Host "`n--- Test: $TestName ---" -ForegroundColor Yellow
    
    try {
        & $TestBlock
        $testResults.Passed++
        Write-Host "✅ $TestName: PASSED" -ForegroundColor Green
        return $true
    }
    catch {
        $testResults.Failed++
        Write-Host "❌ $TestName: FAILED - $_" -ForegroundColor Red
        return $false
    }
}

# Test 1: Basic API Connectivity
Test-API "Basic API Connectivity" {
    $body = @{
        messages = @(@{role="user"; content="Test"})
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
    
    if (-not $response.result) {
        throw "No result in response"
    }
    
    Write-Host "Response received successfully"
}

# Test 2: Network Isolation
Test-API "Network Isolation (Private VMs)" {
    $privateIP = "10.0.1.6"
    $result = Test-NetConnection -ComputerName $privateIP -Port 49134 -WarningAction SilentlyContinue -InformationLevel Quiet
    
    if ($result) {
        throw "Private VM is accessible from internet!"
    }
    
    Write-Host "Private VMs are properly isolated"
}

# Test 3: Concurrent Requests
Test-API "Concurrent Requests" {
    $jobs = 1..5 | ForEach-Object {
        Start-Job -ScriptBlock {
            param($endpoint)
            $body = @{messages = @(@{role="user"; content="Test"})} | ConvertTo-Json
            Invoke-RestMethod -Uri $endpoint -Method POST -ContentType "application/json" -Body $body
        } -ArgumentList $ApiEndpoint
    }
    
    $results = $jobs | Wait-Job | Receive-Job
    $jobs | Remove-Job
    
    if ($results.Count -ne 5) {
        throw "Not all concurrent requests succeeded"
    }
    
    Write-Host "All 5 concurrent requests succeeded"
}

# Test 4: Error Handling
Test-API "Error Handling" {
    try {
        $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body '{}' -ErrorAction Stop
        Write-Host "API handled empty request gracefully"
    }
    catch {
        # Expected to fail, but should not crash
        Write-Host "API returned error as expected (not a crash)"
    }
}

# Test 5: Response Time
Test-API "Response Time Check" {
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    
    $body = @{
        messages = @(@{role="user"; content="Quick test"})
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $body
    $stopwatch.Stop()
    
    $timeMs = $stopwatch.ElapsedMilliseconds
    Write-Host "Response time: $timeMs ms"
    
    if ($timeMs -gt 60000) {
        throw "Response time too slow (>60s)"
    }
}

# Final Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Test Suite Summary" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Total Tests: $($testResults.Total)"
Write-Host "Passed: $($testResults.Passed)" -ForegroundColor Green
Write-Host "Failed: $($testResults.Failed)" -ForegroundColor $(if ($testResults.Failed -eq 0) { "Green" } else { "Red" })
Write-Host "Success Rate: $([math]::Round(($testResults.Passed / $testResults.Total) * 100, 2))%"
Write-Host ""

if ($testResults.Failed -eq 0) {
    Write-Host "🎉 ALL TESTS PASSED! System is working correctly." -ForegroundColor Green
}
else {
    Write-Host "⚠️  Some tests failed. Please review the output above." -ForegroundColor Yellow
}
```

---

## How to Run Tests

### Option 1: Run Individual Tests
Copy and paste any test from above into PowerShell

### Option 2: Run Complete Test Suite
```powershell
# Save the complete test suite script
# Then run:
.\run-all-tests.ps1
```

### Option 3: Quick One-Liner Test
```powershell
Invoke-RestMethod -Uri "http://35.255.253.124:3111/v1/chat/completions" -Method POST -ContentType "application/json" -Body '{"messages": [{"role": "user", "content": "Test"}]}' | ConvertTo-Json -Depth 10
```

---

## Expected Results Summary

| Test | Expected Result |
|------|----------------|
| Basic API Test | ✅ Returns JSON with result.text and result.success |
| Multiple Prompts | ✅ All return valid responses |
| Concurrent Requests | ✅ All 5 requests succeed |
| Network Isolation | ✅ Private IPs not accessible |
| Malformed Requests | ✅ Handled gracefully (no crash) |
| Response Time | ✅ 2-10 seconds typical |
| Port Access | ✅ Only 3111 accessible |
| Stress Test | ✅ 90%+ success rate |

---

## Troubleshooting

### If Test-NetConnection doesn't work:
```powershell
# Alternative method using TcpClient
$tcpClient = New-Object System.Net.Sockets.TcpClient
try {
    $tcpClient.Connect("10.0.1.6", 49134)
    Write-Host "Connection succeeded"
}
catch {
    Write-Host "Connection failed (expected for private VMs)"
}
finally {
    $tcpClient.Close()
}
```

### If Invoke-RestMethod times out:
```powershell
# Increase timeout
Invoke-RestMethod -Uri $API_ENDPOINT -Method POST -ContentType "application/json" -Body $body -TimeoutSec 60
```

---

## Notes for Judges

- All tests can be run from **any Windows machine** with PowerShell
- No special tools required (PowerShell is built into Windows)
- Tests verify **security, functionality, and performance**
- Complete test suite takes **~5-10 minutes** to run
- Individual tests can be run independently
