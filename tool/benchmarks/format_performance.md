# Fixed formatter optimisation study

## Method

Compared published 6.3.1 source `a5a537b`, corrected main after #33/#34/#35
`ba962f9`, and the whole-digit-run optimisation. Dart SDK 3.13.5, Node
24.24.0, Linux x64 AMD Ryzen 7 3700X, single logical CPU (6). Source copies
differ only in code and alias package names; one consumer resolves identical
hosted dependencies (Decimal 3.3.0, Intl 0.20.3). Preconstructed amounts and
pattern strings, no I/O in timing loops, observable checksums. Outputs
checked against corrected main before timing; all optimised fixtures match.
Old 6.3.1 grouping/padding output is wrong in several workloads; those
comparisons are labelled and are **not** equivalent-work speed comparisons.

Warmup 18,000 operations per variant and case; 21 rotating/reversed
repetitions of 5,000 calls on actual native AOT and WASM. JS uses 24,000
warmup, 11 repetitions of 20,000. The grouped JS check separately uses
60,000 warmup and 15 alternating repetitions of 100,000 calls to reduce
the milliseconds timer quantisation.

## Observations and selected approach

Dart VM CPU sampling (200 µs) on corrected main recorded 32,702 samples.
Within the tagged workload, leaf String.+ accounted for 68.4% small,
67.4% long and 78.0% padding. Integer formatting inclusive 42–60%;
fraction formatting 11–36%. These are JIT profiling observations,
not AOT timing estimates. Avoid per-digit string allocations: direct
separator scans and ungrouped whole digits/padding; prepend whole integer
runs, write whole fraction/zero runs. No cache and no runtime-specific
branch. An initial list/reverse-join strategy substantially improved AOT
but regressed grouped JS by up to 29%, so it was rejected. Retaining the
old grouped loop was safe but barely improved long grouped native output.
The selected whole-run prepend achieves better cross-runtime balance.

## Three-way exact-source benchmark

Percentages are paired median change in time/op (negative is faster).
The final code was recompiled with all three variants in one process.
Rows with output changes on the published baseline are marked †.

| Workload | AOT vs corrected | JS vs corrected | WASM vs corrected | AOT vs published | JS vs published | WASM vs published |
|---|---:|---:|---:|---:|---:|---:|
| plain small | -44.7% | -7.1% | -17.8% | -45.3% | -9.1% | -20.0% |
| plain optional | -42.3% | -9.1% | -21.0% | -42.6% | -9.1% | -22.2% |
| plain padded | -57.4% | -6.7% | -24.3% | -56.9% | -6.7% | -26.5% |
| short group | -30.6% | +0.0% | -11.4% | -28.8% | +0.0% | -6.5% |
| standard group † | -25.8% | +0.0% | -2.0% | -21.0% | +0.0% | -0.3% |
| indian group † | -25.4% | +4.3% | -2.8% | -14.3% | +9.1% | +2.6% |
| inverted group † | -24.2% | +0.0% | +3.6% | -19.4% | +0.0% | +5.9% |
| integer group padding † | -30.0% | -6.7% | -10.7% | -1.4% | +16.7% | +18.5% |
| fraction group padding † | -47.1% | +0.0% | -12.5% | -27.4% | +9.1% | -0.5% |
| fraction group exact † | -45.0% | -7.7% | -18.2% | -43.1% | -7.7% | -18.1% |
| long plain | -63.1% | -7.2% | -32.3% | -64.5% | -6.3% | -35.6% |
| long group † | -22.7% | +0.9% | -7.3% | +0.4% | +3.6% | -2.2% |
| scale30 plain | -70.5% | -14.3% | -43.2% | -70.0% | -14.3% | -43.8% |
| varied no group | -54.1% | -8.7% | -24.7% | -55.3% | -4.5% | -27.2% |
| varied with group † | -38.5% | +0.0% | -14.8% | -28.2% | +4.5% | -8.9% |

## Longer grouped JavaScript confirmation

The shorter JavaScript runs use a coarse clock. The independent longer
two-variant test (corrected main vs selected implementation, 100k calls ×
15, paired alternating order) gives the following paired medians and IQR:

| Workload | Median | IQR |
|---|---:|---:|
| short group | -15.8% | -15.8% to -13.2% |
| standard group | -5.5% | -8.8% to -5.4% |
| indian group | -2.6% | -3.4% to -1.7% |
| inverted group | -3.6% | -3.6% to -1.9% |
| integer group padding | -8.1% | -9.5% to -8.1% |
| long group | -1.6% | -3.0% to +0.9% |
| varied with group | -5.8% | -6.6% to -5.0% |


The longer five-scenario WASM check (100k calls × 21 alternating rounds)
also resolves the apparent inverted-group variability:

| Workload | Median | IQR |
|---|---:|---:|
| inverted group | -3.5% | -3.6% to -3.1% |
| standard group | -8.7% | -9.0% to -7.9% |
| indian group | -11.9% | -12.4% to -11.5% |
| short group | -17.0% | -17.5% to -16.8% |
| plain small | -17.6% | -17.9% to -17.3% |

These timings are indicative, not general throughput guarantees. A
small variation in the clock or scheduling is not a meaningful regression.
The native improvements were substantial and consistent; longer JS
grouped timings removed apparent coarse-timer regressions.

## Correctness and retained memory

The 27,488 valid-pattern oracle checks (including exact numeric round trips
after truncation), 91 native unit tests, fatal-info analysis, actual VM/JS/
WASM runtime checks, and a Dart 3.9.4 consumer all passed. A separate
98,400-case per-runtime exact differential compares corrected main with
the new implementation (including deterministic malformed/unsupported
patterns, exceptions, sign/scale boundaries and large values). No
difference was found. The latter is a compatibility check, not an
endorsement of undefined pattern semantics.

A JIT retained-memory check forced collection before and after 500,000
common or 300,000 large-format calls. Retained heaps were about 6.8 MB
in both implementations; growth was comparable (about 5–7 KB). Instantaneous
heap/allocation class statistics did not reliably measure total transient
allocation traffic, so no quantitative allocation-byte reduction is claimed.
No cache or monetary data retention is introduced.

Reproduce source-alias benchmark and differential from the repository:

```sh
CPU=6 FOCUSED_JS=1 FOCUSED_WASM=1 bash tool/benchmarks/run_format_study.sh a5a537b ba962f9 HEAD
```

The script creates an isolated temporary directory and emits raw JSON
timings; it does not alter the checkout or publish. A Linux system with
Dart, Node supporting dart2wasm and eligible CPU affinity is required.
The exact local study dependency resolutions/SDK above are provided for
comparison; the script resolves matching dependencies for all variants
together.
