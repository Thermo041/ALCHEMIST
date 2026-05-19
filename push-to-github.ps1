# Automated GitHub Push Script
# This script will push your code to GitHub

$ErrorActionPreference = "Stop"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "GitHub Push Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Navigate to project directory
$projectPath = "c:\HARD DRIVE\ANTIGRAVITY\devops-assignment"
Set-Location $projectPath

Write-Host "Step 1: Initializing Git repository..." -ForegroundColor Yellow
try {
    git init
    Write-Host "✅ Git initialized" -ForegroundColor Green
} catch {
    Write-Host "⚠️  Git already initialized" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Step 2: Adding all files..." -ForegroundColor Yellow
git add .
Write-Host "✅ Files added" -ForegroundColor Green

Write-Host ""
Write-Host "Step 3: Checking what will be committed..." -ForegroundColor Yellow
Write-Host "Files to be committed:" -ForegroundColor Cyan
git status --short

Write-Host ""
Write-Host "IMPORTANT: Verify these files are INCLUDED:" -ForegroundColor Yellow
Write-Host "  ✅ terraform.tfvars.example" -ForegroundColor White
Write-Host "  ✅ All .tf files" -ForegroundColor White
Write-Host "  ✅ All .sh files" -ForegroundColor White
Write-Host "  ✅ README.md" -ForegroundColor White
Write-Host ""
Write-Host "IMPORTANT: Verify these files are EXCLUDED:" -ForegroundColor Yellow
Write-Host "  ❌ terraform.tfvars" -ForegroundColor White
Write-Host "  ❌ terraform.tfstate" -ForegroundColor White
Write-Host "  ❌ .terraform/" -ForegroundColor White
Write-Host ""

$continue = Read-Host "Does this look correct? (yes/no)"
if ($continue -ne "yes") {
    Write-Host "❌ Aborted by user" -ForegroundColor Red
    exit
}

Write-Host ""
Write-Host "Step 4: Committing files..." -ForegroundColor Yellow
git commit -m "DevOps Internship Assignment - Distributed Inference System

- Deployed 3-VM distributed inference system on GCP
- Private network isolation with VPC and subnet
- Workers communicate via RPC over private network
- JSON HTTP API exposed on public endpoint
- Fully reproducible with Terraform IaC
- Complete documentation and deployment scripts"

Write-Host "✅ Files committed" -ForegroundColor Green

Write-Host ""
Write-Host "Step 5: Connecting to GitHub repository..." -ForegroundColor Yellow
$repoUrl = "https://github.com/Thermo041/ALCHEMIST.git"

# Remove existing remote if it exists
try {
    git remote remove origin 2>$null
} catch {
    # Ignore error if remote doesn't exist
}

git remote add origin $repoUrl
Write-Host "✅ Connected to $repoUrl" -ForegroundColor Green

Write-Host ""
Write-Host "Step 6: Setting branch to main..." -ForegroundColor Yellow
git branch -M main
Write-Host "✅ Branch set to main" -ForegroundColor Green

Write-Host ""
Write-Host "Step 7: Pushing to GitHub..." -ForegroundColor Yellow
Write-Host "⚠️  You may be prompted for GitHub credentials" -ForegroundColor Yellow
Write-Host ""

try {
    git push -u origin main
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "✅ SUCCESS! Code pushed to GitHub" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Cyan
    Write-Host "1. Visit: https://github.com/Thermo041/ALCHEMIST" -ForegroundColor White
    Write-Host "2. Verify all files are there" -ForegroundColor White
    Write-Host "3. Check terraform.tfvars.example is visible" -ForegroundColor White
    Write-Host "4. Check terraform.tfvars is NOT visible" -ForegroundColor White
    Write-Host "5. Send submission email" -ForegroundColor White
} catch {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "❌ Push failed" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "Common issues:" -ForegroundColor Yellow
    Write-Host "1. Authentication required - You need to sign in to GitHub" -ForegroundColor White
    Write-Host "2. Use GitHub Desktop (easier) or Personal Access Token" -ForegroundColor White
    Write-Host ""
    Write-Host "GitHub Desktop: https://desktop.github.com/" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Error details:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
}

Write-Host ""
Write-Host "Script completed at: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Gray
