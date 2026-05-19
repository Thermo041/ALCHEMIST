#!/bin/bash

set -euo pipefail

echo "=========================================="
echo "iii Distributed Inference System"
echo "Quick Deployment Script"
echo "=========================================="
echo ""

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_success() {
    echo -e "${GREEN}OK: $1${NC}"
}

print_error() {
    echo -e "${RED}ERROR: $1${NC}"
}

print_info() {
    echo -e "${YELLOW}INFO: $1${NC}"
}

if [ ! -f "main.tf" ]; then
    print_error "Please run this script from the terraform directory."
    exit 1
fi

if [ ! -f "terraform.tfvars" ]; then
    print_error "terraform.tfvars not found. Copy terraform.tfvars.example and fill in project_id and ssh_public_key first."
    exit 1
fi

echo "Step 1: Checking prerequisites..."

if ! command -v gcloud >/dev/null 2>&1; then
    print_error "gcloud CLI not found."
    exit 1
fi
print_success "gcloud CLI found"

if ! command -v terraform >/dev/null 2>&1; then
    print_error "Terraform not found."
    exit 1
fi
print_success "Terraform found"

echo ""
echo "Step 2: Checking GCP authentication..."

if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" >/dev/null 2>&1; then
    print_error "Not authenticated with GCP. Run: gcloud auth login"
    exit 1
fi
print_success "GCP authentication verified"

PROJECT_ID=$(gcloud config get-value project 2>/dev/null || true)
if [ -z "$PROJECT_ID" ]; then
    print_error "No GCP project set. Run: gcloud config set project YOUR_PROJECT_ID"
    exit 1
fi
print_success "Using GCP project: $PROJECT_ID"

echo ""
echo "Step 3: Enabling required GCP APIs..."

print_info "Enabling Compute Engine API..."
gcloud services enable compute.googleapis.com --quiet

print_success "Required APIs enabled"

echo ""
echo "Step 4: Initializing Terraform..."
terraform init
print_success "Terraform initialized"

echo ""
echo "Step 5: Validating Terraform configuration..."
terraform validate
print_success "Configuration is valid"

echo ""
echo "Step 6: Generating deployment plan..."
terraform plan

echo ""
print_info "Review the plan above carefully."
read -r -p "Do you want to proceed with deployment? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    print_info "Deployment cancelled."
    exit 0
fi

echo ""
echo "Step 7: Deploying infrastructure..."
terraform apply -auto-approve
print_success "Deployment complete"

echo ""
echo "=========================================="
echo "Deployment Information"
echo "=========================================="
terraform output

echo ""
echo "Next steps:"
echo "1. Wait 10-15 minutes for startup scripts and model downloads."
echo "2. Test the API with: terraform output test_api_command"
echo "3. SSH through IAP using: terraform output ssh_commands"
echo "4. Destroy resources when done with: terraform destroy"

print_success "Deployment script completed"
