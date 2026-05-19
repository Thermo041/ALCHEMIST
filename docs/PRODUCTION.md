# Production Hardening And Scaling

## Hardening

- Add authentication to the public API, such as API keys, OAuth, or signed requests.
- Terminate TLS in front of the caller/API VM using a managed load balancer or reverse proxy certificate.
- Restrict firewall rules to exact ports and service tags instead of broad internal access.
- Replace VM-wide `cloud-platform` scopes with least-privilege service accounts.
- Store secrets in Secret Manager, not startup scripts or Terraform variables.
- Add Cloud Armor, rate limits, and request-size limits for the public API.
- Enable Cloud Logging, uptime checks, and alerts for service health, high CPU, high memory, and HTTP error rates.
- Pin iii, Node, Python, and model artifact versions for repeatable deploys.
- Add health endpoints and a managed instance group for the caller/API tier.

## Scaling A 100x Larger Model

A 100x larger model changes the bottleneck from orchestration to inference. I would keep the API and iii engine small, then redesign the inference tier:

- Use GPU instances or managed GPU serving instead of CPU-only `e2-standard-4`.
- Store model weights in GCS or a model registry so workers do not depend on live Hugging Face downloads during boot.
- Use quantization, tensor parallelism, and a serving engine such as vLLM or TGI.
- Add multiple inference workers behind a private load-balancing layer.
- Batch requests to improve GPU utilization.
- Cache repeated prompts or deterministic system prompts where product behavior allows it.
- Use autoscaling and spot/preemptible workers for cost control, with at least one stable baseline worker for availability.

## Follow-Up Architecture

```
Internet
  |
  v
External HTTPS Load Balancer
  |
  v
Caller/API managed instance group
  |
  v
Private iii engine tier
  |
  v
GPU inference worker pool
  |
  v
Model storage + cache
```

This preserves the same RPC programming model while letting the expensive inference tier scale independently.
