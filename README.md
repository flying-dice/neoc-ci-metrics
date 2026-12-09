# neoc-ci-metrics

Mobile-first CI health dashboards, written in Luau and run using NeoC.

Consumes the existing native-module kit reports, without rerunning benchmarks or modifying validation gates. Feature coverage and unit coverage are independent. Benchmark timings are compared only with the same operation, architecture, runtime and workload fingerprint. Historical samples are retained for 100 runs; a rerun replaces its prior attempt, and an older completed run cannot replace the latest snapshot.

## CLI

```sh
neoc run main.luau
```

Set `METRICS_REPORTS` and `METRICS_OUTPUT` to existing directories; provide `GITHUB_RUN_ID`, `GITHUB_RUN_NUMBER`, `GITHUB_RUN_ATTEMPT`, `GITHUB_SHA`, `METRICS_DATE`, `METRICS_RUNTIME`, `METRICS_STATUS`. Reports are `jobs.json` (job list) plus `metrics-amd64-<attempt>/` and `metrics-arm64-<attempt>/` with optional `bench.json`, `coverage-features.txt`, `coverage-units.txt` and `meta.json` (fingerprint). Missing measurements stay unavailable. Output includes `history.json`, `latest.json`, `dashboard.light.svg`, `dashboard.dark.svg`. The caller handles Git transport and credentials; the renderer needs no token. The checked-in neoc.json grants only @lute/fs and @lute/process.

Run tests: `neoc run tests/run.luau`.

The CI badge in the consuming README is authoritative for the workflow's overall status, including cancellations; dashboards show recorded validation results. Hosted-runner timings can vary.
