# AGENTS.md

## Project structure

Viash builds `src/components/` and `src/workflows/` into `target/`. See the
[repo layout](docs/development.md#project-structure).
Read [agent setup](.agents/docs/onboarding.md) before configuring agents.
Keep plans, requirements and investigations in gitignored `.agents/plans/`.

## Build and test locally

Use the [local Viash commands](docs/development.md#build-and-test-locally).

## Create a component

Reuse or write a local component; never add biobox runtime dependencies. Read
[component conventions](docs/development.md#create-a-component) before creating
or editing a component.

## Create a workflow

Use `src/workflows/<name>/` with namespace `workflows`. Follow the
[workflow conventions](docs/development.md#create-a-workflow).

## Testing

Use synthetic component tests and real-data integration tests. Follow the
[testing conventions](docs/development.md#testing).

## GitHub

Use `gh` for GitHub access.

## Open a pull request

Skip pull requests for documentation-only changes. Otherwise follow the
[pull request checklist](docs/development.md#open-a-pull-request).
