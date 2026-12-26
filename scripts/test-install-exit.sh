#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$(mktemp -d)"
cleanup() {
  rm -f -- "$fixture/install.sh" "$fixture/.env" "$fixture/actions" "$fixture/output" \
    "$fixture/bin/node" "$fixture/bin/npm" "$fixture/bin/ollama" "$fixture/bin/openclaw"
  rmdir -- "$fixture/bin" "$fixture"
}
mkdir "$fixture/bin"
trap cleanup EXIT
cp "$ROOT/install.sh" "$fixture/install.sh"
cat > "$fixture/.env" <<'ENV'
OPENCLAW_BIND=127.0.0.1
OPENCLAW_LOCAL_MODEL=ollama/fixture:local
ENV

cat > "$fixture/bin/node" <<'NODE'
#!/usr/bin/env bash
[[ "$1" == "-p" ]] || exit 2
printf '%s\n' 22
NODE
for tool in npm ollama openclaw; do
  cat > "$fixture/bin/$tool" <<'TOOL'
#!/usr/bin/env bash
if [[ "${0##*/}" == "openclaw" && "${1:-}" == "--version" ]]; then
  printf '%s\n' 'fixture-version'
else
  printf '%s %s\n' "${0##*/}" "$*" >> "$ACTION_LOG"
fi
TOOL
done
chmod +x "$fixture/bin/"*

run_fixture() {
  env -i PATH="$fixture/bin:/usr/bin:/bin" HOME="$fixture" \
    ACTION_LOG="$fixture/actions" bash "$fixture/install.sh" "$@"
}

if ! run_fixture > "$fixture/output" 2>&1; then
  cat "$fixture/output" >&2
  echo "Successful stubbed install did not return exit 0" >&2
  exit 1
fi
expected=$'npm install -g openclaw\nollama pull fixture:local\nopenclaw onboard'
[[ "$(cat "$fixture/actions")" == "$expected" ]]
: > "$fixture/actions"
run_fixture --dry-run > "$fixture/output" 2>&1
[[ ! -s "$fixture/actions" ]]
grep -q 'Dry-run only' "$fixture/output"
echo "Installer exits successfully; dry-run performs no stubbed changes."
