# kong-shield

Kong OSS declarative configuration and custom `shield-check` Lua plugin for the UPI fraud detection system.

## Contents

```
kong.yml                          — DB-less declarative config (routes + services + plugin)
plugins/
  shield-check/
    handler.lua                   — access phase plugin: calls Shield, routes on decision
    schema.lua                    — plugin config schema
```

## What the plugin does

On every request to `/upi/pay` or `/upi/register`:

1. Extracts fraud signals from headers (`x-user-id`, `x-device-id`, `x-amount`, `x-receiver-vpa`, etc.)
2. POSTs to Shield at `http://host.docker.internal:8082/check`
3. Routes based on decision:
   - `BLOCK`  → returns `403` to caller, request never reaches upstream
   - `REVIEW` → returns `202` to caller, request never reaches upstream
   - `ALLOW`  → sets `X-Risk-Score` header, forwards to mock upstream

## Starting Kong

> **Kong OSS Homebrew tap was disabled in 2023.** Run Kong via Docker instead.

```bash
docker run -d --name kong \
  -p 8000:8000 -p 8001:8001 \
  --add-host=host.docker.internal:192.168.64.1 \
  -e KONG_DATABASE=off \
  -e KONG_DECLARATIVE_CONFIG=/etc/kong/kong.yml \
  -e KONG_PLUGINS=bundled,shield-check \
  -v $(pwd)/kong.yml:/etc/kong/kong.yml \
  -v $(pwd)/plugins/shield-check:/usr/local/share/lua/5.1/kong/plugins/shield-check \
  kong:3.9
```

> **Note on `192.168.64.1`:** This is the Mac's Docker Desktop bridge interface. Find yours with `ifconfig | grep "192.168.6"` and replace the IP if different.

**Flag explanations:**

| Flag | Purpose |
|------|---------|
| `--add-host=host.docker.internal:192.168.64.1` | Maps `host.docker.internal` to the Mac's Docker bridge IP so Kong can reach Shield and mock services on the host |
| `KONG_DATABASE=off` | DB-less mode — config loaded from `kong.yml` file, no database needed |
| `KONG_DECLARATIVE_CONFIG` | Path to `kong.yml` inside the container |
| `KONG_PLUGINS=bundled,shield-check` | Load built-in plugins + our custom plugin |
| `-v .../plugins/shield-check:/usr/local/share/lua/5.1/kong/plugins/shield-check` | Mounts the Lua plugin into Kong's built-in plugin directory so it's discoverable |

## Stopping Kong

```bash
docker rm -f kong
```

## Part of

See [shield](https://github.com/krishnaMohan2501/shield) for full local setup instructions.
