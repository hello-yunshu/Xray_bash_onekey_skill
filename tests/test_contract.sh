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
require_skill '--yes' 'explicit confirmation flag'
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
gen = fixture.get('generatedFrom') or {}
check(gen.get('repo') == 'hello-yunshu/Xray_bash_onekey', "generatedFrom.repo")
check(isinstance(gen.get('commit'), str) and re.fullmatch(r'[0-9a-f]{40}', gen['commit'] or ''), "generatedFrom.commit must be a 40-char lowercase hex SHA")
check(isinstance(gen.get('date'), str) and re.fullmatch(r'\d{4}-\d{2}-\d{2}', gen.get('date') or ''), "generatedFrom.date must be YYYY-MM-DD")
binary = fixture.get('binary') or {}
check(isinstance(binary, dict) and binary.get('name') == 'idleleo', "binary must be an object {name: idleleo, version}")
check(isinstance(binary.get('version'), str) and bool(binary.get('version')), "binary.version must be non-empty")
check(gen.get('version') == binary.get('version'), "generatedFrom.version must equal binary.version")

cmds = fixture.get('commands') or []
check(len(cmds) == 160, f"command count must be 160 (152 existing + 6 overlay + help/version), got {len(cmds)}")
by_path = {}
for c in cmds:
    path = c.get('path')
    check(isinstance(path, str) and path not in by_path, f"command path must be a unique string: {path!r}")
    by_path[path] = c
for path in ('capabilities', 'xray config validate', 'xray config diff', 'xray config apply',
             'xray config overlay show', 'xray config rebaseline', 'help', 'version'):
    check(path in by_path, f"missing command path {path!r}")
for path, mutating in (('capabilities', False), ('xray config validate', False), ('xray config diff', False),
                       ('xray config overlay show', False), ('xray config apply', True),
                       ('xray config rebaseline', True), ('xray config edit', True)):
    entry = by_path.get(path, {})
    check(entry.get('mutating') is mutating, f"{path!r} mutating must be {mutating}")
    flags = entry.get('flags')
    check(isinstance(flags, list), f"{path!r} flags must be a list of {{name,type}} objects")
    names = []
    for f in flags or []:
        check(isinstance(f, dict) and set(f) == {'name', 'type'}, f"{path!r} flag entries must have exactly name/type: {f!r}")
        check(isinstance(f.get('name'), str) and f['name'] and not f['name'].startswith('-'), f"{path!r} flag name must be bare (no -- prefix): {f!r}")
        check(f.get('type') in ('bool', 'value'), f"{path!r} flag type must be bool or value: {f!r}")
        names.append(f['name'])
    check(len(names) == len(set(names)), f"{path!r} flags contain duplicates: {names}")
    check(names == sorted(names), f"{path!r} flags must be sorted by name: {names}")
    check(entry.get('supportsJson') in (True, False) and entry.get('supportsDryRun') in (True, False), f"{path!r} supports* must be booleans")

def flag_map(path):
    return {f['name']: f['type'] for f in by_path.get(path, {}).get('flags', [])}

apply_flags = flag_map('xray config apply')
check(apply_flags.get('dry-run') == 'bool', "xray config apply must advertise --dry-run:bool")
check(apply_flags.get('from-overlay') == 'bool', "xray config apply must advertise --from-overlay:bool")
check(apply_flags.get('yes') == 'bool', "xray config apply must advertise --yes:bool")
check(apply_flags.get('file') == 'value', "xray config apply must advertise --file:value")
rebaseline_flags = flag_map('xray config rebaseline')
check(rebaseline_flags.get('accept') == 'bool', "rebaseline must advertise --accept:bool")
check(rebaseline_flags.get('yes') == 'bool', "rebaseline must advertise --yes:bool")
for path in ('backup recover', 'update nginx', 'update xray', 'xray reinstall'):
    if path in by_path:
        names = [f['name'] for f in by_path[path]['flags']]
        check(len(names) == len(set(names)), f"{path!r} must not duplicate flags (e.g. --json): {names}")

config = fixture.get('config') or {}
check(config.get('configPath') == '/etc/idleleo/conf/xray/config.json', "configPath must be /etc/idleleo/conf/xray/config.json")
check(config.get('overlayPath') == '/etc/idleleo/conf/xray/overlay.json', "overlayPath must be /etc/idleleo/conf/xray/overlay.json")
check(config.get('manifestPath') == '/etc/idleleo/conf/xray/manifest.json', "manifestPath must be /etc/idleleo/conf/xray/manifest.json")
check(config.get('metadataPath') == '/etc/idleleo/v1/metadata.json', "metadataPath must be /etc/idleleo/v1/metadata.json")
check(config.get('ownership') == 'managed', "default ownership")
check(config.get('reservedInboundTags') == ['VLESS-Reality-in', 'VLESS-ws-in', 'VLESS-gRPC-in', 'VLESS-xhttp-in', 'api'],
      f"reservedInboundTags must match generator tags, got {config.get('reservedInboundTags')}")
