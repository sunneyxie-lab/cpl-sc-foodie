# Development and publishing

For running analyses from a published build, start with the [README](../README.md).

## Project structure

- `_viash.yaml`: Viash project settings. `nextflow.config`: root Nextflow settings.
- `src/components/`: CLI wrappers and custom components. Start with `<tool>/`
  and no namespace. When a tool gains a second subcommand, use
  `<tool>/<tool>_<subcommand>/` with namespace `<tool>`. Put split, merge and
  similar dataflow components under `dataflow/<name>/` with namespace `dataflow`.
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
# run the component against real inputs
viash run src/components/<component>/config.vsh.yaml -- --input … --output …

# run its tests
viash test src/components/<component>/config.vsh.yaml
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

Reuse a component in `src/components/` or write a local one. Never add biobox
runtime dependencies: `images.viash-hub.com` relies on GCR, which China-based
machines cannot reach.

Rules below are mandatory for new components; when unsure, match a similar
recent one (e.g. [SeqKit](../src/components/seqkit/)). See
[Project structure](#project-structure) for placement and `namespace:`.

### Config

- Required `config.vsh.yaml` fields: `name`, `description`, `license`, `authors`
  (≥1 via `__merge__: /src/_authors/<you>.yaml`; new authors add
  `src/_authors/<firstname_lastname>.yaml` in the same PR), `argument_groups`,
  `resources`, `test_resources`, `engines`, `runners`.
- Also declare `requirements.commands` for wrapped tools, a pinned
  China-reachable Docker image (no `:latest`) with `setup`, and Nextflow
  resource `label`s under `runners`.
- `argument_groups`: singular, ordered — `Input`, `Output`, `Arguments`
  (non-I/O options). Never `Inputs`, `Outputs`, `Options`, or tool-specific
  top-level groups.

### Parameters

- For CLI wrappers, mirror the wrapped tool's flags (`--` prefix): use its long
  option as `name:` (or a descriptive long name if short-only) and put short
  flags in `alternatives:` (e.g. `[-1]`). Replace `-` with `_` where Viash
  requires (`--my-flag` ↔ `par_my_flag`). Document cryptic flags via
  `info: {orig_arg: -1}`.
- Use native file formats for the tool.
- Never expose thread/CPU/memory arguments; use `meta_cpus` and `meta_memory_*`.
- Booleans (match tool semantics; not interchangeable):
  - `boolean_true` (most common): presence toggle (`--flag` ⇒ true, absent ⇒
    false). Unset `"false"`, expand `${par_x:+--flag}` (5+: `unset_if_false`
    loop).
  - `boolean`: explicit `--flag=true`/`false` (tri-state or tool takes explicit
    boolean). Forward value (`${par_x:+--flag="$par_x"}`).
  - `boolean_false`: avoid with `nextflow`; prefer `boolean` with
    `default: true`.

### Scripts

- Prefer `bash_script` (`#!/bin/bash`) unless Python (`python_script`) is
  needed; put `set -eo pipefail` on its own line (no `-x`, no trailing
  whitespace).
- Use Viash `par` and `meta` values. In Bash, build arguments in
  `cmd_args=( ... )` and invoke `"${cmd_args[@]}"`; in Python, pass subprocess
  arguments as a list and propagate failures.
- Resources: `${meta_cpus:+--threads "$meta_cpus"}`,
  `${meta_memory_gb:+--memory "${meta_memory_gb}G"}`.
- `multiple: true`: split with `IFS=';' read -ra arr <<< "$par_x"`.
- Use local `dataflow/` components for one-to-many, many-to-one or per-sample
  parallelism.
- References (not runtime dependencies): biobox
  [Script Development](https://github.com/viash-hub/biobox/blob/main/docs/SCRIPT_DEVELOPMENT.md),
  [Python](https://github.com/viash-hub/biobox/blob/main/docs/PYTHON_SCRIPT_DEVELOPMENT.md)
  and [Docker](https://github.com/viash-hub/biobox/blob/main/docs/DOCKER_GUIDE.md)
  guides.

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

- Run affected component tests with synthetic data; use real data only when
  strictly needed. Use the [local test command](#build-and-test-locally) and
  adapt biobox's [Testing Guide](https://github.com/viash-hub/biobox/blob/main/docs/TESTING.md):
  - List `test.sh` (or multiple test scripts) and `/src/_utils/test_helpers.sh`
    under `test_resources`, and `source "$meta_resources_dir/test_helpers.sh"`.
  - Generate test data in the test script when possible; assert file existence
    and content where feasible.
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
namespaced component paths. For `release` builds, the three replacement
components (`fastqc`, `samtools/samtools_fastq`, and `samtools/samtools_index`)
are also pushed under a run/attempt-specific retention tag
(`<version>-build.<run_id>.<attempt>`), their generated Nextflow modules are
pinned to the exact GHCR `@sha256:...` digests, and the three
`<component>\t<retention-ref>\t<digest-ref>` rows are committed at
`target/replacement-images.tsv` after anonymous readability checks.
Release integration runs verify that manifest, module pins, retention-tag
resolution and anonymous digest pulls before running workflow tests.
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
version. In the run summary, confirm **Version**, copy **Generated SHA**
(`published_sha`), and inspect the three pinned replacement image rows from
`target/replacement-images.tsv`. Tag that exact **Generated SHA** — never the
current tip of `release`, a source SHA, `main_build`, or `integration_build`:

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

Keep all three recorded replacement image versions, their retention tags, and
their child manifests/blobs in GHCR while a tagged release is supported — do not
move, reuse, or delete earlier retention tags or prune untagged child manifests.
Other production images remain version-tagged, so publishing again with the same
version can still move those tags; to keep a tagged release reproducible, do not
reuse a supported release version for another build.

To verify after a later publication that an older tagged release's replacement
pins remain intact (without overwriting any active version), check out the old
tag, read `target/replacement-images.tsv`, confirm each retention tag still
resolves to its saved digest with `DOCKER_CONFIG="$(mktemp -d)" docker buildx
imagetools inspect <retention-ref> --format '{{.Manifest.Digest}}'`, and confirm
`DOCKER_CONFIG="$(mktemp -d)" docker pull <digest-ref>` succeeds on a clean
runner without credentials.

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

A failed or cancelled run before branch publication can leave a subset of
version or new retention tags pushed even though the build branch did not move,
without affecting earlier releases' pinned digests or retention tags. Nothing
rolls back or deletes tags automatically — do not delete or move earlier
retention tags. After branch publication, a lost worker can leave an untested
candidate at the tip of `release`; never tag or deploy an untested tip. Check
the Actions logs, **Generated SHA**, `target/replacement-images.tsv`, GHCR image
tags and build branch before retrying.

- **Publishing or standalone integration failed (or no Generated SHA was reported):**
  Fix the cause (for private package visibility on first push, set the package
  public once), then select **Re-run all jobs**. The workflow rejects partial
  publishing retries; an all-jobs rerun builds a new candidate with new
  retention anchors.
- **Only release checks or integrations failed after publication:** Select
  **Re-run failed jobs** to retest the exact published commit and pinned digests
  without pushing new images. **Re-run all jobs** creates a new release
  candidate and new retention tags, and can move version-tagged images for that
  version.

A newer queued run can replace an older pending run of the same kind.
