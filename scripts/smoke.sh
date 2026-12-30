#!/usr/bin/env bash
# A black-box, native CLI smoke test. Python 3 is used only for independent validation.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
moon build --target native >/dev/null
exe="_build/native/debug/build/cmd/main/main.exe"
# Latest MoonBit may use a different extension on non-Windows platforms.
if [[ ! -x "$exe" ]]; then
  exe="_build/native/debug/build/cmd/main/main"
fi
if [[ ! -x "$exe" ]]; then
  echo "CLI executable not found after build" >&2
  exit 1
fi
"$exe" "$(cat examples/classroom.json)" > "$tmp/classroom.json"
"$exe" "$(cat examples/banquet40.json)" > "$tmp/banquet40.json"
set +e
"$exe" "$(cat examples/unsatisfiable.json)" > "$tmp/unsatisfiable.json"
infeasible=$?
"$exe" "$(cat examples/classroom.json)" 0 > "$tmp/budget.json"
budget=$?
"$exe" '{invalid' > "$tmp/invalid.json"
invalid=$?
set -e
test "$infeasible" -eq 3
test "$budget" -eq 4
test "$invalid" -eq 2
python3 - "$tmp" <<'PY'
import collections, json, pathlib, sys
root=pathlib.Path(sys.argv[1])
def load(p): return json.loads(pathlib.Path(p).read_text())
for name in ['classroom','banquet40']:
    p=load(f'examples/{name}.json')
    r=load(root/f'{name}.json')
    assert r['status']=='solved', r
    assigned={a['person']:a['group'] for a in r['assignments']}
    assert len(assigned)==len(r['assignments'])==len(p['people'])
    assert set(assigned)==set(p['people'])
    cap={g['id']:g['capacity'] for g in p['groups']}
    counts=collections.Counter(assigned.values())
    assert all(g in cap and k<=cap[g] for g,k in counts.items())
    assert all(assigned[x['a']]==assigned[x['b']] for x in p['together'])
    assert all(assigned[x['a']]!=assigned[x['b']] for x in p['apart'])
    assert all(assigned[x['person']]==x['group'] for x in p['fixed'])
    print(f'{name}: {len(assigned)} people, {dict(counts)}, {r["explored"]} search branches')
for name, status in [('unsatisfiable','infeasible'),('budget','budget_exceeded'),('invalid','invalid_input')]:
    r=load(root/f'{name}.json')
    assert r['status']==status
    assert r['assignments']==[]
    print(f'{name}: {status} ({r["diagnostics"][0]["code"]})')
PY
