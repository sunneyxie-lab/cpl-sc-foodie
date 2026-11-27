#!/bin/bash

## VIASH START
## VIASH END

set -eo pipefail

mkdir -p "$par_outdir"

cmd_args=(fastqc --noextract)
if [[ -n "${meta_cpus:-}" ]]; then
  cmd_args+=(--threads "$meta_cpus")
fi
if [[ -n "${meta_temp_dir:-}" ]]; then
  cmd_args+=(--dir "$meta_temp_dir")
fi
cmd_args+=(--outdir "$par_outdir" "$par_input")

"${cmd_args[@]}"

shopt -s nullglob
html_files=("$par_outdir"/*.html)
zip_files=("$par_outdir"/*.zip)

if [[ ${#html_files[@]} -ne 1 || ! -f "${html_files[0]}" || ! -s "${html_files[0]}" ]]; then
  echo "Error: expected exactly one nonempty top-level HTML report in '$par_outdir'" >&2
  exit 1
fi
if [[ ${#zip_files[@]} -ne 1 || ! -f "${zip_files[0]}" || ! -s "${zip_files[0]}" ]]; then
  echo "Error: expected exactly one nonempty top-level ZIP archive in '$par_outdir'" >&2
  exit 1
fi
