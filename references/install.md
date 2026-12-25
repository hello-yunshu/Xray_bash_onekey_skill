# Install Reference (Go Manager)

Fresh installation of the **idleleo Go manager** plus the Xray core on a Linux server.
All steps are non-interactive and must be verified by exit code and JSON output.

## 1. Preflight

| # | Check | How | Fail action |
|---|---|---|---|
| 1 | OS | `cat /etc/os-release` | Supported Linux (Debian 12+, Ubuntu 24.04+, CentOS Stream 10+ or equivalent); stop otherwise |
| 2 | Architecture | `uname -m` | `x86_64` or `aarch64` only |
| 3 | Root | `id -u` | Must be `0` |
| 4 | systemd | `systemctl is-system-running` | Must not be `offline` |
| 5 | Tools | `command -v curl unzip tar systemctl` | Install missing tools first |
| 6 | Ports | `ss -tlnp` | Target port free; do not kill unrelated services |
| 7 | Network | `curl -fsSI https://github.com` | Fix DNS/network before continuing |
| 8 | Not an existing install | `/etc/idleleo/v1/metadata.json` and `/etc/idleleo/conf/install_config.json` absent | Existing install → use the manage flow instead |

## 2. Install the Go manager binary

Pick an explicit Go release tag `go-vX.Y.Z` from the
`hello-yunshu/Xray_bash_onekey` GitHub Releases page; never use a floating branch
or an unverified mirror.

| `uname -m` | Asset |
|---|---|
| `x86_64` | `idleleo-linux-amd64` |
| `aarch64` / `arm64` | `idleleo-linux-arm64` |

```bash
VER=go-vX.Y.Z
case "$(uname -m)" in
  x86_64) ASSET=idleleo-linux-amd64 ;;
  aarch64|arm64) ASSET=idleleo-linux-arm64 ;;
  *) echo "unsupported architecture"; exit 1 ;;
esac
BASE="https://github.com/hello-yunshu/Xray_bash_onekey/releases/download/${VER}"
curl -fsSLO "${BASE}/${ASSET}"
curl -fsSLO "${BASE}/SHA256SUMS"
curl -fsSLO "${BASE}/SHA256SUMS.sig"
# Verify SHA256SUMS.sig against the project release key when available,
# then verify the downloaded binary against the checksum file:
grep " ${ASSET}\$" SHA256SUMS | sha256sum -c -
install -m 0755 "${ASSET}" /usr/local/bin/idleleo
idleleo version
```

- Any checksum or signature mismatch → stop; do not install.
- Do not pipe a download directly into a shell.
- `idleleo version` must print the Go manager version matching `${VER}`.

### 2b. Fallback: no Go Release asset yet, or the operator already has a binary

When the GitHub Releases page has no `go-v*` asset (for example before the Go
channel is published), or the user already placed a binary on the server, do
**not** download from a mirror or a branch. Use one of these paths instead:

- **User-provided binary** (for example `/root/idleleo-linux-amd64` or `/tmp/idleleo`):
  ```bash
  LOCAL_BIN=/root/idleleo-linux-amd64
  sha256sum "${LOCAL_BIN}"   # must equal the SHA-256 the user trusts; stop on mismatch
  install -m 0755 "${LOCAL_BIN}" /usr/local/bin/idleleo
  idleleo version
  idleleo --lang en capabilities --json >/dev/null && echo "overlay contract ready"
  ```
  If the user cannot supply a checksum, at minimum confirm the file size, `file` type
  is a Linux ELF for this architecture, and `idleleo version` prints the expected
  version before installing. Record the SHA-256 in the report.
- **Built from the `hello-yunshu/Xray_bash_onekey` repository** on a matching
  Linux amd64/arm64 builder (Go toolchain from `go.mod`): `go build -o idleleo ./cmd/idleleo`,
  then copy that binary to the server and verify the SHA-256 as above.
- **Cross-architecture check**: `file /usr/local/bin/idleleo` must report
  `ELF 64-bit ... x86-64` or `ARM aarch64` matching `uname -m`; otherwise stop.

`capabilities --json` exiting non-zero after install means this binary predates the
overlay contract: stop the install flow, tell the user an upgrade is required, and
do not continue with `references/overlay-cookbook.md`.

