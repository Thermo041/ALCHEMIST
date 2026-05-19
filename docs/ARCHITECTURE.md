# Architecture

## Components

| Component | Network | Role |
| --- | --- | --- |
| `iii-engine` | Private IP only | Runs iii engine on `49134`, plus `iii-http`, `iii-state`, and `iii-queue`. |
| `iii-inference-worker` | Private IP only | Runs the Python worker and the `gemma-3-270m` model. |
| `iii-caller-worker` | Public IP + private IP | Runs the TypeScript worker and Nginx API gateway on `3111`. |

## Network Flow

```
Client
  |
  | public tcp/3111
  v
iii-caller-worker (Nginx)
  |
  | private tcp/3111
  v
iii-engine (iii-http)
  |
  | iii RPC over WebSocket tcp/49134
  v
iii-caller-worker (http::run_inference_over_http)
  |
  | iii RPC over WebSocket tcp/49134
  v
iii-inference-worker (inference::run_inference)
```

The public endpoint is the caller VM, but the iii HTTP trigger provider stays on the private engine VM. Nginx bridges the public API into the private subnet without exposing the engine directly.

## Firewall Model

- Internet to caller VM: allow `tcp/3111`.
- Internet to engine VM: blocked.
- Internet to inference VM: blocked.
- SSH: allow `tcp/22` only from Google IAP range `35.235.240.0/20`.
- Internal subnet traffic: allow `10.0.1.0/24` so workers can connect to the engine.

## Why This Layout

The assignment asks for workers on separate VMs, private worker communication, one public JSON API, and reproducibility. This topology keeps the RPC mesh private while still exposing the quickstart HTTP trigger through a small gateway VM.
