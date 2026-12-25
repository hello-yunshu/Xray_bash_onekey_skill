# Overlay Cookbook

The overlay is a single JSON document owned by the user:

- Path: `/etc/idleleo/conf/xray/overlay.json`
- Read it: `idleleo --lang en xray config overlay show --json`
- Live contract: `idleleo --lang en capabilities --json` (`config.allowedKeys`, `config.forbiddenKeys`, `config.reservedPorts`, `config.reservedInboundTags`, `config.reservedOutboundTags`, `config.overlaySchemaVersion`, per-command `flags`)

The manager compiles `config.json = compile(managed core, overlay)`. The overlay can only
**add** to the managed configuration; it never edits managed inbounds, users, TLS/Reality
fields, ports or transports.

## Merge rules

| Overlay key | Rule |
|---|---|
| `dns` | Shallow merge: keys you provide replace generated values; arrays replace wholesale |
| `routing.rules` | Appended after traffic-block rules and before the managed fallback `direct` rule |
| `routing.domainStrategy` | Applied only when traffic blocking is off |
| `outbounds` | Appended after managed `direct` / `blocked` (reserved tags; may not collide) |
| `inbounds` | Appended after managed inbounds (unique tag, unreserved port, loopback default) |
| `log`, `policy`, `observatory`, `burstObservatory`, `fakedns`, `reverse`, `metrics`, `browserForwarder` | Top-level replacement / shallow merge |
| Forbidden | `api`, `stats`, `transport` (use the dedicated managed commands) |

## Apply sequence (every change)

```bash
idleleo --lang en xray config validate --file /tmp/overlay.json --json
idleleo --lang en xray config diff --file /tmp/overlay.json --json
idleleo --lang en xray config apply --file /tmp/overlay.json --dry-run --json
idleleo --lang en xray config apply --file /tmp/overlay.json --json
idleleo --lang en status --json
```

Only run the last two lines after the user confirms the diff summary
(`changed`, entries count, `restart`, `disconnect`, warnings).

## Template 1 — Route selected domains to a custom outbound

```json
{
  "outbounds": [
    {
      "tag": "direct-us",
      "protocol": "freedom",
      "settings": { "domainStrategy": "UseIPv4" }
    }
  ],
  "routing": {
    "rules": [
      {
        "type": "field",
        "domain": ["domain:example.com", "geosite:openai"],
        "outboundTag": "direct-us"
      }
    ]
  }
}
```

## Template 2 — Custom DNS (DoH + plain resolver)

```json
{
  "dns": {
    "servers": [
      { "address": "https://1.1.1.1/dns-query", "domains": ["geosite:geolocation-!cn"] },
      { "address": "223.5.5.5", "domains": ["geosite:cn"], "expectIPs": ["geoip:cn"] }
    ],
    "queryStrategy": "UseIPv4"
  }
}
```

## Template 3 — Chain traffic through an upstream SOCKS proxy

```json
{
  "outbounds": [
    {
      "tag": "upstream-socks",
      "protocol": "socks",
      "settings": {
        "servers": [{ "address": "127.0.0.1", "port": 1080 }]
      }
    }
  ],
  "routing": {
    "rules": [
      {
        "type": "field",
        "domain": ["domain:example.org"],
        "outboundTag": "upstream-socks"
      }
    ]
  }
}
```

## Template 4 — Extra loopback-only inbound (for local apps on the server)

```json
{
  "inbounds": [
    {
      "tag": "user-socks",
      "listen": "127.0.0.1",
      "port": 10808,
      "protocol": "socks",
      "settings": { "auth": "noauth", "udp": true },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"] }
    }
  ],
  "routing": {
    "rules": [
      { "type": "field", "inboundTag": ["user-socks"], "outboundTag": "direct" }
    ]
  }
}
```

- Loopback `listen` is the default safe form. A non-loopback listener requires
  `--allow-non-loopback` on apply **and** explicit user consent.
- The tag must not collide with a managed inbound tag and the port must not collide with
  managed ports or reserved ports (9403, 9404, 9443, 9444).

## Template 5 — Log level and connection policy

```json
{
  "log": { "loglevel": "warning" },
  "policy": {
    "levels": {
      "0": { "handshake": 4, "connIdle": 300 }
    }
  }
}
```

## Template 6 — Block a domain through a blackhole outbound

```json
{
  "outbounds": [
    { "tag": "user-block", "protocol": "blackhole", "settings": {} }
  ],
  "routing": {
    "rules": [
      { "type": "field", "domain": ["domain:ads.example.net"], "outboundTag": "user-block" }
    ]
  }
}
```

Do not make the last routing rule an unconditional blackhole; the manager rejects rules
that would swallow all traffic.

## Recovering from drift

If the user (or another tool) edited `config.json` directly, `status --json` reports drift
(exit 7). Explain the situation and, only after explicit approval:

```bash
idleleo --lang en xray config overlay show --json
idleleo --lang en xray config rebaseline --accept --reason "manual config edit reviewed by user" --json
idleleo --lang en status --json
```

`rebaseline` only accepts the current file as the new baseline; it does not repair
divergence from the managed core. If `managedDiff` is non-empty, tell the user that
managed edits may keep refusing until the change is moved into the overlay.