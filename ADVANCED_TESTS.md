# Advanced Test Scenarios for Judges

This document provides comprehensive test scenarios to validate the distributed inference system's architecture, security, and functionality.

---

## 1. Network Isolation Tests

### Test 1.1: Verify Engine VM is NOT Publicly Accessible
**Purpose:** Confirm engine VM has no public IP and cannot be reached from internet

**Test Command:**
```bash
# Try to connect to engine VM directly (should FAIL)
curl -v --connect-timeout 5 http://10.0.1.6:49134
curl -v --connect-timeout 5 http://10.0.1.6:3111
```

**Expected Result:** Connection timeout or "No route to host"

**Why it matters:** Proves the engine is truly private and not exposed to internet

---

### Test 1.2: Verify Inference Worker is NOT Publicly Accessible
**Purpose:** Confirm inference worker has no public IP

**Test Command:**
```bash
# Try to connect to inference worker directly (should FAIL)
curl -v --connect-timeout 5 http://10.0.1.11:8000
```

**Expected Result:** Connection timeout or "No route to host"

**Why it matters:** Proves the inference worker is isolated in private subnet

---

### Test 1.3: Verify Only Caller VM Port 3111 is Public
**Purpose:** Confirm only the API endpoint is exposed

**Test Commands:**
```bash
# This should WORK (API endpoint)
curl -v http://35.255.253.124:3111/v1/chat/completions

# These should FAIL (other ports)
curl -v --connect-timeout 5 http://35.255.253.124:22
curl -v --connect-timeout 5 http://35.255.253.124:49134
curl -v --connect-timeout 5 http://35.255.253.124:8080
```

**Expected Result:** 
- Port 3111: Works (API responds)
- Other ports: Connection refused/timeout

**Why it matters:** Proves minimal attack surface - only necessary port exposed

---

## 2. API Functionality Tests

### Test 2.1: Basic Inference Request
**Purpose:** Verify end-to-end inference works

**Test Command:**
```bash
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "What is 2+2?"}]}'
```

**Expected Response:**
```json
{
  "result": {
    "text": "<model output>",
    "success": "You've connected two workers..."
  }
}
```

---

### Test 2.2: Different Prompts
**Purpose:** Verify model handles various inputs

**Test Commands:**
```bash
# Math question
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Explain photosynthesis"}]}'

# Coding question
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Write a Python hello world"}]}'

# Creative question
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Tell me a joke"}]}'
```

**Expected Result:** Each returns valid JSON with `result.text` and `result.success`

---

### Test 2.3: Malformed Request Handling
**Purpose:** Verify API handles errors gracefully

**Test Commands:**
```bash
# Missing messages field
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{}'

# Invalid JSON
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d 'invalid json'

# Empty messages array
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": []}'
```

**Expected Result:** Should handle gracefully (not crash), return error or default response

---

### Test 2.4: Concurrent Requests
**Purpose:** Verify system handles multiple simultaneous requests

**Test Command (Linux/Mac):**
```bash
# Send 5 concurrent requests
for i in {1..5}; do
  curl -X POST http://35.255.253.124:3111/v1/chat/completions \
    -H 'Content-Type: application/json' \
    -d "{\"messages\": [{\"role\": \"user\", \"content\": \"Request $i\"}]}" &
done
wait
```

