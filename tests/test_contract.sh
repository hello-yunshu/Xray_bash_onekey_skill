#!/usr/bin/env bash
# Xray_bash_onekey_skill (Go-only branch) — Contract Test. No network, no Go.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FIXTURE="${ROOT}/assets/capabilities.fixture.json"
fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok - $*"; }

for f in SKILL.md README.md references/install.md references/commands.md references/overlay-cookbook.md \
  references/exit-codes.md references/checklist.md references/troubleshooting.md \
  references/migration-from-bash.md assets/capabilities.fixture.json tests/update_capabilities_fixture.sh; do
  [ -s "${ROOT}/${f}" ] || fail "missing or empty file: ${f}"
done
pass "required files present"

SKILL="${ROOT}/SKILL.md"
require_skill() { grep -qF -- "$1" "${SKILL}" || fail "SKILL.md missing $2: $1"; }
require_skill '--lang en' 'lang flag'
require_skill '--json' 'machine-readable flag'
require_skill 'capabilities --json' 'capabilities probe'
require_skill 'older Go manager' 'runtime degradation path'
require_skill 'xray config validate' 'validate command'
require_skill 'xray config diff' 'diff command'
require_skill 'xray config apply' 'apply command'
require_skill '--from-overlay' 'from-overlay command'
require_skill '--allow-non-loopback' 'non-loopback guard'
require_skill '--dry-run' 'dry-run preview'
require_skill '--accept' 'rebaseline accept flag'
require_skill 'Never hand-edit' 'no hand-edit rule'
require_skill 'explicit user approval' 'rebaseline approval rule'
require_skill 'Fresh host' 'router: fresh host'
require_skill 'Go-managed install' 'router: Go-managed'
require_skill 'Bash-managed install' 'router: Bash-managed'
require_skill 'references/install.md' 'install reference link'
require_skill 'references/commands.md' 'commands reference link'
require_skill 'references/overlay-cookbook.md' 'overlay cookbook link'
require_skill 'references/exit-codes.md' 'exit codes link'
require_skill 'references/checklist.md' 'checklist link'
require_skill 'references/troubleshooting.md' 'troubleshooting link'
require_skill 'references/migration-from-bash.md' 'migration reference link'
pass "SKILL.md required assertions present"

while IFS= read -r pattern; do
  [ -n "${pattern}" ] || continue
  if grep -rqF -- "${pattern}" "${ROOT}/SKILL.md" "${ROOT}/references" "${ROOT}/README.md"; then
    fail "forbidden pattern found in docs: ${pattern}"
  fi
done <<'PATTERNS'
cat /etc/idleleo/conf/xray/config.json
echo $UUID
echo "$UUID"
systemctl edit xray
curl | bash
curl | sh
PATTERNS
pass "no forbidden patterns in docs"

python3 - "${ROOT}" "${FIXTURE}" <<'PY'
import json, re, shlex, sys
from pathlib import Path
root = Path(sys.argv[1])
fixture = json.loads(Path(sys.argv[2]).read_text(encoding='utf-8'))
errors = []
def check(cond, msg):
    if not cond:
        errors.append("fixture invariant: " + msg)

check(fixture.get('schemaVersion') == 1, "schemaVersion must be 1")
check(fixture.get('binary') == 'idleleo', "binary must be idleleo")
cmds = fixture.get('commands') or []
check(len(cmds) == 160, f"command count must be 160 (152 existing + 6 overlay + help/version), got {len(cmds)}")
by_path = {c.get('path'): c for c in cmds}
for path in ('capabilities', 'xray config validate', 'xray config diff', 'xray config apply',
             'xray config overlay show', 'xray config rebaseline', 'help', 'version'):
    check(path in by_path, f"missing command path {path!r}")
for path, mutating in (('capabilities', False), ('xray config validate', False), ('xray config diff', False),
                       ('xray config overlay show', False), ('xray config apply', True),
                       ('xray config rebaseline', True), ('xray config edit', True)):
    entry = by_path.get(path, {})
    check(entry.get('mutating') is mutating, f"{path!r} mutating must be {mutating}")
    check(isinstance(entry.get('flags'), list), f"{path!r} flags must be a list")
apply_flags = by_path.get('xray config apply', {}).get('flags', [])
check('--dry-run' in apply_flags, "xray config apply must advertise --dry-run")
check('--from-overlay' in apply_flags, "xray config apply must advertise --from-overlay")
check('--yes' not in apply_flags, "xray config apply has no --yes flag in the Go contract")
check('--accept' in by_path.get('xray config rebaseline', {}).get('flags', []), "rebaseline must advertise --accept")

config = fixture.get('config') or {}
check(config.get('runtimeConfig') == '/etc/idleleo/conf/xray/config.json', "runtimeConfig path")
check(config.get('overlayFile') == '/etc/idleleo/conf/xray/overlay.json', "overlayFile path")
check(config.get('manifestFile') == '/etc/idleleo/conf/xray/manifest.json', "manifestFile path")
check(config.get('metadataFile') == '/etc/idleleo/v1/metadata.json', "metadataFile path")
check(config.get('ownership') == 'managed', "default ownership")
check(config.get('reservedInboundTags') == ['VLESS-Reality-in', 'VLESS-ws-in', 'VLESS-gRPC-in', 'VLESS-xhttp-in', 'api'],
      f"reservedInboundTags must match generator tags (F9), got {config.get('reservedInboundTags')}")
