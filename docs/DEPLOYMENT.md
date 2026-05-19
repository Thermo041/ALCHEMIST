# Deployment

## 1. Prepare GCP

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_GCP_PROJECT_ID
gcloud services enable compute.googleapis.com
```

Terraform uses Application Default Credentials, so `gcloud auth application-default login` is required.

## 2. Configure Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your project ID and SSH public key:

```hcl
project_id     = "YOUR_GCP_PROJECT_ID"
region         = "us-central1"
zone           = "us-central1-a"
ssh_public_key = "ssh-ed25519 AAAA... you@example.com"
subnet_cidr    = "10.0.1.0/24"
```

## 3. Create Infrastructure

```bash
terraform init
terraform plan
terraform apply
```

After Terraform finishes, wait for startup scripts to complete. The inference worker is the slowest because it installs Python packages and downloads model files.

## 4. Verify

```bash
terraform output
terraform output -raw api_endpoint
terraform output ssh_commands
```

Run the emitted `test_api_command`, or:

```bash
curl -X POST "$(terraform output -raw api_endpoint)" \
  -H "Content-Type: application/json" \
  -d '{"messages":[{"role":"user","content":"Write a one sentence summary of RPC."}]}'
```

## 5. Debug

SSH through IAP using the commands from `terraform output ssh_commands`.

Engine:

```bash
sudo systemctl status iii-engine.service
sudo journalctl -u iii-engine.service -f
```

Inference worker:

```bash
sudo systemctl status inference-worker.service
sudo journalctl -u inference-worker.service -f
```

Caller/API VM:

```bash
sudo systemctl status caller-worker.service
sudo systemctl status nginx
sudo journalctl -u caller-worker.service -f
sudo tail -f /var/log/nginx/access.log
```

Startup script logs:

```bash
sudo tail -f /var/log/startup-script.log
```

## 6. Destroy

```bash
terraform destroy
```
