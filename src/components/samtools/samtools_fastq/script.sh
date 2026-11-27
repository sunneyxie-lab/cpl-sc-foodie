#!/bin/bash

## VIASH START
## VIASH END

set -eo pipefail

if [[ "$par_read1" != *.gz || "$par_read2" != *.gz ]]; then
  echo "Error: --read1 and --read2 must end in .gz" >&2
  exit 1
fi

if [[ "$par_read1" == "$par_read2" ]]; then
  echo "Error: --read1 and --read2 must be distinct output paths" >&2
  exit 1
fi

dir1=$(cd "$(dirname "$par_read1")" 2>/dev/null && pwd -P || dirname "$par_read1")
dir2=$(cd "$(dirname "$par_read2")" 2>/dev/null && pwd -P || dirname "$par_read2")
if [[ "$dir1/$(basename "$par_read1")" == "$dir2/$(basename "$par_read2")" ]]; then
  echo "Error: --read1 and --read2 must resolve to distinct output paths" >&2
  exit 1
fi

cmd_args=(
  samtools fastq
  -n
  -F 0x900
  -1 "$par_read1"
  -2 "$par_read2"
  -0 /dev/null
  -s /dev/null
  "$par_input"
)

"${cmd_args[@]}"
