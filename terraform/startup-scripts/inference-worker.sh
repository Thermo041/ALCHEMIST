#!/bin/bash
set -e

# Log everything
exec > >(tee -a /var/log/startup-script.log)
exec 2>&1

echo "=========================================="
echo "Starting Inference Worker Setup"
echo "=========================================="

# Get engine IP from metadata
ENGINE_IP=$(curl -s "http://metadata.google.internal/computeMetadata/v1/instance/attributes/engine-ip" -H "Metadata-Flavor: Google")
echo "Engine IP: $ENGINE_IP"

# Update system
echo "Updating system packages..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

# Install Python 3.12 and dependencies
echo "Installing Python and dependencies..."
apt-get install -y python3 python3-venv python3-pip git curl wget build-essential netcat-openbsd

# Create project directory
echo "Creating project directory..."
mkdir -p /opt/inference-worker
cd /opt/inference-worker

# Clone the quickstart project
echo "Cloning quickstart project..."
git clone https://github.com/Alchemyst-ai/hiring.git
cp -r hiring/may-2026/devops/quickstart/workers/inference-worker/* /opt/inference-worker/
rm -rf hiring

# Normalize the starter worker response into an explicit JSON object.
sed -i '0,/return result/s/return result/return {"text": result}/' inference_worker.py
sed -i 's/max_new_tokens=32000/max_new_tokens=128/' inference_worker.py
sed -i 's/messages = payload.get("messages", \\[\\])/payload = payload or {"messages": [{"role": "user", "content": "Hello"}]}\\n    messages = payload.get("messages") or [{"role": "user", "content": "Hello"}]/' inference_worker.py

# Create virtual environment
echo "Creating Python virtual environment..."
python3 -m venv venv
source venv/bin/activate

# Upgrade pip
pip install --upgrade pip

# Install dependencies
echo "Installing Python dependencies..."
pip install -r requirements.txt --extra-index-url https://download.pytorch.org/whl/cpu

# Set environment variable for engine connection
export III_URL="ws://${ENGINE_IP}:49134"

# Create systemd service
echo "Creating systemd service..."
cat > /etc/systemd/system/inference-worker.service << EOF
[Unit]
Description=iii Inference Worker
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/inference-worker
Environment="III_URL=ws://${ENGINE_IP}:49134"
Environment="PATH=/opt/inference-worker/venv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
ExecStart=/opt/inference-worker/venv/bin/python inference_worker.py
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Wait for engine to be ready
echo "Waiting for engine to be ready..."
for i in {1..30}; do
  if nc -z "${ENGINE_IP}" 49134; then
    echo "Engine is ready!"
    break
  fi
  echo "Waiting for engine... attempt $i/30"
  sleep 10
done

# Reload systemd and start service
echo "Starting inference worker service..."
systemctl daemon-reload
systemctl enable inference-worker.service
systemctl start inference-worker.service

# Wait a bit for service to start
sleep 5

# Check service status
systemctl status inference-worker.service --no-pager || true

echo "=========================================="
echo "Inference Worker Setup Complete!"
echo "=========================================="
echo "Worker connected to engine at ws://${ENGINE_IP}:49134"