check(config.get('reservedOutboundTags') == ['direct', 'blocked'], "reservedOutboundTags")
check(config.get('reservedPorts') == [9403, 9404, 9443, 9444], "reservedPorts")
check(config.get('allowedKeys') == ['dns', 'routing', 'outbounds', 'inbounds', 'log', 'policy',
                                    'observatory', 'burstObservatory', 'fakedns', 'reverse',
                                    'metrics', 'browserForwarder'], "allowedKeys")
check(config.get('forbiddenKeys') == ['api', 'stats', 'transport'], "forbiddenKeys")
check(config.get('overlaySchemaVersion') == 1, "overlaySchemaVersion")
ec = fixture.get('exitCodes') or {}
for name, code in (('ok', 0), ('usage', 2), ('notFound', 3), ('corrupt', 4), ('permission', 6),
                   ('locked', 7), ('conflict', 7), ('validation', 8), ('service', 9), ('rollback', 10)):
    check(ec.get(name) == code, f"exitCodes[{name}] must be {code}")
global_flags = set()
for g in fixture.get('globalFlags') or []:
    if isinstance(g, str):
        global_flags.add(g.lstrip('-').split()[0])
    elif isinstance(g, dict) and isinstance(g.get('name'), str):
        global_flags.add(g['name'].lstrip('-'))
check({'root', 'lang', 'json', 'help', 'version'} <= global_flags, "globalFlags incomplete")

def check_command(candidate, where):
    try:
        tokens = shlex.split(candidate, comments=False, posix=True)
    except ValueError as exc:
        errors.append(f"cannot tokenize `{candidate}`: {exc}")
        return
    if not tokens or tokens[0] != 'idleleo':
        return
    i = 1
    while i < len(tokens) and tokens[i].startswith('-'):
        t = tokens[i]
        name = t.lstrip('-').split('=', 1)[0]
        if name in ('lang', 'root') and '=' not in t:
            i += 2
            continue
        if name in ('json', 'help'):
            i += 1
            continue
        errors.append(f"{where}: global flag `{t}` used before command in `{candidate}`")
        return
    best, words, j = None, [], i
    while j < len(tokens) and not tokens[j].startswith('-'):
        words.append(tokens[j])
        p = ' '.join(words)
        if p in by_path:
            best = p
        j += 1
    if best is None:
        if words:
            errors.append(f"{where}: unknown idleleo command in `{candidate}`")
        return
    k = i + len(best.split(' '))
    allowed = {f.lstrip('-').split()[0] for f in by_path[best]['flags']} | global_flags | {'json', 'help'}
    while k < len(tokens):
        t = tokens[k]
        if t.startswith('--'):
            name = t.lstrip('-').split('=', 1)[0]
            if name not in allowed:
                errors.append(f"{where}: flag `--{name}` not valid for `{best}` in `{candidate}`")
        elif t.startswith('-') and t != '-' and not re.match(r'^-\d', t):
            errors.append(f"{where}: single-dash flag `{t}` in `{candidate}` (use --name)")
        k += 1

docs = [root / 'SKILL.md', root / 'README.md'] + sorted((root / 'references').glob('*.md'))
checked = 0
for doc in docs:
    text = doc.read_text(encoding='utf-8')
    rel = doc.relative_to(root)
    in_fence = False
    for lineno, line in enumerate(text.splitlines(), 1):
        s = line.strip()
        if s.startswith('```'):
            in_fence = not in_fence
            continue
        segs = [s] if in_fence else re.findall(r'`([^`\n]+)`', line)
        for seg in segs:
            if not seg.startswith('idleleo '):
                continue
            for part in re.split(r'\s*(?:&&|\|\||\||;)\s*', seg):
                part = part.strip()
                if part.startswith('idleleo '):
                    checked += 1
                    check_command(part, f"{rel}:{lineno}")

allowed_keys = set(config.get('allowedKeys') or [])
cookbook = (root / 'references/overlay-cookbook.md').read_text(encoding='utf-8')
blocks = re.findall(r'```json\n(.*?)```', cookbook, re.S)
if len(blocks) < 6:
    errors.append(f"overlay-cookbook.md must contain at least 6 JSON templates, found {len(blocks)}")
for idx, block in enumerate(blocks, 1):
    try:
        obj = json.loads(block)
    except json.JSONDecodeError as exc:
        errors.append(f"overlay-cookbook.md json block #{idx} invalid: {exc}")
        continue
    if not isinstance(obj, dict) or not obj:
        errors.append(f"overlay-cookbook.md json block #{idx} must be a non-empty overlay object")
        continue
    bad = sorted(set(obj) - allowed_keys)
    if bad:
        errors.append(f"overlay-cookbook.md json block #{idx} uses non-overlay keys: {bad}")
    for key in config.get('forbiddenKeys') or []:
        if key in obj:
            errors.append(f"overlay-cookbook.md json block #{idx} uses forbidden key {key!r}")

all_text = "\n".join(d.read_text(encoding='utf-8') for d in docs)
for cmd in ('capabilities', 'xray config validate', 'xray config diff', 'xray config apply',
            'xray config overlay show', 'xray config rebaseline'):
    if cmd not in all_text:
        errors.append(f"command not documented anywhere: {cmd}")
skill_text = (root / 'SKILL.md').read_text(encoding='utf-8')
if 'capabilities --json' not in skill_text:
    errors.append("SKILL.md must probe capabilities --json before overlay flows")
if 'older Go manager' not in skill_text:
    errors.append("SKILL.md must describe the fallback when capabilities is unavailable (older Go manager)")

if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print("ok - fixture invariants: 160 commands, reserved names and paths match the Go contract")
print(f"ok - command vocabulary checked across {checked} invocations")
print(f"ok - {len(blocks)} overlay JSON templates valid and key-restricted")
PY
pass "Go contract tests"
