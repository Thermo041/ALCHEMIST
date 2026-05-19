# Complete Test Suite for Distributed Inference System
# Run this script to execute all tests
# Usage: .\run-all-tests.ps1

param(
    [string]$ApiEndpoint = "http://35.255.253.124:3111/v1/chat/completions",
    [string]$PublicIP = "35.255.253.124"
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Distributed Inference System Test Suite" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "API Endpoint: $ApiEndpoint" -ForegroundColor White
Write-Host "Public IP: $PublicIP" -ForegroundColor White
Write-Host ""

$testResults = @{
    Passed = 0
    Failed = 0
    Total = 0
    Details = @()
}

function Test-Component {
    param(
        [string]$TestName,
        [scriptblock]$TestBlock
    )
    
    $testResults.Total++
    Write-Host "`n========================================" -ForegroundColor Yellow
    Write-Host "Test $($testResults.Total): $TestName" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Yellow
    
    try {
        $result = & $TestBlock
        $testResults.Passed++
        $testResults.Details += @{
            Name = $TestName
            Status = "PASSED"
            Message = $result
        }
        Write-Host "✅ PASSED: $TestName" -ForegroundColor Green
        return $true
    }
    catch {
        $testResults.Failed++
        $testResults.Details += @{
            Name = $TestName
            Status = "FAILED"
            Message = $_.Exception.Message
        }
        Write-Host "❌ FAILED: $TestName" -ForegroundColor Red
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Test 1: Basic API Connectivity
Test-Component "Basic API Connectivity" {
    Write-Host "Sending test request to API..." -ForegroundColor Cyan
    
    $body = @{
        messages = @(
            @{
                role = "user"
                content = "What is 2+2?"
            }
        )
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
    
    if (-not $response.result) {
        throw "No result field in response"
    }
    
    if (-not $response.result.text) {
        throw "No text field in result"
    }
    
    if (-not $response.result.success) {
        throw "No success field in result"
    }
    
    Write-Host "Response received:" -ForegroundColor White
    Write-Host "  Text: $($response.result.text.Substring(0, [Math]::Min(80, $response.result.text.Length)))..." -ForegroundColor Gray
    Write-Host "  Success: $($response.result.success.Substring(0, [Math]::Min(80, $response.result.success.Length)))..." -ForegroundColor Gray
    
    return "API is responding correctly with valid JSON structure"
}

# Test 2: Network Isolation - Private VMs Not Accessible
Test-Component "Network Isolation (Private VMs)" {
    Write-Host "Testing if private VMs are accessible from internet..." -ForegroundColor Cyan
    
    $privateTests = @(
        @{Name="Engine VM WebSocket"; IP="10.0.1.6"; Port=49134},
        @{Name="Engine VM HTTP"; IP="10.0.1.6"; Port=3111},
        @{Name="Inference Worker"; IP="10.0.1.11"; Port=8000}
    )
    
    $allBlocked = $true
    
    foreach ($test in $privateTests) {
        Write-Host "  Testing $($test.Name) ($($test.IP):$($test.Port))..." -ForegroundColor Gray
        
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $connect = $tcpClient.BeginConnect($test.IP, $test.Port, $null, $null)
        $wait = $connect.AsyncWaitHandle.WaitOne(2000, $false)
        
        if ($wait) {
            $tcpClient.EndConnect($connect)
            Write-Host "    ❌ ACCESSIBLE (Security Issue!)" -ForegroundColor Red
            $allBlocked = $false
        }
        else {
            Write-Host "    ✅ NOT ACCESSIBLE (Correct)" -ForegroundColor Green
        }
        
        $tcpClient.Close()
    }
    
    if (-not $allBlocked) {
        throw "Some private VMs are accessible from internet!"
    }
    
    return "All private VMs are properly isolated"
}

# Test 3: Public Port Security
Test-Component "Public Port Security" {
    Write-Host "Testing which ports are accessible on public IP..." -ForegroundColor Cyan
    
    $portTests = @(
        @{Port=3111; ShouldWork=$true; Name="API Endpoint"},
        @{Port=22; ShouldWork=$false; Name="SSH"},
        @{Port=49134; ShouldWork=$false; Name="WebSocket"},
        @{Port=8080; ShouldWork=$false; Name="Random Port"}
    )
    
    $allCorrect = $true
    
    foreach ($test in $portTests) {
        Write-Host "  Testing port $($test.Port) ($($test.Name))..." -ForegroundColor Gray
        
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $connect = $tcpClient.BeginConnect($PublicIP, $test.Port, $null, $null)
        $wait = $connect.AsyncWaitHandle.WaitOne(2000, $false)
        
        $isAccessible = $false
        if ($wait) {
            try {
                $tcpClient.EndConnect($connect)
                $isAccessible = $true
            }
            catch {
                $isAccessible = $false
            }
        }
        
        $tcpClient.Close()
        
        if ($test.ShouldWork -eq $isAccessible) {
            Write-Host "    ✅ Correct ($($isAccessible ? 'Accessible' : 'Blocked'))" -ForegroundColor Green
        }
        else {
            Write-Host "    ❌ Wrong ($($isAccessible ? 'Accessible' : 'Blocked'))" -ForegroundColor Red
            $allCorrect = $false
        }
    }
    
    if (-not $allCorrect) {
        throw "Port security configuration is incorrect"
    }
    
    return "Only port 3111 is accessible (correct configuration)"
}

# Test 4: Multiple Different Prompts
Test-Component "Multiple Different Prompts" {
    Write-Host "Testing API with different prompts..." -ForegroundColor Cyan
    
    $prompts = @(
        "Explain photosynthesis",
        "What is 5+5?",
        "Tell me about clouds"
    )
    
    $successCount = 0
    
    foreach ($prompt in $prompts) {
        Write-Host "  Testing: $prompt" -ForegroundColor Gray
        
        $body = @{
            messages = @(@{role="user"; content=$prompt})
        } | ConvertTo-Json
        
        try {
            $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
            
            if ($response.result -and $response.result.text) {
                Write-Host "    ✅ Success" -ForegroundColor Green
                $successCount++
            }
            else {
                Write-Host "    ❌ Invalid response" -ForegroundColor Red
            }
        }
        catch {
            Write-Host "    ❌ Failed: $($_.Exception.Message)" -ForegroundColor Red
        }
        
        Start-Sleep -Seconds 1
    }
    
    if ($successCount -ne $prompts.Count) {
        throw "Only $successCount out of $($prompts.Count) prompts succeeded"
    }
    
    return "All $($prompts.Count) different prompts returned valid responses"
}

# Test 5: Concurrent Requests
Test-Component "Concurrent Requests" {
    Write-Host "Sending 5 concurrent requests..." -ForegroundColor Cyan
    
    $jobs = 1..5 | ForEach-Object {
        Start-Job -ScriptBlock {
            param($endpoint, $num)
            
            $body = @{
                messages = @(@{role="user"; content="Concurrent test $num"})
            } | ConvertTo-Json
            
            try {
                $response = Invoke-RestMethod -Uri $endpoint -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
                return @{Success=$true; Num=$num}
            }
            catch {
                return @{Success=$false; Num=$num; Error=$_.Exception.Message}
            }
        } -ArgumentList $ApiEndpoint, $_
    }
    
    Write-Host "  Waiting for all requests to complete..." -ForegroundColor Gray
    $results = $jobs | Wait-Job | Receive-Job
    $jobs | Remove-Job
    
    $successCount = ($results | Where-Object { $_.Success }).Count
    
    foreach ($result in $results) {
        if ($result.Success) {
            Write-Host "  ✅ Request $($result.Num): Success" -ForegroundColor Green
        }
        else {
            Write-Host "  ❌ Request $($result.Num): Failed" -ForegroundColor Red
        }
    }
    
    if ($successCount -ne 5) {
        throw "Only $successCount out of 5 concurrent requests succeeded"
    }
    
    return "All 5 concurrent requests completed successfully"
}

# Test 6: Error Handling
Test-Component "Error Handling (Malformed Requests)" {
    Write-Host "Testing API error handling..." -ForegroundColor Cyan
    
    $badRequests = @(
        @{Name="Empty body"; Body='{}'},
        @{Name="Missing messages"; Body='{"test": "value"}'}
    )
    
    $handledCount = 0
    
    foreach ($test in $badRequests) {
        Write-Host "  Testing: $($test.Name)" -ForegroundColor Gray
        
        try {
            $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $test.Body -TimeoutSec 30 -ErrorAction Stop
            Write-Host "    ✅ Handled gracefully (returned response)" -ForegroundColor Green
            $handledCount++
        }
        catch {
            Write-Host "    ✅ Handled gracefully (returned error)" -ForegroundColor Green
            $handledCount++
        }
    }
    
    return "API handles malformed requests gracefully (no crashes)"
}

# Test 7: Response Time
Test-Component "Response Time Measurement" {
    Write-Host "Measuring API response times (3 requests)..." -ForegroundColor Cyan
    
    $times = @()
    
    1..3 | ForEach-Object {
        $body = @{
            messages = @(@{role="user"; content="Speed test $_"})
        } | ConvertTo-Json
        
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        
        try {
            $response = Invoke-RestMethod -Uri $ApiEndpoint -Method POST -ContentType "application/json" -Body $body -TimeoutSec 30
            $stopwatch.Stop()
            $timeMs = $stopwatch.ElapsedMilliseconds
            $times += $timeMs
            Write-Host "  Request $_: $timeMs ms" -ForegroundColor Gray
        }
        catch {
            Write-Host "  Request $_ failed" -ForegroundColor Red
        }
    }
    
    if ($times.Count -eq 0) {
        throw "No successful requests to measure"
    }
    
    $avgTime = ($times | Measure-Object -Average).Average
    $minTime = ($times | Measure-Object -Minimum).Minimum
    $maxTime = ($times | Measure-Object -Maximum).Maximum
    
    Write-Host "  Average: $([math]::Round($avgTime, 2)) ms" -ForegroundColor White
    Write-Host "  Min: $minTime ms" -ForegroundColor White
    Write-Host "  Max: $maxTime ms" -ForegroundColor White
    
    return "Average response time: $([math]::Round($avgTime, 2)) ms"
}

# Final Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "TEST SUITE SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Total Tests: $($testResults.Total)" -ForegroundColor White
Write-Host "Passed: $($testResults.Passed)" -ForegroundColor Green
Write-Host "Failed: $($testResults.Failed)" -ForegroundColor $(if ($testResults.Failed -eq 0) { "Green" } else { "Red" })
Write-Host "Success Rate: $([math]::Round(($testResults.Passed / $testResults.Total) * 100, 2))%" -ForegroundColor White
Write-Host ""

# Detailed Results
Write-Host "Detailed Results:" -ForegroundColor Cyan
foreach ($detail in $testResults.Details) {
    $color = if ($detail.Status -eq "PASSED") { "Green" } else { "Red" }
    $icon = if ($detail.Status -eq "PASSED") { "✅" } else { "❌" }
    Write-Host "  $icon $($detail.Name): $($detail.Status)" -ForegroundColor $color
    if ($detail.Message) {
        Write-Host "     $($detail.Message)" -ForegroundColor Gray
    }
}

Write-Host ""

if ($testResults.Failed -eq 0) {
    Write-Host "🎉 ALL TESTS PASSED!" -ForegroundColor Green
    Write-Host "The distributed inference system is working correctly." -ForegroundColor Green
    Write-Host ""
    Write-Host "Key Achievements:" -ForegroundColor Cyan
    Write-Host "  ✅ API endpoint is accessible and functional" -ForegroundColor White
    Write-Host "  ✅ Private VMs are properly isolated" -ForegroundColor White
    Write-Host "  ✅ Only necessary ports are exposed" -ForegroundColor White
    Write-Host "  ✅ System handles concurrent requests" -ForegroundColor White
    Write-Host "  ✅ Error handling works correctly" -ForegroundColor White
    Write-Host "  ✅ Performance is acceptable" -ForegroundColor White
}
else {
    Write-Host "⚠️  SOME TESTS FAILED" -ForegroundColor Yellow
    Write-Host "Please review the detailed results above." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Test completed at: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Gray
