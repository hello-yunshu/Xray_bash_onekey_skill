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
**Fix:** explain the change and the risk. With explicit user approval run `idleleo --lang en xray config rebaseline --accept --yes --reason "<why>" --json` (`--accept` and `--yes` are both mandatory; a pending transaction journal makes it exit 7). If the user wants the old behavior back, restore from a backup (`backup restore --dry-run --json` first). Never edit the config to match the sha.

### Exit 2 with `config ownership is manual`
**Symptom:** any command that rewrites `config.json` (config apply/edit, block apply/off, user add/remove/uuid/email, api enable, stats enable/disable/repair-listen/cleanup-legacy, etc.) exits 2 with `config ownership is manual`; files are unchanged.
**Cause:** metadata declares `ownership=manual` — the operator owns `config.json`.
**Fix:** read-only commands and `--dry-run` remain available. Only after explicit user approval run `idleleo --lang en xray config rebaseline --accept --yes --reason "<why>" --json` to return to `managed`; otherwise the user maintains `config.json` manually and managed write commands stay blocked.

### `managedDiff` non-empty after rebaseline
**Symptom:** rebaseline report lists managed paths.
**Cause:** manual edit changed fields owned by the manager.
**Fix:** tell the user managed edits may keep refusing; the durable fix is to move the customization into the overlay (`references/overlay-cookbook.md`) and restore managed fields, or switch ownership policy after review.

### Overlay pending compile
**Symptom:** `status --json` shows `overlay.pending: true` (warning `overlay-pending-compile`).
**Cause:** `overlay.json` was written directly without compiling.
**Fix:** validate then compile with `idleleo --lang en xray config apply --from-overlay --yes --json` after user confirmation (non-dry-run apply requires `--yes`; missing `--yes` exits 2 with zero writes).

### Overlay invalid
**Symptom:** warning `overlay-invalid`, or `xray config validate` exits 2.
**Fix:** `overlay show --json` still exits 0 on a corrupt `overlay.json` and returns valid JSON with `present=true`, `pending=true`, no raw `overlay` body and `warnings` containing `overlay-invalid` (so it is safe to parse). Read `errors[].path` from the validate JSON, fix the candidate overlay, re-run validate. If the on-disk overlay is broken, restore it from the latest backup directory (`backupDir` from the last apply) or from `backup restore`.

---

## Overlay and apply failures

### Validate exits 2 (`reserved-port`, `tag-collision`, `forbidden-key`)
**Fix:** read `errors[].path` and `errors[].code` in the JSON; change the tag/port/key. Reserved outbound tags: `direct`, `blocked`. Reserved ports include 9403, 9404, 9443, 9444 and the managed inbound ports. Forbidden top-level keys: `api`, `stats`, `transport`.

### Validate/apply exits 8 (`xray -test` failed or Xray binary missing)
**Fix:** the compiled config is syntactically or semantically invalid for this Xray version — read the validation output in the JSON/stderr; simplify the overlay (smallest change first). If `validate` reports `valid=false`, `checkedWith=unavailable` and `errors[].code=xray-binary-missing`, the Xray binary is absent or not a regular executable: install/repair the Xray core first. Disk state is unchanged.

### Exit 12 (overlay unsupported on this installation mode)
**Symptom:** `validate`/`diff`/`apply`/`rebaseline` exits 12 and the error says overlay is not supported for `relay` or `tls-direct`.
**Cause:** this installation is a relay (Nginx relay stream) or TLS-direct (no Nginx front) deployment; the overlay contract is not implemented for those modes.
**Fix:** stop and explain the limitation. Zero disk writes occurred; do not hand-edit `config.json` as a workaround. Managed commands outside overlay still work.

### Apply exits 9 (service failed)
**Fix:** the manager restores the previous config and restarts it when rollback succeeds. Check `failurePoint` and `idleleo --lang en xray logs show --lines 200 --json`; verify `idleleo --lang en status --json` is clean before another attempt. Common causes: port conflict, bad TLS file path, Xray binary missing.

### Apply exits 10 (rollback or journal recovery failed)
**Symptom:** a failed `xray config apply` or `xray config edit` could not be rolled back, or `apply --yes` could not converge a pending change journal before writing.
**Fix:** stop all writes and report `failurePoint`. For a failed **config edit/apply rollback**, do **not** run `backup recover`: keep `backupDir`, note that the previous `manifest.json` is preserved byte-for-byte alongside `apply.json` (with `rollbackTip`), and restore manually with the user. Only pending transaction/deployment journals are a recovery-journal case; inspect the journal state before retrying, and if it still fails ask the user before touching anything. An apply that fails before writing because the pending journal cannot be inspected leaves `config.json` unchanged.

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
- `backup recover --json` replays or rolls back an interrupted deployment journal; do not use it for a failed `xray config edit`/`apply` rollback — those restore manually from `backupDir`.
- `repair --dry-run --json` previews lock/state repair; do not run repair without reporting the preview.