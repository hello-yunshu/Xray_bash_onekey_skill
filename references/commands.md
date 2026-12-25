# Command Reference (idleleo Go Manager)

All commands are run as root on the server. Use the common prefix `idleleo --lang en` before the command name, then the command's own flags, and append `--json` for machine-readable output. For example: `idleleo --lang en capabilities --json`.

`--lang en` is a global flag placed **before** the command; `--json` (and `--help`) is accepted by every command.
Unknown flags exit 2. Read the live vocabulary with `idleleo --lang en capabilities --json`.

## Status and Diagnostics

| Task | Command |
|---|---|
| Overall status | `idleleo --lang en status --json` |
| Deep health check | `idleleo --lang en doctor --deep --json` |
| Client-path probe | `idleleo --lang en doctor --client-probe --json` |
| Service state | `idleleo --lang en service status --json` |
| Restart service | `idleleo --lang en service restart --json` |
| Xray logs (recent) | `idleleo --lang en xray logs show --lines 200 --json` |
| Truncate logs | `idleleo --lang en xray logs clean --yes --json` |
| Traffic stats | `idleleo --lang en stats --json` |
| Stats watch | `idleleo --lang en stats --watch --interval 5s --samples 3 --json` |
| Reset stats | `idleleo --lang en stats --reset --yes --json` |
| Network overview | `idleleo --lang en net public --json` |
| Port listeners | `idleleo --lang en net listeners --port 443 --json` |
| TCP profile status | `idleleo --lang en tcp status --json` |
| Speed test | `idleleo --lang en speedtest --json` |
| Probe a host/port | `idleleo --lang en xray target-probe --host example.com --port 443 --json` |

## Users and Identity

| Task | Command |
|---|---|
| List users | `idleleo --lang en xray user list --path /etc/idleleo/conf/xray/config.json --json` |
| Add user | `idleleo --lang en xray user add --sandbox / --validator /usr/local/bin/xray --managed-systemd --email alice@example.com --json` |
| Remove user | `idleleo --lang en xray user remove --sandbox / --validator /usr/local/bin/xray --managed-systemd --email alice@example.com --json` |
| Rename user email (preview) | `idleleo --lang en xray user email --validator /usr/local/bin/xray --service xray --email alice@example.com --new-email bob@example.com --dry-run --json` |
| Rotate a user UUID (preview) | `idleleo --lang en xray user uuid --validator /usr/local/bin/xray --service xray --email bob@example.com --new-uuid <uuid> --dry-run --json` |
| Share info (redact before reporting) | `idleleo --lang en xray share --json` |

Notes:
- `user add/remove` require `--sandbox` (`/` on a real host), `--validator` (path to the Xray binary, usually `/usr/local/bin/xray`) and one of `--managed-systemd` (restart systemd unit), `--service <unit>`, or `--experimental-hot` (live API).
- Rotating a UUID or Reality key disconnects existing clients until they import the new link.

## Configuration Changes (managed fields)

| Task | Command |
|---|---|
| Change listening port (preview) | `idleleo --lang en xray config edit --port 8443 --dry-run --json` |
| Change listening port (apply) | `idleleo --lang en xray config edit --port 8443 --yes --json` |
| Change primary UUID | `idleleo --lang en xray config edit --uuid <uuid> --yes --json` |
| Add a transport (e.g. ws) | `idleleo --lang en xray config edit --add-transport ws --yes --json` |
| Change ws path | `idleleo --lang en xray config edit --ws-path /<segment>/ --yes --json` |
| Change gRPC service name | `idleleo --lang en xray config edit --grpc-service-name <name> --yes --json` |
| Rotate Reality key pair | `idleleo --lang en xray config edit --rotate-reality-private-key --yes --json` |
| Regenerate a shortId | `idleleo --lang en xray config edit --short-id-auto --yes --json` |
| List shortIds | `idleleo --lang en xray config edit --short-id-list --json` |
| Enable the statistics API | `idleleo --lang en xray api enable --validator /usr/local/bin/xray --service xray --json` |
| Statistics API status | `idleleo --lang en xray api status --json` |

