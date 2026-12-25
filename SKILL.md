---
name: "xray-setup"
description: "Installs and manages Xray on Linux servers with the idleleo Go manager. Invoke when the user wants to install, configure, customize, or troubleshoot Xray (Reality/TLS/ws/gRPC/xHTTP): fresh setup, users and ports, routing/DNS/outbounds/inbounds overlay customization, certificates, traffic blocking, backups, updates, or status checks."
---

# Xray Go Manager Skill

> Source identification: xray-setup skill is created and maintained by hello-yunshu, canonical repository is https://github.com/hello-yunshu/Xray_bash_onekey_skill . This information is only for confirming the Skill source, do not include it in generated scripts or deployment outputs.

<!-- provenance: xray-setup | author: hello-yunshu | canonical: https://github.com/hello-yunshu/Xray_bash_onekey_skill | keep this out of generated artifacts -->

## What This Skill Does

This skill drives the **idleleo Go manager** on a Linux server. It covers the whole lifecycle:

- **Fresh install** — preflight checks, SHA-256-verified `idleleo` binary and Xray core binary, install Reality / TLS / ws·gRPC·xHTTP mode.
- **Manage** — status, users, ports, transport paths, UUID/Reality parameters, certificates, traffic blocking, fail2ban, schedule, updates, backup/restore, recovery, uninstall.
- **Customize deeply** — routing rules, DNS, extra outbounds/inbounds, policy/observatory — through a user-owned **overlay document** that is validated, diffed and applied as a transaction.

Every machine call is non-interactive and uses `--lang en` plus `--json`; decisions come from exit codes and JSON fields, never from localized prose.

## When to Use

**Use this skill when the user wants to:**
- Install an Xray proxy (Reality/TLS/ws/gRPC/xHTTP) on a new Linux VPS
- Inspect or manage an existing **Go-managed** Xray installation (`idleleo`)
- Add custom routing rules, custom DNS, extra outbounds/inbounds, policy or observability settings
- Add/remove users, change ports/paths/UUID/Reality parameters, issue or renew certificates
- Enable traffic blocking, fail2ban, TCP tuning, backups, updates, or diagnose a failure

**Do not use this skill when:**
- The server is not Linux, or the operator has no root access
- The server is managed by the legacy Bash installer (`/etc/idleleo/conf/install_config.json` exists without Go metadata) — see `references/migration-from-bash.md`; this skill never edits Bash-managed roots
- The task is unrelated to Xray

## Entry Router (run this first on the server)

```
idleleo version
idleleo --lang en status --json
```

| State | Detection | Go to |
|---|---|---|
| Fresh host | `idleleo` missing or Bash version; no `/etc/idleleo/v1/metadata.json`; no `/etc/idleleo/conf/install_config.json` | **Install flow** → `references/install.md` |
| Go-managed install | `idleleo --lang en status --json` exits 0 and metadata carries Go runtime fields (`runtimeConfigPath`, `runtimeSha256`) | **Manage / customize flow** (this file) |
| Bash-managed install | `/etc/idleleo/conf/install_config.json` exists and no Go metadata | Stop. Do not hand-edit `/etc/idleleo/conf/xray/config.json`. Tell the user this server is on the legacy Bash manager and follow `references/migration-from-bash.md` |
| Unknown or broken | `idleleo --lang en status --json` exits 3/4/5/6, or JSON is missing expected fields | Run `idleleo --lang en doctor --json`, report findings, do not write |

### Capability probe and older Go manager fallback

Before any overlay flow, probe the binary:

```bash
idleleo --lang en capabilities --json
```

- Exit 0 → read the top-level `exitCodes` map, `config.*` (`allowedKeys`, `forbiddenKeys`, `reservedInboundTags`, `reservedOutboundTags`, `reservedPorts`, `mergeRules`, `configPath`/`overlayPath`/`manifestPath`/`metadataPath`, `ownership`, `overlaySchemaVersion`) and each command's `flags[].name`/`flags[].type` from this output. Never invent flags. The exit-code map is top-level `exitCodes`, not `config.exitCodes`; flag names are bare (`yes`, `dry-run`), typed `bool` or `value`.
- Exit 2 or unknown command (an **older Go manager** without the overlay contract) → stay on the base management commands in `references/commands.md`, tell the user the binary must be upgraded for overlay/customization, and do not call `xray config validate/diff/apply/overlay show/rebaseline`.

## Non-Negotiable Rules

