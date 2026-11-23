# Development and publishing

For running analyses from a published build, start with the [README](../README.md).

## Project structure

- `_viash.yaml`: Viash project settings. `nextflow.config`: root Nextflow settings.
- `src/components/`: CLI wrappers. Start with `<tool>/` and no namespace.
  When a tool gains a second subcommand, use `<tool>/<tool>_<subcommand>/`
  with namespace `<tool>`. Put split, merge and similar dataflow components
  under `dataflow/<name>/` with namespace `dataflow`.
  Add broader categories only when components become hard to find in the current layout.
- `src/workflows/`: Nextflow workflows, shared configs in `utils/`, and test
  checkers in `test_workflows/`. Add categories only when workflows become
  hard to find in the current layout. If workflows are grouped, mirror their
  categories inside `test_workflows/`; keep that directory under `src/workflows/`.
- `src/_authors/`: author metadata included via `__merge__`. `src/_utils/`:
  shared scripts such as `test_helpers.sh`. Use `src/base/requirements/` for
  shared requirement snippets and `src/base/<name>_argument.yaml` for shared
  argument definitions.
- `resources_test_scripts/`: fixture tooling; keep Nextflow scripts under
  `src/`, not here.
- `target/`: generated files, ignored on source branches. Published builds
  include them on [separate branches](#workflows-and-outputs).

Use the [OpenPipelines contributor guide](https://openpipelines.bio/contributing/)
as a reference; use this repo's paths, commands and CI rules.

## Build and test locally

For one component, run from the repo root with Viash 0.9.7 and Docker:

```bash
config=src/components/seqkit/config.vsh.yaml
viash run "$config" --runner executable --engine docker -- --input reads.fastq.gz --out_file stats.tsv
viash test "$config" --runner executable --engine docker --setup cachedbuild --cpus 2
```

For workflows, [build from source](#build-from-source) first. Rebuild after
changing a workflow or its dependencies.

## Build from source

Use Viash 0.9.7, Nextflow 25.10.6, Java 17 through 24 and Docker.
Clone the source into a separate checkout from any published build:

```bash
git clone https://github.com/sunneyxie-lab/cpl-sc-foodie.git /absolute/path/to/cpl-sc-foodie-source
repo=/absolute/path/to/cpl-sc-foodie-source
(cd "$repo" && viash ns build --parallel --setup cachedbuild)
```

Run the generated workflows under `target/nextflow/workflows/`, rather than the
source files under `src/`. Keep the complete generated tree and its dependencies,
including the configuration files beside each `main.nf`.

Source branches, even ones named like versions, do not contain generated
`target/`. Set `genome` to your prepared Bismark genome and follow the analysis
commands in the [README](../README.md#process-multiple-samples).

## Create a component

Reuse a wrapper in `src/components/` or write a local one. Do not add biobox
dependencies: `images.viash-hub.com` relies on GCR, which the project's
China-based machines cannot reach. Existing exceptions still use upstream
images and may fail there: `fastqc` in `raw_fastq_align`, and `samtools_fastq`
and `samtools_index` in `consensus_dedup`.

Start from a similar local wrapper, such as [SeqKit](../src/components/seqkit/).
Declare inputs, outputs, runtime commands, Docker setup, runners and resource
labels in `config.vsh.yaml`. Choose a pinned image reachable from deployment
machines. Use native file formats for the tool and Viash metadata for CPU
and memory limits, not ordinary arguments.

Use Bash for simple CLI wrappers and Python for more involved logic. Use Viash
`par` and `meta` values; pass subprocess arguments as a list and propagate
failures. Use local dataflow components for one-to-many, many-to-one or
per-sample parallelism. Use biobox's
[script development](https://github.com/viash-hub/biobox/blob/main/docs/SCRIPT_DEVELOPMENT.md),
[Python](https://github.com/viash-hub/biobox/blob/main/docs/PYTHON_SCRIPT_DEVELOPMENT.md)
and [Docker](https://github.com/viash-hub/biobox/blob/main/docs/DOCKER_GUIDE.md)
guides as references, not as runtime dependencies.

## Create a workflow

Follow [raw_fastq_align](../src/workflows/raw_fastq_align/) for the file layout:
`config.vsh.yaml`, `main.nf`, `nextflow.config`, `test.nf` and
`integration_test.sh`. Use `src/workflows/<name>/` and namespace `workflows`.
Declare dependencies in `config.vsh.yaml` rather than importing components by
hand. In `main.nf`, pass `[id, state]` through `run_wf` with `fromState` and
`toState`, then select the public outputs with `setState`.
If checks need a separate component, put it under `src/workflows/test_workflows/`
with `scope: test` and pipe workflow outputs to it from `test.nf`.

## Testing

- Run affected component tests with synthetic data. Use the
  [local test command](#build-and-test-locally) and adapt
  [biobox's test conventions](https://github.com/viash-hub/biobox/blob/main/docs/COMPONENT_DEVELOPMENT.md#testing).
- When workflow behavior changes, build the targets and run the affected
  workflow's real-data integration from the repo root. For example:

  ```bash
  bash src/workflows/raw_fastq_align/integration_test.sh --resources_test /path/to/fixtures
  ```

  See [fixture setup](../resources_test_scripts/README.md).
- Integration tests use existing fixtures. When you change a fixture-preparation
  script, run that script and verify its output separately. Add a permanent
  regression test only when justified.
- PR CI runs synthetic component tests. Real-data CI runs on manual dispatch
  or as part of a release. Report checks you couldn't run.

## Open a pull request

Skip pull requests for documentation-only changes. For other changes, set the
pull request's base branch to `main`. Do not target the generated build branches:
`main_build`, `integration_build`, or `release`.

Explain what changed, link the issue if there is one, list checks and any gaps,
and update [`CHANGELOG.md`](../CHANGELOG.md) for user-facing changes.

## CI builds and releases

### Workflows and outputs

CI uses Viash 0.9.7, Nextflow 25.10.6, Java 17 and Docker on standard
`ubuntu-latest` runners.

| Workflow | Trigger and responsibility |
| --- | --- |
| `viash-test.yml` | Pull requests, pushes to `main`, or reusable calls: all local production components' synthetic tests. PRs are read-only and never publish. |
| `main-build.yml` | Pushes to `main`, or reusable integration/release calls: the single production publisher. Main publishing runs independently of component checks, not after them. |
| `integration-test.yml` | Manual dispatch: publish a dedicated build, then run both complete real-data integrations. For a release, test the exact Git commit the release workflow already published, without publishing a second build. No scheduled, push or PR integration runs. |
| `release-build.yml` | Manual dispatch with required `vX.Y.Z` version: publish first, then run component checks and both integrations in parallel against the exact generated commit. |

For manual runs, open the corresponding workflow under **Actions → Run workflow**
and select a **source branch**. Its selected immutable source commit is built.
Do not edit or dispatch from generated output branches:

| Build | Generated branch | Local production image tag / generated `_viash.yaml` version |
| --- | --- | --- |
| Main push | `main_build` | `main_build` |
| Standalone integration | `integration_build` | `integration_build` |
| Release | `release` | Supplied `vX.Y.Z`, e.g. `v0.1.0` |

Images use `ghcr.io/sunneyxie-lab/cpl-sc-foodie/<component>:<version>`, preserving
namespaced component paths. Biobox dependencies retain their upstream images.
Generated branches contain source and the complete production `target/`, not
fixtures or test-only targets/images. Integration checkers are built locally,
never pushed; production containers are pulled from published references.
Each integration downloads and validates common fixtures before its workflow
fixtures anonymously. See the existing [fixture and integration instructions](../resources_test_scripts/README.md)
for local usage and scientific coverage.

### Consume and tag a release

Each publish updates its build branch (`main_build`, `integration_build`, or
`release`) to the new build's commit. A version tag stays on the commit you
tagged. Workflows do not create Git tags or GitHub Releases, or delete old
release branches or tags.

In **Actions → Release build and tests**, open the successful run for your
version. In the run summary, confirm **Version** and copy **Generated SHA**
(`published_sha`), not **Source SHA**. Tag that exact commit, not the current
tip of `release`:

```bash
git fetch origin release
git tag v0.1.0 <published_sha>
git push origin refs/tags/v0.1.0
```

To use the tagged build:

```bash
git fetch origin refs/tags/v0.1.0:refs/tags/v0.1.0
git checkout --detach v0.1.0
repo="$(pwd)"
```

Run `"$repo/target/nextflow/workflows/<name>/main.nf"` with the analysis arguments
in the [README](../README.md); do not rebuild the published tree.

A Git tag pins the generated workflow files, not the Docker images they use.
Publishing again with the same version can make the same Docker tags point to
different images. To keep a tagged release reproducible, do not reuse its
version for another build.

### Publishing prerequisites

Publishing uses `GITHUB_TOKEN`, not a personal token. Allow public packages in
the organization settings. For each existing production package in GHCR, grant
this repository **Write** access under **Package settings → Manage Actions
access**.

Set production packages to **Public**; you can't make them private again.
The workflow updates the build branch only after every image passes a check
for access without credentials. If the first push leaves a new package private,
make it public and select **Re-run all jobs**.

The default private-repository runner is too small for the
[integration test settings](../src/workflows/utils/labels_ci.config).
Integration capacity on standard public runners remains unverified. Making the
repository public exposes its code, branches and history. Workflows do not
change repository or package visibility.

### Recover from a failed build

A failed or cancelled run can leave image tags updated even if the build
branch did not move. Nothing rolls back automatically. Check the Actions logs,
GHCR image tags and build branch before retrying.

- **Publishing or standalone integration failed:** Fix the cause, then select
  **Re-run all jobs**. The workflow rejects partial reruns.
- **Only release tests failed:** Select **Re-run failed jobs** to reuse the
  published commit without pushing new images. **Re-run all jobs** can replace
  the images for that version.

A newer queued run can replace an older pending run of the same kind.

