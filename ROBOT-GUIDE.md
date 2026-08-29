# Maxun robot: Sterling Heights Rentals CL

## Status: WORKING (39 listings on first run)

| | |
|---|---|
| Robot ID | `fdbe66d9-801f-4c47-afe9-5a58f5df056c` |
| Target | Craigslist Detroit apts, "sterling heights" query |
| Schedule | Daily 8:00 AM America/Detroit |
| Last run | success — 39 rows (price, beds, desc, area, URL, image) |
| Owner UI | https://vps.tail9ec012.ts.net:5173 |
| Service account | mawa-bot@desimamu.com (key in ~/.secrets/maxun.env) |

## Run it manually / pull data

```bash
source /root/.secrets/maxun.env
ROBOT=fdbe66d9-801f-4c47-afe9-5a58f5df056c
# trigger a run
curl -X POST -H "x-api-key: $MAXUN_API_KEY" http://127.0.0.1:8090/api/robots/$ROBOT/runs
# list runs + data
curl -H "x-api-key: $MAXUN_API_KEY" http://127.0.0.1:8090/api/robots/$ROBOT/runs
```

## Why Craigslist (not Zillow/Realtor)

All big portals (Zillow, Realtor.com, Redfin, Apartments.com) return 403/429 to
datacenter-headless browsers. Craigslist serves real listings without bot-walls.
For portal coverage, options are: residential proxies (Maxun robot settings) or
the owner browsing OneHome manually and sharing shortlists.

## Ops notes

- Ollama (llama3.2-vision) installed on host for AI Mode robot building.
  Containers reach it via http://host.docker.internal:11434 (UFW allows docker subnets).
- The frontend bundle inside the container is patched to point at
  https://vps.tail9ec012.ts.net:8090 — if `maxun-frontend-1` is recreated, re-run:
  `docker exec maxun-frontend-1 sed -i "s|http://127.0.0.1:8090|https://vps.tail9ec012.ts.net:8090|g" /app/build/assets/index-*.js`
- First CSV harvest: sterling-heights-rentals-2026-08-29.csv