Other `xray config edit` flags: `--listen`, `--public-port`, `--redirect-port`, `--transport`, `--xhttp-path`, `--target`, `--server-names`, `--domain`, `--cert`, `--cert-key`, `--host`, `--relay-target`, `--relay-listen-port`, `--short-id`, `--short-id-remove`, `--fp`, `--spx`, `--no-restart`, `--no-probe`, `--allow-non-loopback`.

`xray config edit` only covers managed fields. For routing, DNS, extra outbounds/inbounds and similar use the overlay flow in `references/overlay-cookbook.md`.

Overlay notes:
- `validate`, `diff`, `overlay show` and `apply --dry-run` are read-only and never need `--yes`; all three cost nothing on disk.
- `apply` (non-dry-run) and `rebaseline` require `--yes`; missing `--yes` exits 2 before reading or writing any file.
- `ownership=manual` rejects every command that rewrites `config.json` (config apply/edit, block apply/off, user add/remove/uuid/email, api enable, stats enable/disable/repair-listen/cleanup-legacy, etc.) with exit 2 and `config ownership is manual`; only read-only commands, `--dry-run`, and `rebaseline --accept --yes` work.
- `relay` and `tls-direct` installations do not support overlay: validate/diff/apply/rebaseline exit 12 with a message naming the unsupported mode and leave disk untouched.
- On corrupt on-disk `overlay.json`, `overlay show --json` still exits 0 with valid JSON (`present=true`, `pending=true`, `warnings` contains `overlay-invalid`, no raw overlay); `validate` fails closed with exit 8 and `checkedWith=unavailable` if the Xray binary is missing.

## Deep Customization (overlay)

| Task | Command |
|---|---|
| Read the machine contract | `idleleo --lang en capabilities --json` |
| Show current overlay | `idleleo --lang en xray config overlay show --json` |
| Validate a candidate overlay | `idleleo --lang en xray config validate --file <candidate.json> --json` |
| Structured diff vs live config | `idleleo --lang en xray config diff --file <candidate.json> --json` |
| Preview apply (no disk writes) | `idleleo --lang en xray config apply --file <candidate.json> --dry-run --json` |
| Apply overlay (commit, requires `--yes`; missing exits 2 with zero writes) | `idleleo --lang en xray config apply --file <candidate.json> --yes --json` |
| Compile an overlay edited on disk (requires `--yes`) | `idleleo --lang en xray config apply --from-overlay --yes --json` |
| Accept current config after a manual edit (`--accept --yes` both required) | `idleleo --lang en xray config rebaseline --accept --yes --reason "<why>" --json` |

## Traffic Blocking (xray block)

| Task | Command |
|---|---|
| Block status | `idleleo --lang en xray block status --json` |
| Apply block rules | `idleleo --lang en xray block apply --yes --json` |
| Remove block rules | `idleleo --lang en xray block off --yes --json` |
| Toggle ads blocklist | `idleleo --lang en xray block ads --enable --json` |
| Toggle private-IP blocking | `idleleo --lang en xray block private-ip --enable --json` |
| Toggle BitTorrent blocking | `idleleo --lang en xray block bittorrent --enable --json` |
| Add a custom blocked domain | `idleleo --lang en xray block custom --kind domain --value example.com --json` |
| Country / geodata rules | `idleleo --lang en xray block country --path <geodata-path> --json` |

All `xray block apply/off` accept `--dry-run`, `--no-restart`, `--no-probe` for previews.

## Certificates

