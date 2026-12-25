# Quality Checklist (Go Manager)

Pre-flight and post-flight checks for AI-driven install and changes with the **idleleo Go manager**.
All P0 items must pass before reporting success.

## P0 — Must Pass (Blockers)

### Fresh install

- [ ] **OS/arch/root** — supported Linux, `x86_64` or `aarch64`, running as root
- [ ] **Binary integrity** — `idleleo` and Xray core downloaded from official releases; checksums verified (and signature when available)
- [ ] **Version match** — `idleleo version` reports the Go manager build intended for this install
- [ ] **Dependencies** — `idleleo --lang en deps check --json` passes (or `deps install --yes` succeeded)
- [ ] **Xray core binary** — `/tmp/xray-core/xray version` runs and reports a version
- [ ] **Port free** — target port (default 443) is unused before install
- [ ] **Install report** — `idleleo --lang en xray install ... --json` exited 0 with empty `warnings` or explained warnings
- [ ] **Status clean** — `idleleo --lang en status --json` exits 0 and `drift` is empty
- [ ] **Doctor** — `idleleo --lang en doctor --json` exits 0
- [ ] **Service active** — `idleleo --lang en service status --json` reports the Xray unit active
- [ ] **Share output** — `idleleo --lang en xray share --json` succeeds; only redacted details are reported to the user

### Any change (edit / overlay apply / user change)

- [ ] **Read before write** — `status --json` and (for overlay) `xray config overlay show --json` were read first
- [ ] **Preview shown** — `--dry-run --json`, or `validate` + `diff` output, was shown to the user
- [ ] **User confirmed** — explicit confirmation before `--yes`; non-dry-run `xray config apply` and `xray config rebaseline` carry `--yes` (plain apply without it exits 2 with zero writes)
- [ ] **Contract probed** — `capabilities --json` read top-level `exitCodes`, `config.*` and `commands[].flags[].name/type`; `ownership` is `managed` (manual rejects every config writer with exit 2)
- [ ] **Mode supported** — not a `relay`/`tls-direct` install (overlay exits 12 there); Xray binary present (validate fails closed with exit 8, `checkedWith=unavailable`, otherwise)
- [ ] **Apply succeeded** — exit 0, `applied: true` (overlay) or `changed` fields as expected
- [ ] **Disk consistent** — `idleleo --lang en status --json` still exits 0 with empty `drift` after the change
- [ ] **Backup noted** — `backupDir` reported to the user (or a fresh `backup create` was made). After an apply failure verify `failurePoint`; if rollback also failed (exit 10) keep `backupDir` and restore manually — do not run `backup recover` for config edit/apply rollback failures

## P1 — Should Pass

- [ ] **Backup created** — `idleleo --lang en backup create --json` after successful install
- [ ] **Scheduler** — `idleleo --lang en schedule status --json` checked; `schedule install --interval 3600 --json` offered
- [ ] **Fail2ban** — `idleleo --lang en fail2ban status --json` checked; offered to install
- [ ] **Traffic blocking** — `idleleo --lang en xray block status --json` checked; opt-in discussed
- [ ] **TCP profile** — `idleleo --lang en tcp status --json` checked; BBR offered
- [ ] **Logs** — `idleleo --lang en xray logs show --lines 100 --json` has no repeated errors

## P2 — Nice to Have

- [ ] **Update channel** — `idleleo --lang en update check --json` inspected and reported
- [ ] **SNI guard** — `idleleo --lang en xray guard show --json` reviewed for TLS deployments
- [ ] **Stats API** — `idleleo --lang en xray api status --json` reviewed when traffic stats are needed
- [ ] **Client guide** — redacted Reality/TLS/ws/gRPC/xHTTP parameters summarized for the user

## Reporting Template

After a successful operation report:
1. Mode/transport and port (no secrets)
2. `status --json` summary: service state, `drift`, warnings
3. `backupDir` (if applicable)
4. Redacted share summary (host/port only; links only if the user explicitly asks)
5. Remaining P1/P2 suggestions