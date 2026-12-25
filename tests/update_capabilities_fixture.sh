#!/usr/bin/env bash
#
# Regenerate assets/capabilities.fixture.json from a live idleleo Go binary.
#
# The binary must implement `capabilities --json`. Until the Go manager ships
# that command, this script fails with a clear message; the checked-in fixture
# is the contract baseline for the target state.
#
# Usage: tests/update_capabilities_fixture.sh /path/to/idleleo [40-hex-commit]
# No network access is performed; the binary is taken from the local path or
# $IDLELEO_BIN. The optional commit (or $GENERATED_FROM_COMMIT) is recorded in
# the top-level generatedFrom metadata together with the Go repo, date and
# the version reported by the binary itself.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FIXTURE="${ROOT}/assets/capabilities.fixture.json"
BIN="${1:-${IDLELEO_BIN:-}}"
COMMIT="${2:-${GENERATED_FROM_COMMIT:-}}"

if [ -z "${BIN}" ]; then
  echo "usage: $0 /path/to/idleleo (or set IDLELEO_BIN)" >&2
  exit 2
fi
if [ ! -x "${BIN}" ]; then
  echo "error: ${BIN} is not an executable file" >&2
  exit 1
fi
if [ -n "${COMMIT}" ] && ! printf '%s' "${COMMIT}" | grep -Eq '^[0-9a-f]{40}$'; then
  echo "error: commit must be a 40-character lowercase hex SHA (got: ${COMMIT})" >&2
  exit 2
fi
command -v python3 >/dev/null 2>&1 || { echo "error: python3 is required" >&2; exit 1; }

tmp="$(mktemp)"

errfile="$(mktemp)"
trap 'rm -f "${tmp}" "${errfile}"' EXIT
if ! "${BIN}" --lang en capabilities --json >"${tmp}" 2>"${errfile}"; then
  echo "error: '${BIN} --lang en capabilities --json' failed; this binary does not implement the capabilities contract yet." >&2
  cat "${errfile}" >&2
  exit 1
fi

python3 - "${tmp}" "${FIXTURE}" "${COMMIT}" "${GENERATED_FROM_DATE:-$(date -u +%F)}" <<'PY'
import json
import sys
from pathlib import Path

raw = Path(sys.argv[1]).read_text(encoding='utf-8')
try:
    data = json.loads(raw)
except json.JSONDecodeError as exc:
    print(f"error: capabilities output is not valid JSON: {exc}", file=sys.stderr)
    sys.exit(1)

if not isinstance(data, dict) or not isinstance(data.get('commands'), list) or not data['commands']:
    print("error: capabilities JSON must contain a non-empty 'commands' array", file=sys.stderr)
    sys.exit(1)
for idx, command in enumerate(data['commands']):
    if not isinstance(command, dict) or not isinstance(command.get('path'), str) or not isinstance(command.get('flags'), list):
        print(f"error: commands[{idx}] must have string 'path' and array 'flags'", file=sys.stderr)
        sys.exit(1)

commit = sys.argv[3]
if commit:
    binary = data.get('binary') or {}
    if not isinstance(binary, dict) or not isinstance(binary.get('version'), str) or not binary['version']:
        print("error: capabilities JSON must contain binary.version before metadata can be recorded", file=sys.stderr)
        sys.exit(1)
    data = {
        'schemaVersion': data.get('schemaVersion'),
        'generatedFrom': {
            'repo': 'hello-yunshu/Xray_bash_onekey',
            'commit': commit,
            'date': sys.argv[4],
            'version': binary['version'],
        },
        **{k: v for k, v in data.items() if k != 'schemaVersion'},
    }

Path(sys.argv[2]).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding='utf-8')
print(f"wrote {len(data['commands'])} commands to {sys.argv[2]}")
PY

if command -v sha256sum >/dev/null 2>&1; then
  sha256sum "${FIXTURE}"
elif command -v shasum >/dev/null 2>&1; then
  shasum -a 256 "${FIXTURE}"
fi

echo "Review the diff, run 'bash tests/test_contract.sh', then commit the fixture."