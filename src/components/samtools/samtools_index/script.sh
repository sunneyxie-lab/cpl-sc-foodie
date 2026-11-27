#!/bin/bash

## VIASH START
## VIASH END

set -eo pipefail

cmd_args=(
  samtools index
  -b
  -o "$par_output"
  "$par_input"
)

"${cmd_args[@]}"
