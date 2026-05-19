#!/bin/bash
set -e

# Log everything
exec > >(tee -a /var/log/startup-script.log)
exec 2>&1

echo "=========================================="
echo "Starting Caller Worker Setup"
echo "=========================================="

# Get engine IP from metadata
ENGINE_IP=$(curl -s "http://metadata.google.internal/computeMetadata/v1/instance/attributes/engine-ip" -H "Metadata-Flavor: Google")
echo "Engine IP: $ENGINE_IP"

# Update system
echo "Updating system packages..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

# Install Node.js 20.x LTS and Nginx for the public API front door
echo "Installing Node.js 20.x..."
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs git curl wget build-essential nginx netcat-openbsd

# Verify Node.js installation
node --version
npm --version

# Create project directory
echo "Creating project directory..."
mkdir -p /opt/caller-worker
cd /opt/caller-worker

# Clone the quickstart project
echo "Cloning quickstart project..."
git clone https://github.com/Alchemyst-ai/hiring.git
cp -r hiring/may-2026/devops/quickstart/workers/caller-worker/* /opt/caller-worker/
rm -rf hiring

# Install npm dependencies
echo "Installing npm dependencies..."
npm install

# Make the HTTP handler tolerant of iii-http body shapes across clients.
cat > /opt/caller-worker/src/worker.ts << 'EOF'
import { Logger, registerWorker } from 'iii-sdk';

const iii = registerWorker(process.env.III_URL ?? 'ws://localhost:49134');
const logger = new Logger();

function normalizeBody(payload: any): Record<string, any> {
  const candidate = payload?.body ?? payload;

  if (typeof candidate === 'string') {
    try {
      return JSON.parse(candidate);
    } catch {
      return { messages: [{ role: 'user', content: candidate }] };
    }
  }

  if (candidate && typeof candidate === 'object') {
    if (Array.isArray(candidate.messages)) {
      return candidate;
    }

    if (typeof candidate.raw_body === 'string') {
      try {
        return JSON.parse(candidate.raw_body);
      } catch {
        return { messages: [{ role: 'user', content: candidate.raw_body }] };
      }
    }
  }

  return { messages: [{ role: 'user', content: 'Hello' }] };
}

iii.registerFunction(
  'inference::get_response',
  async (payload: { messages?: Record<string, any>[] } & Record<string, any>) => {
    const request = normalizeBody(payload);
    logger.info('inference::get_response called in TypeScript', request);

    const result = await iii.trigger({
      function_id: 'inference::run_inference',
      payload: request,
    });

    return {
      ...result,
      success:
        "You've connected two workers and they're interoperating seamlessly, now let's add a few more workers to expand this project's functionality.",
    };
  },
);

iii.registerFunction(
  'http::run_inference_over_http',
  async (payload: Record<string, any>) => {
    const request = normalizeBody(payload);
    const result = await iii.trigger({
      function_id: 'inference::get_response',
      payload: request,
    });

    return {
      status_code: 200,
      body: { result },
      headers: { 'Content-Type': 'application/json' },
    };
  },
);

iii.registerTrigger({
  type: 'http',
  function_id: 'http::run_inference_over_http',
  config: { api_path: '/v1/chat/completions', http_method: 'POST' },
});

logger.info('Caller worker started - listening for calls');
EOF

# Set environment variable for engine connection
export III_URL="ws://${ENGINE_IP}:49134"

# The iii-http worker runs on the private engine VM. Nginx exposes it from
# this API gateway VM so the engine stays private.
echo "Configuring Nginx API proxy..."
cat > /etc/nginx/sites-available/iii-api << EOF
server {
    listen 3111;
    server_name _;

    location / {
        proxy_pass http://${ENGINE_IP}:3111;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_connect_timeout 10s;
        proxy_send_timeout 300s;
        proxy_read_timeout 300s;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/iii-api /etc/nginx/sites-enabled/iii-api
nginx -t
systemctl enable nginx
systemctl restart nginx

# Create systemd service
echo "Creating systemd service..."
cat > /etc/systemd/system/caller-worker.service << EOF
[Unit]
Description=iii Caller Worker
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/caller-worker
Environment="III_URL=ws://${ENGINE_IP}:49134"
Environment="NODE_ENV=production"
Environment="PATH=/usr/bin:/usr/local/bin:/bin"
ExecStart=/usr/bin/npx tsx src/worker.ts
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
echo "Starting caller worker service..."
systemctl daemon-reload
systemctl enable caller-worker.service
systemctl start caller-worker.service

# Wait a bit for service to start
sleep 5

# Check service status
systemctl status caller-worker.service --no-pager || true

echo "=========================================="
echo "Caller Worker Setup Complete!"
echo "=========================================="
echo "Worker connected to engine at ws://${ENGINE_IP}:49134"
echo "HTTP API available at http://$(curl -s ifconfig.me):3111/v1/chat/completions"
