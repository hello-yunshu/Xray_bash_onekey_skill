# Exit Codes — Cause and Action

The idleleo Go manager uses stable exit codes. Always branch on the exit code first,
then read the JSON fields; never parse localized stderr text.

> `capabilities --json` publishes the core contract code map used by overlay commands:
> `0/2/3/4/6/7/8/9/10` (`conflict` and `locked` are both `7`). The table below also
> documents codes the CLI may return for other commands (`1/5/12/13`); always prefer
> the live `capabilities --json` → `exitCodes` map when in doubt.

| Code | Meaning | Typical cause | Action |
|---|---|---|---|
| `0` | OK | Command succeeded | Read JSON fields (`drift`, `warnings`, `changed`, ...) and verify |
| `1` | Error | Unclassified failure, e.g. command-specific error | Show the user the JSON/stdout detail; do not blindly retry |
| `2` | Usage or unconfirmed | Unknown flag, missing required value, or a mutating command without `--yes` on a non-TTY | Re-read `idleleo --lang en capabilities --json`; ask the user before adding `--yes` |
| `3` | Not found | Expected file/unit/metadata missing | Run `idleleo --lang en status --json` and `doctor`; an install may be incomplete |
| `4` | Corrupt | Invalid JSON/metadata/config file, checksum mismatch | Do not overwrite; run `idleleo --lang en doctor --json`, consider `backup restore --dry-run` |
| `5` | Schema too new / compatibility | Metadata/config written by a newer manager than this binary (or a compatibility check failed) | Upgrade the `idleleo` binary to the matching version before any write |
| `6` | Permission | Not root, or file mode/owner problem | Run as root; check ownership of `/etc/idleleo` |
| `7` | Conflict, drift or locked | Config sha mismatch with metadata, reserved tag/port, update lock held | Never force. Run `status --json`; for drift use `xray config rebaseline --accept` **only after user approval** |
| `8` | Validation failed | `xray -test` rejected the candidate config | Fix the reported JSON path; disk state is unchanged |
| `9` | Service failed | `systemctl restart xray` failed or service did not become active | Check `idleleo --lang en xray logs show --json` and the JSON `failurePoint`; rollback should already have restored the old config |
| `10` | Recovery or rollback failed | A failed change could not be rolled back | Stop all writes; keep the journal, run `idleleo --lang en backup recover --json`, report to the user |
| `12` | Unsupported (some commands) | Arch/OS/kernel/mode not supported by that command | Explain the limitation; do not work around by hand-editing config |
| `13` | IO error (some commands) | Disk full, read-only filesystem, broken pipe | Fix storage/permissions before retrying |

## Rules of thumb

- `2` usually means either a typo in flags or a missing `--yes` — confirm with the user before retrying.
- `7` + `drift` in `status --json`: explain what changed, do not edit `config.json` to "make the sha match".
- `8` or `9` after `xray config apply` / `xray config edit`: the manager restores the previous files; verify with `status --json` before any next attempt.
- `10`: no further mutating command until `backup recover` succeeds and the user agrees.
- For overlay commands, `2` usually means a schema/constraint violation; read `errors[].path` from `xray config validate --json`.

## JSON envelope notes

- `status --json` includes `drift`, `warnings`, `overlay` and `ownership` fields.
- `xray config validate --json` returns `valid`, `errors[{path, code, message}]`, `warnings`.
- `xray config diff --json` returns `entries[{path, op, old, new}]`, `changed`, `restart`, `disconnect`.
- `xray config apply --json` returns `applied`, `newSha256`, `overlaySha256`, `backupDir`, `changed`, `serviceRestart`, `probe`, `warnings`, and `failurePoint` on failure.