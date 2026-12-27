#!/usr/bin/env bash
# Compare exact source trees with identical hosted dependencies. No checkout
# changes, and no publishing. Usage: run_format_study.sh BASE CORRECTED OPTIMIZED
set -euo pipefail
[[ $# == 3 ]] || { echo "Usage: $0 BASE CORRECTED OPTIMIZED" >&2; exit 2; }
root=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
sources="$root/tool/benchmarks"
study=$(mktemp -d)
echo "Study results and source snapshots: $study"
for variant in base current prepend; do
  case "$variant" in base) ref=$1;; current) ref=$2;; prepend) ref=$3;; esac
  mkdir "$study/$variant"
  git -C "$root" archive "$ref" | tar -x -C "$study/$variant"
  sed -i "s/^name: fixed$/name: fixed_perf_$variant/" "$study/$variant/pubspec.yaml"
  sed "s/VARIANT/$variant/g" "$sources/format_cases.dart.template" > "$study/${variant}_cases.dart"
done
cd "$study"
cat > pubspec.yaml <<'YAML'
name: paired_fixed_perf
environment:
  sdk: '>=3.9.0 <4.0.0'
dependencies:
  fixed_perf_base:
    path: base
  fixed_perf_current:
    path: current
  fixed_perf_prepend:
    path: prepend
YAML
cp "$sources/format_benchmark.dart.template" benchmark.dart
cp "$sources/format_differential.dart.template" differential.dart
dart pub get
run=()
if [[ -n "${CPU:-}" ]]; then run=(taskset -c "$CPU"); fi
dart compile exe benchmark.dart -o bench
"${run[@]}" ./bench > native.json
dart compile js -DCOUNT=20000 -DREPS=11 -DWARM=24000 benchmark.dart -o bench.js
"${run[@]}" node bench.js > js.json
if [[ "${FOCUSED_JS:-0}" == 1 ]]; then
  cp "$sources/format_grouped_js_benchmark.dart.template" focused.dart
  dart compile js -DCOUNT=100000 -DREPS=15 -DWARM=60000 focused.dart -o focused.js
  "${run[@]}" node focused.js > focused-js.json
fi
dart compile wasm benchmark.dart -o bench.wasm
cat > run.mjs <<'JS'
import {readFile} from 'node:fs/promises';
import {compile} from './bench.mjs';
const wasm=await readFile(new URL('./bench.wasm',import.meta.url));
const app=await (await compile(wasm)).instantiate({});
app.invokeMain();
JS
"${run[@]}" node run.mjs > wasm.json
if [[ "${FOCUSED_WASM:-0}" == 1 ]]; then
  cp "$sources/format_grouped_wasm_benchmark.dart.template" focused-wasm.dart
  dart compile wasm -DCOUNT=100000 -DREPS=21 -DWARM=60000 focused-wasm.dart -o focused-wasm.wasm
  sed 's/bench/focused-wasm/g' run.mjs > focused-wasm-run.mjs
  "${run[@]}" node focused-wasm-run.mjs > focused-wasm.json
fi
dart run differential.dart
dart compile js differential.dart -o diff.js
node diff.js
dart compile wasm differential.dart -o diff.wasm
sed 's/bench/diff/g' run.mjs > diff-run.mjs
node diff-run.mjs
