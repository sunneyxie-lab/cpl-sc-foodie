# AGENTS.md

## Project structure

Viash builds `src/components/` and `src/workflows/` into `target/`. See the
[repo layout](docs/development.md#project-structure).
Read [agent setup](.agents/docs/onboarding.md) before configuring agents.
Keep plans, requirements and investigations in gitignored `.agents/plans/`.

## Build and test locally

Use the [local Viash commands](docs/development.md#build-and-test-locally).

## Create a component

Reuse or write a local wrapper. Do not add biobox runtime dependencies; see
[component conventions](docs/development.md#create-a-component).

## Create a workflow

Use `src/workflows/<name>/` with namespace `workflows`. Follow the
[workflow conventions](docs/development.md#create-a-workflow).

## Testing

Use synthetic component tests and real-data integration tests. See
[which checks to run](docs/development.md#testing).

## Open a pull request

Skip pull requests for documentation-only changes. Otherwise follow the
[pull request checklist](docs/development.md#open-a-pull-request).