check(config.get('reservedOutboundTags') == ['direct', 'blocked'], "reservedOutboundTags")
check(config.get('reservedPorts') == [9403, 9404, 9443, 9444], "reservedPorts")
check(config.get('allowedKeys') == ['dns', 'routing', 'outbounds', 'inbounds', 'log', 'policy',
                                    'observatory', 'burstObservatory', 'fakedns', 'reverse',
                                    'metrics', 'browserForwarder'], "allowedKeys")
check(config.get('forbiddenKeys') == ['api', 'stats', 'transport'], "forbiddenKeys")
check(config.get('mergeRules') == {
    'routing.rules': 'append-before-fallback', 'outbounds': 'append',
    'inbounds': 'append', 'dns': 'shallow-merge'}, "mergeRules")
check(config.get('overlaySchemaVersion') == 1, "overlaySchemaVersion")

ec = fixture.get('exitCodes') or {}
expected_exit = {
    '0': 'ok', '1': 'error', '2': 'usage-or-unconfirmed', '3': 'not-found',
    '4': 'corrupt', '5': 'schema-too-new', '6': 'permission',
    '7': 'conflict-drift-or-managed-violation', '8': 'validation-failed',
    '9': 'service-failed', '10': 'recovery-failed', '12': 'unsupported', '13': 'io-error'}
check(ec == expected_exit, f"exitCodes must be the 13-key string map, got {ec}")

global_flags = fixture.get('globalFlags') or []
check(global_flags == [{'name': 'root', 'type': 'value'}, {'name': 'lang', 'type': 'value'},
                       {'name': 'json', 'type': 'bool'}], f"globalFlags must be root/lang/json objects, got {global_flags}")
global_names = {g['name'] for g in global_flags}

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
    allowed = {f['name'] for f in by_path[best]['flags']} | global_names
    used = set()
    while k < len(tokens):
        t = tokens[k]
        if t.startswith('--'):
            name = t.lstrip('-').split('=', 1)[0]
            used.add('--' + name)
            if name not in allowed:
                errors.append(f"{where}: flag `--{name}` not valid for `{best}` in `{candidate}`")
        elif t.startswith('-') and t != '-' and not re.match(r'^-\d', t):
            errors.append(f"{where}: single-dash flag `{t}` in `{candidate}` (use --name)")
        k += 1
    if best == 'xray config apply' and '--dry-run' not in used and '--yes' not in used:
        errors.append(f"{where}: non-dry-run `xray config apply` must carry --yes in `{candidate}`")
    if best == 'xray config rebaseline':
        for required in ('--accept', '--yes'):
            if required not in used:
                errors.append(f"{where}: `xray config rebaseline` must carry {required} in `{candidate}`")

docs = [root / 'SKILL.md', root / 'README.md'] + sorted((root / 'references').glob('*.md'))
checked = 0
apply_yes, rebaseline_yes = 0, 0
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
            if not seg.startswith('idleleo ') and seg != 'idleleo':
                continue
            for part in re.split(r'\s*(?:&&|\|\||\||;)\s*', seg):
                part = part.strip()
                if part.startswith('idleleo '):
                    checked += 1
                    before = len(errors)
                    check_command(part, f"{rel}:{lineno}")
                    if len(errors) == before:
                        if 'xray config apply' in part and '--yes' in part:
                            apply_yes += 1
                        if 'xray config rebaseline' in part and '--accept' in part and '--yes' in part:
                            rebaseline_yes += 1
check(checked > 0, "no idleleo command invocations were checked in docs")
check(apply_yes >= 1, "docs must show at least one `xray config apply ... --yes` invocation")
check(rebaseline_yes >= 1, "docs must show at least one `xray config rebaseline --accept --yes ...` invocation")
check('--yes' not in (root / 'SKILL.md').read_text(encoding='utf-8') or 'not accept' not in (root / 'SKILL.md').read_text(encoding='utf-8'), "SKILL.md still claims apply/rebaseline reject --yes")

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
for needle, why in (
    ('capabilities --json', 'must probe capabilities --json before overlay flows'),
    ('older Go manager', 'must describe the fallback when capabilities is unavailable (older Go manager)'),
    ('exitCodes', 'must point at the top-level exitCodes map'),
    ('flags[].name', 'must point at commands[].flags[].name/type'),
    ('config ownership is manual', 'must document manual ownership rejection'),
    ('exit `12`', 'must document relay/tls-direct exit 12'),
    ('checkedWith=unavailable', 'must document validate fail-closed exit 8'),
    ('overlay-invalid', 'must document corrupt overlay show warnings'),
):
    if needle not in skill_text:
        errors.append(f"SKILL.md {why}: missing {needle!r}")

if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print("ok - fixture invariants: 160 commands, generatedFrom metadata, flag objects, 13 exit codes, mergeRules and paths match the Go contract")
print(f"ok - command vocabulary checked across {checked} invocations (apply --yes: {apply_yes}, rebaseline --accept --yes: {rebaseline_yes})")
print(f"ok - {len(blocks)} overlay JSON templates valid and key-restricted")
PY
pass "Go contract tests"
