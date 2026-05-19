$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "iii Distributed Inference System" -ForegroundColor Cyan
Write-Host "Quick Deployment Script (Windows)" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

function Print-Success {
    param($Message)
    Write-Host "OK: $Message" -ForegroundColor Green
}

function Print-Error {
    param($Message)
    Write-Host "ERROR: $Message" -ForegroundColor Red
}

function Print-Info {
    param($Message)
    Write-Host "INFO: $Message" -ForegroundColor Yellow
}

if (-not (Test-Path "main.tf")) {
    Print-Error "Please run this script from the terraform directory."
    exit 1
}

if (-not (Test-Path "terraform.tfvars")) {
    Print-Error "terraform.tfvars not found. Copy terraform.tfvars.example and fill in project_id and ssh_public_key first."
    exit 1
}

Write-Host "Step 1: Checking prerequisites..." -ForegroundColor Cyan

try {
    $null = gcloud --version 2>&1
    Print-Success "gcloud CLI found"
} catch {
    Print-Error "gcloud CLI not found."
    exit 1
}

try {
    $null = terraform --version 2>&1
    Print-Success "Terraform found"
} catch {
    Print-Error "Terraform not found."
    exit 1
}

Write-Host ""
Write-Host "Step 2: Checking GCP authentication..." -ForegroundColor Cyan

$authList = gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>&1
if ([string]::IsNullOrWhiteSpace($authList)) {
    Print-Error "Not authenticated with GCP. Run: gcloud auth login"
    exit 1
}
Print-Success "GCP authentication verified"

$projectId = gcloud config get-value project 2>$null
if ([string]::IsNullOrWhiteSpace($projectId)) {
    Print-Error "No GCP project set. Run: gcloud config set project YOUR_PROJECT_ID"
    exit 1
}
Print-Success "Using GCP project: $projectId"

Write-Host ""
Write-Host "Step 3: Enabling required GCP APIs..." -ForegroundColor Cyan
Print-Info "Enabling Compute Engine API..."
gcloud services enable compute.googleapis.com --quiet
Print-Success "Required APIs enabled"

Write-Host ""
Write-Host "Step 4: Initializing Terraform..." -ForegroundColor Cyan
terraform init
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Print-Success "Terraform initialized"

Write-Host ""
Write-Host "Step 5: Validating Terraform configuration..." -ForegroundColor Cyan
terraform validate
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Print-Success "Configuration is valid"

Write-Host ""
Write-Host "Step 6: Generating deployment plan..." -ForegroundColor Cyan
terraform plan
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
Print-Info "Review the plan above carefully."
$confirm = Read-Host "Do you want to proceed with deployment? (yes/no)"

if ($confirm -ne "yes") {
    Print-Info "Deployment cancelled."
    exit 0
}

Write-Host ""
Write-Host "Step 7: Deploying infrastructure..." -ForegroundColor Cyan
terraform apply -auto-approve
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Print-Success "Deployment complete"

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deployment Information" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
terraform output

Write-Host ""
Write-Host "Next steps:"
Write-Host "1. Wait 10-15 minutes for startup scripts and model downloads."
Write-Host "2. Test the API with: terraform output test_api_command"
Write-Host "3. SSH through IAP using: terraform output ssh_commands"
Write-Host "4. Destroy resources when done with: terraform destroy"

Print-Success "Deployment script completed"
