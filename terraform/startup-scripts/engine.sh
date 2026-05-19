#!/bin/bash
set -e

# Log everything
exec > >(tee -a /var/log/startup-script.log)
exec 2>&1

echo "=========================================="
echo "Starting iii Engine Setup"
echo "=========================================="

# Update system
echo "Updating system packages..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

# Install required packages
echo "Installing required packages..."
apt-get install -y ca-certificates curl wget git build-essential

# Install iii engine
echo "Installing iii engine..."
export HOME=/root
curl -fsSL https://install.iii.dev/iii/main/install.sh | sh

# Add iii to PATH for all users
echo 'export PATH="/root/.local/bin:$PATH"' >> /etc/profile.d/iii.sh
export PATH="/root/.local/bin:$PATH"

# Verify installation
echo "Verifying iii installation..."
/root/.local/bin/iii --version || echo "iii not found in expected location"

# Create project directory
echo "Creating project directory..."
mkdir -p /opt/iii-project
cd /opt/iii-project

# Clone the quickstart project
echo "Cloning quickstart project..."
git clone https://github.com/Alchemyst-ai/hiring.git
cp -r hiring/may-2026/devops/quickstart/* /opt/iii-project/
rm -rf hiring

# Create config.yaml for distributed setup
echo "Creating config.yaml..."
cat > /opt/iii-project/config.yaml << 'EOF'
workers:
  - name: iii-observability
    config:
      enabled: true
      service_name: iii
      exporter: memory
      memory_max_spans: 10000
      metrics_enabled: true
      metrics_exporter: memory
      logs_enabled: true
      logs_exporter: memory
      logs_console_output: true
      sampling_ratio: 1.0

  - name: iii-queue
    config:
      adapter:
        name: builtin

  - name: iii-state
    config:
      adapter:
        name: kv
        config:
          store_method: file_based
          file_path: /opt/iii-project/data/state_store.db

  - name: iii-http
    config:
      port: 3111
      host: 0.0.0.0
      default_timeout: 300000
      concurrency_request_limit: 1024
      cors:
        allowed_origins:
        - '*'
        allowed_methods:
        - GET
        - POST
        - PUT
        - DELETE
        - OPTIONS
EOF

# Create data directory
mkdir -p /opt/iii-project/data

# Create systemd service
echo "Creating systemd service..."
cat > /etc/systemd/system/iii-engine.service << 'EOF'
[Unit]
Description=iii Engine
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/iii-project
Environment="PATH=/root/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
ExecStart=/root/.local/bin/iii --config /opt/iii-project/config.yaml
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and start service
echo "Starting iii engine service..."
systemctl daemon-reload
systemctl enable iii-engine.service
systemctl start iii-engine.service

# Wait for engine to start
echo "Waiting for engine to start..."
sleep 10

# Check service status
systemctl status iii-engine.service --no-pager || true

echo "=========================================="
echo "iii Engine Setup Complete!"
echo "=========================================="
echo "Engine is running on ws://$(hostname -I | awk '{print $1}'):49134"
echo "HTTP API available on port 3111"