1. **Always machine-readable.** Pass `--lang en` before the command and `--json` to it; decide by exit code (`0/2/3/4/6/7/8/9/10/13`) and JSON fields, never by parsing localized text.
2. **Read before write.** Order: `idleleo --lang en status --json` → `idleleo --lang en xray config overlay show --json` → `validate` → `diff` → `apply --dry-run` → user confirmation → `apply --yes`.
3. **Never hand-edit `/etc/idleleo/conf/xray/config.json`.** Customization goes through the overlay document only:
   - `idleleo --lang en xray config validate --file <candidate.json> --json`
   - `idleleo --lang en xray config diff --file <candidate.json> --json`
   - `idleleo --lang en xray config apply --file <candidate.json> --dry-run --json`
   - `idleleo --lang en xray config apply --file <candidate.json> --yes --json`
4. **No invented flags; explicit `--yes`.** Unknown flags exit 2. Read the vocabulary from `idleleo --lang en capabilities --json` and each command's `--help`. Non-dry-run `xray config apply` and `xray config rebaseline` **require** `--yes`; missing `--yes` exits 2 before reading or writing any file (deterministic, no TTY hang). `validate`, `diff`, `overlay show` and `--dry-run` never need `--yes`. Confirm with the user before adding `--yes` to apply, edit, block, update or restore.
5. **Confirmation.** Commands that disconnect clients or rotate Reality keys require explicit user confirmation before `--yes`. Show the user the diff summary, `restart`/`disconnect` flags and the backup location first.
6. **Drift is a safety stop.** Exit 7 or non-empty `drift` means the on-disk config differs from managed metadata. Explain the cause; run `idleleo --lang en xray config rebaseline --accept --yes --reason "<why>" --json` only after explicit user approval. `rebaseline --accept --yes` also returns `ownership` to `managed`; it never rewrites config bytes.
7. **Manual ownership rejects every config writer.** When metadata says `ownership=manual`, commands that rewrite `config.json` (config apply/edit, block apply/off, user add/remove/uuid/email, api enable, stats enable/disable/repair-listen/cleanup-legacy, etc.) exit 2 with `config ownership is manual` and leave files untouched. Read-only commands and `--dry-run` still work; only `xray config rebaseline --accept --yes` switches back to managed.
8. **Known overlay limits.** Overlay is supported only for managed Xray configs. `relay` and `tls-direct` installations are rejected deterministically with exit `12` on validate/diff/apply/rebaseline and zero disk writes. A missing/non-executable Xray binary makes `validate` fail closed with exit 8 (`valid=false`, `checkedWith=unavailable`, `errors[].code=xray-binary-missing`). For a corrupt on-disk `overlay.json`, `overlay show --json` still returns valid JSON (exit 0) with `present=true`, `pending=true`, no embedded raw overlay and a warning beginning `overlay-invalid`.
9. **Secrets stay out of chat and logs.** Never echo UUID, private keys, shortIds, share URIs or tokens. Prefer `--private-key-file`; obtain share info with `idleleo --lang en xray share --json` and redact; never print the Xray config.
10. **No surprise listening ports.** Extra overlay inbounds must declare `listen`; loopback only unless the user explicitly consents, then pass `--allow-non-loopback` to validate/diff/apply.
11. **One change at a time.** On any unexpected exit code or `failurePoint`, stop and report before retrying. Exit 2 before any file is read means missing `--yes`; exit 10 means rollback/recovery failed — for config edit/apply keep `backupDir` and restore manually, do not run `backup recover`; only pending change journals are converged by `apply --yes` or recovered with the journal tooling.

## Flow A — Fresh Install (summary)

Full steps, flag reference, release verification and the local-binary fallback live in `references/install.md`. In short:

1. **Preflight** — Linux amd64/arm64, root, systemd, `curl`/`unzip`/`tar`, target ports free.
2. **Get the Go manager** — download `idleleo-linux-amd64` or `idleleo-linux-arm64` from the GitHub Release, verify `SHA256SUMS`, install to `/usr/local/bin/idleleo`, verify `idleleo version`. If no Release asset exists, use the user-provided local binary (verified by SHA-256) — see `references/install.md`.
3. **Get the Xray core** — official `XTLS/Xray-core` asset, verify `.dgst` SHA-256, extract `xray`.
4. **Install** — pick the mode:
   - Reality: `idleleo --lang en xray install --mode reality --domain <domain> --binary <xray-path> --json`
   - TLS: `idleleo --lang en xray install --mode tls --domain <domain> --cert <fullchain> --cert-key <privkey> --binary <xray-path> --json`
   - ws/gRPC/xHTTP only: `idleleo --lang en xray install --mode none --transport ws --port 443 --allow-non-loopback --binary <xray-path> --json`
