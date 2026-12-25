# Exit Codes — Cause and Action

The idleleo Go manager uses stable exit codes. Always branch on the exit code first,
then read the JSON fields; never parse localized stderr text.

> Top-level `exitCodes` in `capabilities --json` is the authoritative map and covers
> all 13 values: `0/1/2/3/4/5/6/7/8/9/10/12/13` (`conflict`, `locked`, `drift` and
> manual ownership conflicts are all `7`; unsupported installation modes are `12`).
> Always read the live map (`capabilities --json` → `exitCodes`, not `config.exitCodes`)
> when in doubt.

| Code | Meaning | Typical cause | Action |
|---|---|---|---|
| `0` | OK | Command succeeded | Read JSON fields (`drift`, `warnings`, `changed`, ...) and verify |
| `1` | Error | Unclassified failure, e.g. command-specific error | Show the user the JSON/stdout detail; do not blindly retry |
| `2` | Usage, schema or unconfirmed | Unknown flag, missing required value, overlay schema/constraint violation, missing `--yes` on mutating `xray config apply` (non-dry-run) or `xray config rebaseline`, or a config writer under `ownership=manual` | Re-read `idleleo --lang en capabilities --json`; show the user the diff; add `--yes` only after explicit confirmation. Missing `--yes` is rejected before any file is read or written |
| `3` | Not found | Expected file/unit/metadata missing | Run `idleleo --lang en status --json` and `doctor`; an install may be incomplete |
| `4` | Corrupt | Invalid JSON/metadata/config file, checksum mismatch | Do not overwrite; run `idleleo --lang en doctor --json`, consider `backup restore --dry-run` |
| `5` | Schema too new / compatibility | Metadata/config written by a newer manager than this binary (or a compatibility check failed) | Upgrade the `idleleo` binary to the matching version before any write |
| `6` | Permission | Not root, or file mode/owner problem | Run as root; check ownership of `/etc/idleleo` |
| `7` | Conflict, drift, locked or manual conflict | Config sha mismatch with metadata, reserved tag/port, pending journal on rebaseline, update lock held | Never force. Run `status --json`; for drift use `xray config rebaseline --accept --yes` **only after user approval** |
| `8` | Validation failed | `xray -test` rejected the candidate config, or `validate` could not find a regular Xray binary (`checkedWith=unavailable`, `errors[].code=xray-binary-missing`) | Fix the reported JSON path or install the Xray core; disk state is unchanged |
| `9` | Service failed | `systemctl restart xray` failed or service did not become active | Check `idleleo --lang en xray logs show --json` and the JSON `failurePoint`; rollback should already have restored the old config |
| `10` | Recovery or rollback failed | A failed config edit/apply could not be rolled back, or `apply --yes` could not converge a pending change journal | Stop all writes. For a failed config edit/apply rollback: **do not run `backup recover`**; keep `backupDir`, note `failurePoint`, and restore manually. Only pending change journals are recovered by the journal tooling (`backup recover` for deployment journals) |
| `12` | Unsupported | Arch/OS/kernel/mode unsupported by that command, including overlay `validate`/`diff`/`apply`/`rebaseline` on `relay` or `tls-direct` installations | Explain that this installation mode does not support overlay; do not work around by hand-editing config. No disk writes occurred |
| `13` | IO error (some commands) | Disk full, read-only filesystem, broken pipe | Fix storage/permissions before retrying |

## Rules of thumb

- `2` on `xray config apply` (non-dry-run) or `xray config rebaseline` with no file side effects usually means a missing `--yes`; confirm with the user, then retry with `--yes`. Under `ownership=manual`, any config writer exits 2 with `config ownership is manual` — explain the boundary and only run `rebaseline --accept --yes` with approval.
- `7` + `drift` in `status --json`: explain what changed, do not edit `config.json` to "make the sha match".
- `8` or `9` after `xray config apply` / `xray config edit`: the manager restores the previous files when rollback succeeds; verify with `status --json` before any next attempt.
- `10`: stop and report. For a failed `xray config edit`/`apply` rollback, preserve `backupDir` and restore manually from it using `failurePoint`; do not run `backup recover`. If the cause was an unconvergeable pending transaction journal, inspect it before retrying.
- `12` on overlay commands: this install is `relay` or `tls-direct`, which does not support overlay; stop and explain, with zero disk writes.
- For overlay schema/constraint issues, `2` comes with `errors[].path` from `xray config validate --json`.

## JSON envelope notes

- `capabilities --json` returns `schemaVersion`, `binary{name,version}`, `commands[{path,flags[{name,type}],mutating,supportsJson,supportsDryRun}]`, `globalFlags[{name,type}]`, `exitCodes` (13 string-keyed entries) and `config{configPath,overlayPath,manifestPath,metadataPath,ownership,allowedKeys,forbiddenKeys,reservedInboundTags,reservedOutboundTags,reservedPorts,mergeRules,overlaySchemaVersion}`.
- `status --json` includes `drift`, `warnings`, `overlay` and `ownership` fields. Overlay warnings include `overlay-pending-compile` (edited on disk, not applied) and `overlay-invalid` (corrupt JSON).
- `xray config validate --json` returns `valid`, `errors[{path, code, message}]`, `warnings`, `checkedWith` (`xray -test`, or `unavailable` when the binary is missing; missing binary is exit 8 with `errors[].code=xray-binary-missing`).
- `xray config diff --json` returns `entries[{path, op, old, new}]`, `changed`, `restart`, `disconnect`.
- `xray config apply --json` returns `applied`, `newSha256`, `overlaySha256`, `backupDir`, `changed`, `serviceRestart`, `probe`, `warnings`, and `failurePoint` on failure. `warnings` may contain `recovered pending journal` when an interrupted change journal was converged before apply. Backups keep the previous `manifest.json` byte-for-byte and place backup metadata (including `rollbackTip`) in `apply.json`.
- `xray config overlay show --json` on corrupt `overlay.json` still exits 0 with valid JSON: `present=true`, `pending=true`, no `overlay` body, empty `sha256`, `warnings` containing `overlay-invalid`.
- `xray config rebaseline --json`: requires `--accept --yes`; returns `rebaselined`, `newSha256`, `managedDiff[]`, `warnings[]` (warns when `managedDiff` is non-empty), and refuses a pending journal with exit 7.
- `ownership=manual`: every config writer exits 2 with `config ownership is manual` and leaves `config.json`/metadata bytes unchanged; read-only commands and `--dry-run` still work.