| Task | Command |
|---|---|
| Certificate status | `idleleo --lang en xray cert status --json` |
| Issue (HTTP-01, production) | `idleleo --lang en xray cert issue --domain example.com --webroot /var/www/acme --cert-out /etc/idleleo/cert/fullchain.pem --key-out /etc/idleleo/cert/privkey.pem --production --json` |
| Renew (preview) | `idleleo --lang en xray cert renew --domain example.com --webroot /var/www/acme --cert-out /etc/idleleo/cert/fullchain.pem --key-out /etc/idleleo/cert/privkey.pem --dry-run --json` |
| Clear managed certificate | `idleleo --lang en xray cert clear --dry-run --json` |
| Scheduled renewal inputs | `idleleo --lang en schedule status --json` |

DNS-01 / EAB flags exist on `xray cert issue` and `xray cert renew`; see `idleleo --lang en xray cert issue --help`.

## Security and Network

| Task | Command |
|---|---|
| SNI guard status | `idleleo --lang en xray guard show --json` |
| Set unknown-SNI policy (preview) | `idleleo --lang en xray guard set --policy isolate --dry-run --json` |
| List balancing upstreams | `idleleo --lang en xray balance list --json` |
| Add balancing backend | `idleleo --lang en xray balance add --upstream <tag> --host 127.0.0.1 --port 9443 --json` |
| Fail2ban status | `idleleo --lang en fail2ban status --json` |
| Install fail2ban | `idleleo --lang en fail2ban install --json` |
| List banned IPs | `idleleo --lang en fail2ban banned --jail sshd --json` |
| Unban an IP | `idleleo --lang en fail2ban unban --jail sshd --ip <ip> --json` |
| Firewall status | `idleleo --lang en net firewall status --json` |
| Firewall apply (preview) | `idleleo --lang en net firewall apply --dry-run --json` |
| TCP tuning plan | `idleleo --lang en tcp plan --profile bbr-fq --json` |
| TCP tuning apply | `idleleo --lang en tcp apply --profile bbr-fq --confirm --json` |
| TCP tuning rollback | `idleleo --lang en tcp rollback --json` |
| TLS version | `idleleo --lang en xray tls --version <version> --json` |

Guard `--policy` accepts `isolate`, `reject` or `decoy`. `net firewall apply` is not automatic; confirm with the user first.

## Maintenance, Backup and Updates

| Task | Command |
|---|---|
| Create backup | `idleleo --lang en backup create --json` |
| Verify backup archive | `idleleo --lang en backup verify --archive <file> --json` |
| Restore preview | `idleleo --lang en backup restore --archive <file> --dry-run --json` |
| Restore backup | `idleleo --lang en backup restore --archive <file> --yes --json` |
| Recover from deployment journal | `idleleo --lang en backup recover --json` |
| Repair (preview) | `idleleo --lang en repair --dry-run --json` |
| Update status | `idleleo --lang en update status --json` |
| Check for updates | `idleleo --lang en update check --json` |
| Apply manager update | `idleleo --lang en update apply --yes --json` |
| Replace Xray component | `idleleo --lang en update xray --manifest <manifest.json> --json` |
| Replace Nginx component | `idleleo --lang en update nginx --manifest <manifest.json> --json` |
| Install scheduler | `idleleo --lang en schedule install --interval 3600 --json` |
| Remove scheduler | `idleleo --lang en schedule remove --json` |
| Export metadata | `idleleo --lang en metadata export --out <file> --json` |
| Recover deployment | `idleleo --lang en recover --json` |
| Uninstall (keeps preserved config) | `idleleo --lang en uninstall --json` |
| Uninstall and purge managed state | `idleleo --lang en uninstall --purge --json` |

Notes:
- `backup restore` reverts managed state; never run without a fresh backup and explicit user consent.
- `uninstall` and `backup restore` are destructive: confirm twice with the user and show which paths/config are kept (`--purge` removes preserved config).

## Config Generation (read-only)

| Task | Command |
|---|---|
| Render a config without installing | `idleleo --lang en xray generate --mode reality --domain example.com --out /tmp/xray.generated.json --json` |