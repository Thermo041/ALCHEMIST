# DevOps Internship Assignment - Distributed Inference

This repository deploys the Alchemyst `quickstart` inference mesh on Google Cloud with Terraform. The deployment runs the iii engine, the Python inference worker, and the TypeScript caller worker on separate Compute Engine VMs. Only the caller/API VM has a public endpoint; the engine and inference worker stay on private addresses inside the VPC.

## Architecture

```
Internet
   |
   | POST /v1/chat/completions
   v
+-------------------------------+
| caller/api-vm                 |
| public IP, Nginx :3111        |
| TypeScript caller-worker      |
+---------------+---------------+
                |
                | private HTTP proxy to iii-http
                | private WebSocket to iii engine
                v
+-------------------------------+
| engine-vm                     |
| private IP only               |
| iii engine :49134             |
| iii-http :3111                |
| iii-state, iii-queue          |
+---------------+---------------+
                |
                | RPC routed by iii over the private subnet
                v
+-------------------------------+
| inference-worker-vm           |
| private IP only               |
| Python worker                 |
| gemma-3-270m GGUF model       |
+-------------------------------+
```

Network:

```
VPC: iii-vpc
Subnet: 10.0.1.0/24

Public ingress:
- tcp/3111 -> caller/api-vm only
- tcp/22 -> all VMs through Google IAP only

Private traffic:
- VMs can talk to each other inside 10.0.1.0/24
- private VMs use Cloud NAT for package and model downloads
```

Request flow:

1. The client sends JSON to the public caller/API VM on port `3111`.
2. Nginx forwards the request to `iii-http` on the private engine VM.
3. `iii-http` invokes `http::run_inference_over_http` on `caller-worker`.
4. `caller-worker` invokes `inference::run_inference`.
5. `inference-worker` runs the model and returns JSON through the same iii RPC path.

## Prerequisites

- Google Cloud project with billing enabled
- `gcloud` CLI
- Terraform `>= 1.9`
- An SSH public key, for example `~/.ssh/id_ed25519.pub`

Authenticate and enable Compute Engine:

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_GCP_PROJECT_ID
gcloud services enable compute.googleapis.com
```

## Deploy

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
project_id     = "YOUR_GCP_PROJECT_ID"
region         = "us-central1"
zone           = "us-central1-a"
ssh_public_key = "ssh-ed25519 AAAA... you@example.com"
subnet_cidr    = "10.0.1.0/24"
```

Apply the stack:

```bash
terraform init
terraform plan
terraform apply
```

Startup scripts usually take another 10-15 minutes after VM creation because the inference VM downloads Python packages and the Gemma GGUF model.

## Test The API

Get the endpoint:

```bash
terraform output -raw api_endpoint
```

Send a request:

```bash
curl -X POST "$(terraform output -raw api_endpoint)" \
  -H "Content-Type: application/json" \
  -d '{"messages":[{"role":"user","content":"What is 2+2?"}]}'
```

Sample response shape:

```json
{
  "result": {
    "text": "2 + 2 = 4.",
    "success": "You've connected two workers and they're interoperating seamlessly, now let's add a few more workers to expand this project's functionality."
  }
}
```

The exact `text` value depends on the model output.

## Operations

Useful SSH commands are emitted by Terraform:

```bash
terraform output ssh_commands
```

Check services:

```bash
sudo systemctl status iii-engine.service
sudo systemctl status inference-worker.service
sudo systemctl status caller-worker.service
sudo systemctl status nginx
```

View logs:

```bash
sudo journalctl -u iii-engine.service -f
sudo journalctl -u inference-worker.service -f
sudo journalctl -u caller-worker.service -f
sudo tail -f /var/log/startup-script.log
```

Destroy everything when finished:

```bash
terraform destroy
```

## Production Notes

Before production I would add authentication on the public API, TLS termination, rate limits, Cloud Armor, Secret Manager for sensitive values, least-privilege service accounts, structured logs, alerting, and health checks. I would also avoid broad internal firewall access and replace it with explicit engine/caller/inference rules once the ports are stable.

For a model 100x larger, I would move inference to GPU instances, store model artifacts in GCS or a model registry, use quantization and vLLM/TGI-style serving, add request batching, cache repeated prompts, and scale inference workers horizontally behind a private load-balancing layer. The API/caller tier could stay small; the cost and scaling pressure would move almost entirely to the inference tier.

## Repository Layout

```
terraform/
  main.tf
  variables.tf
  network.tf
  compute.tf
  outputs.tf
  startup-scripts/
    engine.sh
    inference-worker.sh
    caller-worker.sh
docs/
  ARCHITECTURE.md
  DEPLOYMENT.md
  PRODUCTION.md
```
