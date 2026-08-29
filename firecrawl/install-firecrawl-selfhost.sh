#!/usr/bin/env bash
# install-firecrawl-selfhost.sh
# One-shot self-host Firecrawl v2.11.0 with all dependencies on this VPS.
# WARNING: takes 15-25 minutes (builds from source) and uses ~2 GB RAM + ~6 GB disk.
#
# Usage:
#   /root/projects/research/website-to-api/firecrawl/install-firecrawl-selfhost.sh
#
# After install:
#   API:  http://127.0.0.1:3002  (Tailscale: https://vps.tail9ec012.ts.net:3002)
#   UI:   http://127.0.0.1:3003
#
# Idempotent: re-running stops existing services and rebuilds.

set -euo pipefail
cd "$(dirname "$0")"

echo "=== Firecrawl self-host installer ==="
echo
echo "Required: docker, ~6 GB free disk, ~2 GB free RAM"
echo "Build time: 15-25 minutes"
echo "Ports used: 3002 (API), 3003 (UI), 5432 (postgres), 6379 (redis), 5672 (rabbitmq), 5984 (foundationdb)"
echo
read -rp "Continue? [y/N] " ans
[[ "$ans" =~ ^[Yy]$ ]] || { echo "aborted"; exit 1; }

# 1. Stop and remove any existing firecrawl compose
if docker compose ls --format json 2>/dev/null | python3 -c "import json,sys;print(json.load(sys.stdin).get('Name',''))" 2>/dev/null | grep -qi firecrawl; then
  echo "stopping existing firecrawl stack..."
  docker compose down -v || true
fi

# 2. Generate a strong random secret
SECRET=$(python3 -c 'import secrets;print(secrets.token_urlsafe(48))')

# 3. Write the .env file
cat > .env <<EOF
# Firecrawl v2.11.0 self-host config — generated $(date -u +%FT%TZ)
PORT=3002
HOST=127.0.0.1

# Required Postgres (we run our own container)
POSTGRES_HOST=nuq-postgres
POSTGRES_PORT=5432
POSTGRES_DB=postgres
POSTGRES_USER=postgres
POSTGRES_PASSWORD=firecrawl_$(python3 -c 'import secrets;print(secrets.token_hex(12))')

# Required Redis
REDIS_URL=redis://redis:6379
REDIS_RATE_LIMIT_URL=redis://redis:6379

# Required RabbitMQ
RABBITMQ_URL=amqp://guest:guest@rabbitmq:5672

# Required Playwright
PLAYWRIGHT_MICROSERVICE_URL=http://playwright-service:3000/scrape

# Required FoundationDB (NUQ queue)
NUQ_BACKEND=fdb
FDB_CLUSTER_FILE=/var/fdb/fdb.cluster

# Auth
USE_DB_AUTHENTICATION=false
BULL_AUTH_KEY=${SECRET}

# Performance
NUM_WORKERS_PER_QUEUE=8
CRAWL_CONCURRENT_REQUESTS=10
MAX_CONCURRENT_JOBS=5
BROWSER_POOL_SIZE=5

# Logging
LOGGING_LEVEL=info
EOF

# 4. Patch docker-compose to bind only to localhost + change ports away from 3002
python3 - <<'PY'
import re
src = open('docker-compose.yaml').read()
# same-var port pattern
out = re.sub(r'-\s*"(\$\{([A-Z_0-9]+)(?::-([0-9]+))?\}):\1"',
             lambda m: f'- "127.0.0.1:{m.group(1)}:{m.group(1)}"', src)
# different-var port pattern
out = re.sub(r'-\s*"(\$\{([A-Z_0-9]+)(?::-([0-9]+))?\}):(\$\{[A-Z_0-9]+(?:::[0-9]+)?\})"',
             lambda m: f'- "127.0.0.1:{m.group(1)}:{m.group(4)}"', out)
# rewrite API port to 3002 (we keep it)
# rewrite UI port to 3003
out = out.replace('"3003:3003"', '"127.0.0.1:3003:3003"').replace('"3002:3002"', '"127.0.0.1:3002:3002"')
open('docker-compose.yaml', 'w').write(out)
print('compose patched')
PY

# 5. Build images (this is the long part)
echo
echo "=== Building Firecrawl images (this will take 15-25 minutes) ==="
docker compose build --no-cache api playwright-service nuq-postgres 2>&1 | tail -20

# 6. Start the stack
echo
echo "=== Starting services ==="
docker compose up -d

# 7. Wait for API to be healthy
echo
echo "=== Waiting for API to be ready ==="
for i in $(seq 1 60); do
  if curl -sS -o /dev/null -w '%{http_code}' --max-time 5 http://127.0.0.1:3002/health 2>/dev/null | grep -q 200; then
    echo "API healthy after ${i}x5s"
    break
  fi
  sleep 5
done

echo
echo "=== Done ==="
echo "API:  http://127.0.0.1:3002  (Tailscale: https://vps.tail9ec012.ts.net:3002)"
echo "UI:   http://127.0.0.1:3003  (Tailscale: https://vps.tail9ec012.ts.net:3003)"
echo
echo "Get an API key from the UI, then set in /root/.hermes/.env as FIRECRAWL_API_KEY"
echo "Or use firecrawl-py SDK:   from firecrawl import Firecrawl; Firecrawl(api_key='fc-...')"
