# Lingograph Sync Server

Small dependency-free sync API for a self-hosted Ubuntu server.

## Run locally

Create the local environment file. It is ignored by Git.

```sh
cd server
cp .env.example .env
```

Edit `.env`:

```dotenv
LINGOGRAPH_SYNC_TOKEN=change-this-long-random-token
LINGOGRAPH_SYNC_HOST=127.0.0.1
LINGOGRAPH_SYNC_PORT=8080
LINGOGRAPH_SYNC_DB=data/lingograph_sync.sqlite3
```

Then start the server:

```sh
python3 sync_server.py
```

The script loads `server/.env` without installing any Python packages. Existing
process environment variables take precedence over values in the file.

The iOS app expects:

```text
GET /api/sync/snapshot
PUT /api/sync/snapshot
Authorization: Bearer <token>
```

The server stores one merged JSON snapshot per token in SQLite.

## Ubuntu deployment sketch

Put the repo on the server, then run the script behind HTTPS, for example with nginx as a reverse proxy.

Example app settings:

```text
Server URL: https://sync.example.com
Sync token: the same value as LINGOGRAPH_SYNC_TOKEN
```

Use HTTPS in production. The bearer token is the account secret for this MVP server.

## Tailscale Serve example

Keep the sync server bound to localhost:

```dotenv
LINGOGRAPH_SYNC_TOKEN=use-a-long-random-token-here
LINGOGRAPH_SYNC_HOST=127.0.0.1
LINGOGRAPH_SYNC_PORT=8080
LINGOGRAPH_SYNC_DB=data/lingograph_sync.sqlite3
```

Start the API, then expose it privately to your tailnet with HTTPS:

```sh
python3 sync_server.py
sudo tailscale serve --bg --https=443 http://127.0.0.1:8080
tailscale serve status
```

The `tailscale serve` output shows the exact HTTPS URL. For example, if the
Ubuntu machine is named `lingograph-server` and the tailnet is
`example-tailnet.ts.net`, use these values in the iOS app:

```text
Server URL: https://lingograph-server.example-tailnet.ts.net
Sync token: use-a-long-random-token-here
```

The iPhone must be signed in to the same tailnet. Use Tailscale Serve, not
Tailscale Funnel, so the API remains private to the tailnet.