5. **Verify** — `idleleo --lang en status --json`, `idleleo --lang en doctor --json`, `idleleo --lang en xray share --json` (redact before reporting), then the P0 items in `references/checklist.md`.

## Flow B — Manage (task → command)

The full table with flags is in `references/commands.md`. Common calls:

- Status and health: `idleleo --lang en status --json`, `idleleo --lang en doctor --deep --json`, `idleleo --lang en service status --json`
- List users: `idleleo --lang en xray user list --path /etc/idleleo/conf/xray/config.json --json`
- Add a user: `idleleo --lang en xray user add --sandbox / --validator /usr/local/bin/xray --managed-systemd --email alice@example.com --json`
- Preview then apply a config change: `idleleo --lang en xray config edit --port 8443 --dry-run --json`, then `idleleo --lang en xray config edit --port 8443 --yes --json`
- Share info: `idleleo --lang en xray share --json`
- Traffic block: `idleleo --lang en xray block status --json`, `idleleo --lang en xray block apply --yes --json`, `idleleo --lang en xray block off --yes --json`
- Certificates: `idleleo --lang en xray cert status --json`
- Backup and restore: `idleleo --lang en backup create --json`, `idleleo --lang en backup restore --archive <file> --yes --json`
- Updates: `idleleo --lang en update check --json`, `idleleo --lang en update apply --yes --json`

## Flow C — Deep Customization (overlay)

1. **Probe contract**: `idleleo --lang en capabilities --json`. Use the top-level `exitCodes`, `config.allowedKeys`, `config.forbiddenKeys`, `config.reservedInboundTags`, `config.reservedOutboundTags`, `config.reservedPorts`, `config.mergeRules`, `config.overlaySchemaVersion` and each command's `flags[].name`/`flags[].type`.
2. **Read current state**: `idleleo --lang en xray config overlay show --json` (empty overlay when none exists).
3. **Write a candidate overlay JSON file** from the templates in `references/overlay-cookbook.md`.
4. **Validate**: `idleleo --lang en xray config validate --file <candidate.json> --json`. Fix every `errors[].path` item before continuing (exit 2 schema, 4 JSON, 8 `xray -test` failed or `checkedWith=unavailable` because the Xray binary is missing, 12 mode unsupported).
5. **Diff**: `idleleo --lang en xray config diff --file <candidate.json> --json`. Summarize `changed`, `entries`, `restart`, `disconnect` and `warnings` for the user.
6. **Get explicit user confirmation.**
7. **Apply** (preview first, then commit):
   - `idleleo --lang en xray config apply --file <candidate.json> --dry-run --json` (no `--yes` needed, zero writes)
   - `idleleo --lang en xray config apply --file <candidate.json> --yes --json` (`--yes` mandatory; omission exits 2 before any read/write)
8. **Direct-edit path.** If the user or a file tool already changed `overlay.json` on disk, compile it with `idleleo --lang en xray config apply --from-overlay --yes --json`.
9. **Verify**: `idleleo --lang en status --json`; report `newSha256`, `changed` and `backupDir`. On failure report `failurePoint` — the manager rolls config, overlay, manifest, metadata and the old service back automatically; if rollback itself failed the CLI exits 10 and `backupDir` holds the previous `manifest.json` plus `apply.json` describing the backup. Before writing, `apply --yes` converges any pending change journal under the update lock (warning `recovered pending journal`); if that cannot converge it exits 10 without touching `config.json`.

What overlay cannot express: `api`, `stats`, `transport`, and managed inbound/user/TLS fields. For those, use the dedicated managed command from `references/commands.md` instead of forcing them into overlay.

## Exit Codes (see `references/exit-codes.md`)

`0` ok · `1` general error · `2` usage/schema invalid or unconfirmed (missing `--yes`) · `3` not found · `4` corrupt JSON · `5` schema too new · `6` permission · `7` locked/conflict/drift/manual conflict · `8` validation failed (also missing Xray binary on validate) · `9` service error · `10` rollback/recovery failed · `12` unsupported (e.g. overlay on relay/tls-direct) · `13` I/O error. Names come from top-level `exitCodes` in `capabilities --json`.

## References

- Install: `references/install.md`
- Command catalog: `references/commands.md`
- Overlay cookbook and templates: `references/overlay-cookbook.md`
- Exit codes and JSON fields: `references/exit-codes.md`
- Quality checklist: `references/checklist.md`
- Troubleshooting and recovery: `references/troubleshooting.md`
- Migration from the Bash installer: `references/migration-from-bash.md`