Overlay support scope: reading top-level `exitCodes`, `config.*` and
`commands[].flags[].name/type` from a successful `capabilities --json` confirms the
binary speaks the current contract. The overlay itself is only supported on managed
Xray configs; `relay` and `tls-direct` installations are rejected with exit 12 and
zero disk writes. `validate` requires a regular Xray binary and fails closed with
exit 8 (`checkedWith=unavailable`, `errors[].code=xray-binary-missing`) without one.

## 3. Dependencies

```bash
idleleo --lang en deps check --json
```

If required packages are missing (JSON lists them), install the whitelisted set:

```bash
idleleo --lang en deps install --yes --json
```

## 4. Obtain the Xray core binary

`idleleo xray install` takes the Xray core executable through `--binary`.
Download it from the official `XTLS/Xray-core` GitHub Release and verify the
digest published next to the asset.

| `uname -m` | Asset |
|---|---|
| `x86_64` | `Xray-linux-64.zip` |
| `aarch64` / `arm64` | `Xray-linux-arm64-v8a.zip` |

```bash
XRAY_VER=vX.Y.Z
XRAY_ZIP=Xray-linux-64.zip
BASE="https://github.com/XTLS/Xray-core/releases/download/${XRAY_VER}"
curl -fsSLO "${BASE}/${XRAY_ZIP}"
curl -fsSLO "${BASE}/${XRAY_ZIP}.dgst"
# Compare the SHA2-256 line in ${XRAY_ZIP}.dgst with sha256sum of ${XRAY_ZIP}:
sha256sum "${XRAY_ZIP}"
unzip -j -o "${XRAY_ZIP}" xray -d /tmp/xray-core
chmod 0755 /tmp/xray-core/xray
/tmp/xray-core/xray version
```

## 5. Install the service

Choose one mode. `--binary` is required. `--json` returns the structured install report.

**Reality (recommended, no domain required for the certificate; `--domain` becomes the target server name):**

```bash
idleleo --lang en xray install --mode reality --domain example.com --binary /tmp/xray-core/xray --json
```

**TLS (needs a domain whose DNS points to this server and a certificate pair):**

```bash
idleleo --lang en xray install --mode tls --domain example.com --cert /etc/idleleo/cert/fullchain.pem --cert-key /etc/idleleo/cert/privkey.pem --binary /tmp/xray-core/xray --json
```

Issue the certificate first with `idleleo --lang en xray cert issue` when the user
does not have one, or point `--cert` / `--cert-key` at the user's own files.

**ws / gRPC / xHTTP only (no TLS):**

```bash
idleleo --lang en xray install --mode none --transport ws --port 443 --allow-non-loopback --binary /tmp/xray-core/xray --json
```

Useful install flags (full list: `idleleo --lang en capabilities --json`):

| Flag | Meaning |
|---|---|
| `--mode` | `reality`, `reality-nginx`, `reality-balance`, `tls`, `none` |
| `--transport` | `raw`, `ws`, `grpc`, `xhttp`, `multi`, `ws+xhttp` |
| `--port`, `--listen`, `--public-port`, `--redirect-port` | Listener and front ports |
| `--domain`, `--target`, `--server-names` | Domain, Reality target, SNI list |
| `--uuid`, `--uuid5`, `--email`, `--flow` | First user identity (random UUIDv5 when omitted) |
| `--short-id`, `--private-key-file` | Reality credentials (prefer the file form for keys) |
| `--cert`, `--cert-key` | TLS certificate pair |
| `--keep-config`, `--rewrite-config` | Reuse or rebuild an existing config |
| `--nginx-bin` | Nginx binary for `reality-nginx` mode |
| `--allow-non-loopback` | Required when a non-loopback listener is intended |

## 6. Verify

```bash
idleleo --lang en status --json
idleleo --lang en doctor --json
idleleo --lang en service status --json
idleleo --lang en xray share --json
```

Expect exit code 0, `drift` empty, service active, and no validation errors.
Report only redacted share details to the user. Then run the P0 checklist in
`references/checklist.md`.

## 7. Recommended follow-ups (ask the user first)

- `idleleo --lang en backup create --json`
- `idleleo --lang en schedule install --interval 3600 --json`
- `idleleo --lang en fail2ban status --json` and `idleleo --lang en fail2ban install --json`
- `idleleo --lang en xray block status --json` (traffic blocking, opt-in)