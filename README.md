# neoc-ci-metrics

JSON CI health metrics for package pipelines, written in Luau and run using NeoC. The native package release embeds the exact-commit CI snapshot in `neoc-health-v1.json`, and the catalogue reads that release asset. The former SVG README dashboards are deprecated and this repository no longer produces them.

Consumes the existing native-module kit reports, without rerunning benchmarks or modifying validation gates. Feature coverage and unit coverage are independent. Benchmark timings are the median of the kit's samples, in microseconds, and each platform records the runtime and workload fingerprint so consumers compare only the same operation, architecture, runtime and workload. Historical samples are retained for 100 runs; a rerun replaces its prior attempt, and an older completed run cannot replace the latest snapshot.

## CLI

```sh
neoc run main.luau
```

Set `METRICS_REPORTS` and `METRICS_OUTPUT` to existing directories; provide `GITHUB_RUN_ID`, `GITHUB_RUN_NUMBER`, `GITHUB_RUN_ATTEMPT`, `GITHUB_SHA`, `METRICS_DATE`, `METRICS_RUNTIME`, `METRICS_STATUS`. Reports are `jobs.json` (job list) plus `metrics-amd64-<attempt>/` and `metrics-arm64-<attempt>/` with optional `bench.json`, `coverage-features.txt`, `coverage-units.txt` and `meta.json` (fingerprint). Missing measurements stay unavailable. Output is data only: `history.json` (bounded, upserted run records) and `latest.json` (the newest run). The collector never writes, replaces or deletes any other file in `METRICS_OUTPUT`, including a pre-existing `dashboard.*.svg`. The caller handles Git transport and credentials; the collector needs no token. The checked-in neoc.json grants only @lute/fs and @lute/process.

## Tests

```sh
neoc run tests/run.luau         # unit tests: coverage, benchmark medians, history upsert and bounding
neoc run tests/entrypoint.luau  # runs main.luau against fixtures
```

The entry-point test runs the real `main.luau` against `tests/fixtures`: missing reports, measured reports (checked against golden `expected/` JSON) seeded with a real Hyper run record (`hyper.json`), older-run, rerun and stale-attempt behavior, the 100-run bound, invalid input, and that a pre-existing dashboard file in the output directory is left untouched.

The official GitHub Actions run for the commit is authoritative for the workflow's overall result, including cancellations; `status` and `jobs` record the validation results the collector saw. The native workflow uploads the collected metrics as a workflow artifact, and `history.json` keeps the bounded run history. Hosted-runner timings can vary.