**Test Command (PowerShell):**
```powershell
1..5 | ForEach-Object -Parallel {
  Invoke-RestMethod -Uri "http://35.255.253.124:3111/v1/chat/completions" `
    -Method POST -ContentType "application/json" `
    -Body "{`"messages`": [{`"role`": `"user`", `"content`": `"Request $_`"}]}"
}
```

**Expected Result:** All 5 requests complete successfully

---

## 3. Infrastructure Verification Tests

### Test 3.1: Check GCP Resources via gcloud
**Purpose:** Verify infrastructure matches documentation

**Test Commands:**
```bash
# Set project
gcloud config set project project-e0150de5-727d-4e62-8c9

# List VMs
gcloud compute instances list --filter="name~iii-*"

# Check VPC
gcloud compute networks describe iii-vpc

# Check subnet
gcloud compute networks subnets describe iii-private-subnet --region=us-central1

# Check firewall rules
gcloud compute firewall-rules list --filter="name~iii-*"

# Check NAT configuration
gcloud compute routers nats list --router=iii-router --region=us-central1
```

**Expected Results:**
- 3 VMs running (iii-engine, iii-inference-worker, iii-caller-worker)
- VPC named iii-vpc exists
- Subnet 10.0.1.0/24 exists
- 3 firewall rules (internal, IAP SSH, HTTP API)
- NAT configured for private VMs

---

### Test 3.2: SSH Access via IAP
**Purpose:** Verify SSH access works through IAP (not direct)

**Test Commands:**
```bash
# SSH to engine (private VM)
gcloud compute ssh ubuntu@iii-engine --zone=us-central1-a --tunnel-through-iap

# SSH to inference worker (private VM)
gcloud compute ssh ubuntu@iii-inference-worker --zone=us-central1-a --tunnel-through-iap

# SSH to caller worker (public VM)
gcloud compute ssh ubuntu@iii-caller-worker --zone=us-central1-a --tunnel-through-iap
```

**Expected Result:** All SSH connections work via IAP tunnel

---

### Test 3.3: Check Services Status (via SSH)
**Purpose:** Verify all services are running correctly

**Commands to run after SSH:**

**On Engine VM:**
```bash
# Check iii engine service
sudo systemctl status iii-engine.service

# Check engine logs
sudo journalctl -u iii-engine.service --no-pager -n 50

# Verify engine is listening
sudo netstat -tlnp | grep 49134
sudo netstat -tlnp | grep 3111
```

**On Inference Worker VM:**
```bash
# Check inference worker service
sudo systemctl status inference-worker.service

# Check worker logs
sudo journalctl -u inference-worker.service --no-pager -n 50

# Verify model is loaded
ls -lh ~/.cache/huggingface/hub/

# Check Python process
ps aux | grep inference_worker.py
```

**On Caller Worker VM:**
```bash
# Check caller worker service
sudo systemctl status caller-worker.service

# Check nginx service
sudo systemctl status nginx

# Check worker logs
sudo journalctl -u caller-worker.service --no-pager -n 50

# Check nginx logs
sudo tail -n 50 /var/log/nginx/access.log
sudo tail -n 50 /var/log/nginx/error.log

# Verify nginx is proxying correctly
curl -v http://localhost:3111/v1/chat/completions
```

**Expected Results:** All services active and running

---

## 4. RPC Communication Tests

### Test 4.1: Verify WebSocket Connections
**Purpose:** Confirm workers are connected to engine via WebSocket

**Commands (SSH to Engine VM):**
```bash
# Check WebSocket connections on port 49134
sudo netstat -tnp | grep 49134

# Should show connections from:
# - 10.0.1.11 (inference worker)
# - 10.0.1.12 (caller worker)
```

**Expected Result:** 2+ established connections from worker IPs

---

### Test 4.2: Test Internal Network Connectivity
**Purpose:** Verify private subnet communication works

**Commands (SSH to Caller Worker VM):**
```bash
# Ping engine VM
ping -c 3 10.0.1.6

# Ping inference worker VM
ping -c 3 10.0.1.11

# Test WebSocket connection to engine
nc -zv 10.0.1.6 49134

# Test HTTP connection to engine
curl -v http://10.0.1.6:3111
```

**Expected Result:** All connections work within private subnet

---

## 5. Resilience Tests

### Test 5.1: Service Restart Test
**Purpose:** Verify services recover from restart

**Commands (SSH to respective VMs):**
```bash
# Restart inference worker
sudo systemctl restart inference-worker.service
sleep 10
sudo systemctl status inference-worker.service

# Test API still works
curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Test after restart"}]}'
```

**Expected Result:** Service restarts successfully, API continues working

---

### Test 5.2: Load Test (Optional)
**Purpose:** Test system under sustained load

**Test Command (using Apache Bench if available):**
```bash
# Send 100 requests with concurrency of 10
ab -n 100 -c 10 -p request.json -T 'application/json' \
  http://35.255.253.124:3111/v1/chat/completions
```

**request.json:**
```json
{"messages": [{"role": "user", "content": "Load test"}]}
```

**Expected Result:** System handles load without crashing

---

## 6. Security Tests

### Test 6.1: Firewall Rule Verification
**Purpose:** Confirm firewall rules are correctly applied

**Test Commands:**
```bash
# Check firewall rules
gcloud compute firewall-rules describe iii-allow-http-api
gcloud compute firewall-rules describe iii-allow-internal
gcloud compute firewall-rules describe iii-allow-iap-ssh

# Verify target tags
gcloud compute instances describe iii-caller-worker --zone=us-central1-a --format="value(tags.items)"
gcloud compute instances describe iii-engine --zone=us-central1-a --format="value(tags.items)"
```

**Expected Results:**
- HTTP API rule only targets iii-api tag (caller VM)
- Internal rule allows 10.0.1.0/24
- IAP SSH rule allows 35.235.240.0/20

---

### Test 6.2: Attempt Direct Engine Access (Should Fail)
**Purpose:** Prove engine cannot be accessed directly

**Test Commands:**
```bash
# Try to access engine WebSocket directly (should fail)
wscat -c ws://10.0.1.6:49134

# Try to access engine HTTP directly (should fail)
curl http://10.0.1.6:3111
```

**Expected Result:** Connection fails (not routable from internet)

---

## 7. Terraform Reproducibility Tests

### Test 7.1: Terraform Plan (No Changes)
**Purpose:** Verify infrastructure matches code

**Test Commands:**
```bash
cd terraform
terraform plan
```

**Expected Result:** "No changes. Your infrastructure matches the configuration."

---

### Test 7.2: Terraform State Validation
**Purpose:** Verify state file is consistent

**Test Commands:**
```bash
cd terraform
terraform validate
terraform show
```

**Expected Result:** Configuration is valid, state shows all resources

---

### Test 7.3: Destroy and Recreate (Ultimate Test)
**Purpose:** Prove deployment is fully reproducible

**Test Commands:**
```bash
cd terraform

# Destroy everything
terraform destroy -auto-approve

# Wait a few minutes for cleanup

# Recreate everything
terraform apply -auto-approve

# Wait 15-20 minutes for startup scripts

# Test API
curl -X POST http://<NEW_IP>:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Test after recreate"}]}'
```

**Expected Result:** System rebuilds and works identically

---

## 8. Documentation Tests

### Test 8.1: Follow README Instructions
**Purpose:** Verify documentation is accurate

**Test:** Follow the README.md step-by-step in a fresh environment

**Expected Result:** Deployment succeeds following only the documentation

---

### Test 8.2: Verify Architecture Diagram Accuracy
**Purpose:** Confirm diagram matches actual deployment

**Test:** Compare docs/ARCHITECTURE.md with actual infrastructure

**Expected Result:** Diagram accurately represents deployed system

---

## 9. Performance Benchmarks

### Test 9.1: Response Time Measurement
**Purpose:** Measure API response times

**Test Command:**
```bash
# Measure response time
time curl -X POST http://35.255.253.124:3111/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"messages": [{"role": "user", "content": "Quick test"}]}'
```

**Expected Result:** Response in 2-10 seconds (CPU inference)

---

### Test 9.2: Throughput Test
**Purpose:** Measure requests per second

**Test Command:**
```bash
# Send 50 sequential requests and measure total time
time for i in {1..50}; do
  curl -s -X POST http://35.255.253.124:3111/v1/chat/completions \
    -H 'Content-Type: application/json' \
    -d '{"messages": [{"role": "user", "content": "Test '$i'"}]}' > /dev/null
done
```

**Expected Result:** System handles all requests successfully

---

## 10. Cost Verification

### Test 10.1: Check Resource Costs
**Purpose:** Verify deployment stays within free tier

**Test Commands:**
```bash
# Check VM machine types
gcloud compute instances list --format="table(name,machineType,zone)"

# Verify no GPU instances
gcloud compute instances list --format="value(guestAccelerators)"
```

**Expected Results:**
- e2-medium for engine and caller
- e2-standard-4 for inference worker
- No GPU instances (stays in free tier)

---

## Summary: Judge's Quick Test Checklist

**5-Minute Quick Test:**
1. ✅ Test API endpoint works
2. ✅ Verify engine VM has no public IP
3. ✅ Verify inference worker has no public IP
4. ✅ Check firewall rules via gcloud
5. ✅ SSH to one VM via IAP

**15-Minute Thorough Test:**
1. All quick tests above
2. ✅ SSH to all 3 VMs and check service status
3. ✅ Test concurrent requests
4. ✅ Verify WebSocket connections
5. ✅ Run terraform plan (no changes)
6. ✅ Test malformed requests

**30-Minute Complete Test:**
1. All thorough tests above
2. ✅ Restart services and verify recovery
3. ✅ Test different prompts
4. ✅ Verify all firewall rules
5. ✅ Check logs on all VMs
6. ✅ Performance benchmarks

---

## Expected Test Results Summary

| Test Category | Expected Pass Rate |
|---------------|-------------------|
| Network Isolation | 100% |
| API Functionality | 100% |
| Infrastructure | 100% |
| RPC Communication | 100% |
| Security | 100% |
| Reproducibility | 100% |
| Documentation | 100% |

**All tests should pass to demonstrate a production-ready distributed inference system.**
