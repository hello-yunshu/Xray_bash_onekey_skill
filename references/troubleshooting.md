# Troubleshooting Reference (Go Manager)

Diagnose with JSON output first; never modify files by hand to "fix" state.

## Where to look first

```bash
idleleo --lang en status --json
idleleo --lang en doctor --deep --json
idleleo --lang en service status --json
idleleo --lang en xray logs show --lines 200 --json
```

Exit codes and their meaning are listed in `references/exit-codes.md`.

---

## Installation issues

### `idleleo` not found / wrong version
**Symptom:** `idleleo version` missing, or does not match the release asset.
**Fix:** re-download the asset for the host architecture (`idleleo-linux-amd64` / `idleleo-linux-arm64`), verify `SHA256SUMS`, reinstall to `/usr/local/bin/idleleo`, and confirm with `idleleo version`.

### Checksum or signature mismatch
**Symptom:** `sha256sum -c` fails, or `SHA256SUMS.sig` fails verification.
**Fix:** stop; the download is corrupt or tampered. Delete the files and download again from the official Release URL.

### `xray install` says `--binary` required (exit 2)
**Symptom:** exit 2 with `help` output.
**Fix:** pass the Xray core path: `--binary /tmp/xray-core/xray`. Confirm `/tmp/xray-core/xray version` works first.

### Missing dependencies
**Symptom:** `deps check --json` lists missing packages, or install fails early.
**Fix:** run `idleleo --lang en deps install --yes --json`, then re-run the install command.

### Port already in use
**Symptom:** validation failure or service not active; `net listeners --port 443 --json` shows another process.
**Fix:** do not kill unrelated services. Ask the user for another port and re-run install with `--port <port>`, or ask permission if the listener belongs to a previous install of this project.

### Legacy Bash install present
**Symptom:** `/etc/idleleo/conf/install_config.json` exists, no `/etc/idleleo/v1/metadata.json`.
**Fix:** this skill does not manage Bash roots. Tell the user this server must be migrated to the Go manager first; do not hand-edit config files.

---

## Status and drift

### Exit 7 / `drift` contains `runtime-config-sha-mismatch`
**Symptom:** `status --json` reports drift; mutating commands exit 7.
**Cause:** `/etc/idleleo/conf/xray/config.json` was edited outside the manager (or the manager was interrupted).
**Fix:** explain the change and the risk. With explicit user approval run `idleleo --lang en xray config rebaseline --accept --reason "<why>" --json`. If the user wants the old behavior back, restore from a backup (`backup restore --dry-run --json` first). Never edit the config to match the sha.

### `managedDiff` non-empty after rebaseline
**Symptom:** rebaseline report lists managed paths.
**Cause:** manual edit changed fields owned by the manager.
**Fix:** tell the user managed edits may keep refusing; the durable fix is to move the customization into the overlay (`references/overlay-cookbook.md`) and restore managed fields, or switch ownership policy after review.

### Overlay pending compile
**Symptom:** `status --json` shows `overlay.pending: true` (warning `overlay-pending-compile`).
**Cause:** `overlay.json` was written directly without compiling.
**Fix:** validate then compile with `idleleo --lang en xray config apply --from-overlay --json` after user confirmation.

### Overlay invalid
**Symptom:** warning `overlay-invalid`, or `xray config validate` exits 2.
**Fix:** read `errors[].path` from the validate JSON, fix the candidate overlay, re-run validate. If the on-disk overlay is broken, restore it from the latest backup directory (`backupDir` from the last apply) or from `backup restore`.

---

## Overlay and apply failures

### Validate exits 2 (`reserved-port`, `tag-collision`, `forbidden-key`)
**Fix:** read `errors[].path` and `errors[].code` in the JSON; change the tag/port/key. Reserved outbound tags: `direct`, `blocked`. Reserved ports include 9403, 9404, 9443, 9444 and the managed inbound ports. Forbidden top-level keys: `api`, `stats`, `transport`.

### Validate/apply exits 8 (`xray -test` failed)
**Fix:** the compiled config is syntactically or semantically invalid for this Xray version — read the validation output in the JSON/stderr; simplify the overlay (smallest change first). Disk state is unchanged.

### Apply exits 9 (service failed)
**Fix:** the manager restores the previous config and restarts it. Check `failurePoint` and `idleleo --lang en xray logs show --lines 200 --json`; verify `idleleo --lang en status --json` is clean before another attempt. Common causes: port conflict, bad TLS file path, Xray binary missing.

### Apply exits 10 (rollback failed)
**Fix:** stop all writes. Run `idleleo --lang en backup recover --json`; if it still fails, report the journal state and ask the user before touching anything.

### Apply exits 7 (locked)
**Fix:** another update/apply is running (or a lock file is stale). Wait and retry; if the lock persists, run `idleleo --lang en repair --dry-run --json` and report before any fix.

---

## Management issues

### User command exits 2
**Symptom:** `xray user add/remove` fails with usage.
**Fix:** these commands need `--sandbox /` (real root), `--validator <xray-binary>`, and one of `--managed-systemd`, `--service <unit>`, or `--experimental-hot`.

### Certificate issue/renew fails
**Fix:** check `xray cert status --json`; verify the domain resolves to this server, port 80 is reachable for HTTP-01, and the webroot exists. For DNS-01 use `--challenge dns-01` flags shown by `--help`. Prefer environment variables for ACME secrets.

### Share / link empty
**Fix:** check `status --json` and `xray user list --path /etc/idleleo/conf/xray/config.json --json`; confirm the inbound exists and the service is active. Redact output before showing anything.

### Service not running after reboot
**Fix:** check `idleleo --lang en service status --json`; review `systemctl status xray` and enable the unit if disabled.

### Unexpected slow or blocked traffic
**Fix:** inspect `xray block status --json`; temporarily disable block rules only with user consent (`xray block off --dry-run --json` first). Check `xray guard show --json` for unknown-SNI policy.

---

## Recovery

```bash
idleleo --lang en backup create --json
idleleo --lang en backup verify --archive <file> --json
idleleo --lang en backup restore --dry-run --json
```

- Always show the dry-run result to the user before `backup restore --yes`.
- `backup recover --json` replays or rolls back an interrupted deployment journal.
- `repair --dry-run --json` previews lock/state repair; do not run repair without reporting the preview.