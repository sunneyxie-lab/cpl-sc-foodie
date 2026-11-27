#!/bin/bash

## VIASH START
## VIASH END

set -eo pipefail
source "$meta_resources_dir/test_helpers.sh"
setup_test_env

input_fastq="$meta_temp_dir/fixture.R1.fastq.gz"
outdir="$meta_temp_dir/fastqc_out"

seq1=$(printf 'ACGT%.0s' {1..15})
qual1=$(printf 'I%.0s' {1..60})
seq2=$(printf 'GCGT%.0s' {1..18})
qual2=$(printf '!%.0s' {1..72})
{
  for i in $(seq -w 1 120); do
    if (( 10#$i % 2 == 1 )); then
      printf '@r%s\n%s\n+\n%s\n' "$i" "$seq1" "$qual1"
    else
      printf '@r%s\n%s\n+\n%s\n' "$i" "$seq2" "$qual2"
    fi
  done
} | gzip -n > "$input_fastq"

# Expected summary.txt and fastqc_data.txt below were captured from the Biobox
# v0.5.0 FastQC wrapper script (commit 22aaa795e48000019c59668b8b95dc0e86a17d60,
# src/fastqc/script.sh) run inside cached images.viash-hub.com/vsh/biobox/fastqc:v0.5.0
# (image ID sha256:7acd5f33e78caa9aa91b6897ccbb5e121b95c0d929ad72879bdb1ed05e9b4859)
# with --pull=never --network=none, meta_name=fastqc, meta_cpus=1, optional
# par_* unset, and this exact fixture.R1.fastq.gz input.
log "Running fastqc on deterministic synthetic FASTQ"
"$meta_executable" --input "$input_fastq" --outdir "$outdir"

check_dir_exists "$outdir" "FastQC output directory"

shopt -s nullglob
html_files=("$outdir"/*.html)
zip_files=("$outdir"/*.zip)
[[ ${#html_files[@]} -eq 1 ]] || { log_error "expected exactly 1 top-level HTML file, got ${#html_files[@]}"; exit 1; }
[[ ${#zip_files[@]} -eq 1 ]] || { log_error "expected exactly 1 top-level ZIP file, got ${#zip_files[@]}"; exit 1; }

html_file="${html_files[0]}"
zip_file="${zip_files[0]}"
[[ "$(basename "$html_file")" == "fixture.R1_fastqc.html" ]] || { log_error "unexpected HTML name: $html_file"; exit 1; }
[[ "$(basename "$zip_file")" == "fixture.R1_fastqc.zip" ]] || { log_error "unexpected ZIP name: $zip_file"; exit 1; }
check_file_not_empty "$html_file" "FastQC HTML report"
check_file_not_empty "$zip_file" "FastQC ZIP archive"
check_dir_not_exists "$outdir/fixture.R1_fastqc" "extracted report directory (--noextract)"

# HTML validity and filename association (matching raw_fastq_align_test/check.py)
grep -qiE '<html\b' "$html_file" || { log_error "HTML missing <html tag"; exit 1; }
grep -qiE '<body\b' "$html_file" || { log_error "HTML missing <body tag"; exit 1; }
grep -q 'FastQC' "$html_file" || { log_error "HTML missing FastQC marker"; exit 1; }
grep -qF 'fixture.R1.fastq.gz' "$html_file" || { log_error "HTML missing input filename association"; exit 1; }
log "✓ HTML report is valid and associated with fixture.R1.fastq.gz"

# ZIP integrity and member structure
unzip -tqq "$zip_file"
zip_entries=$(unzip -Z1 "$zip_file")
data_entries=$(printf '%s\n' "$zip_entries" | grep -E '/fastqc_data\.txt$' || true)
summary_entries=$(printf '%s\n' "$zip_entries" | grep -E '/summary\.txt$' || true)
[[ $(printf '%s\n' "$data_entries" | grep -c .) -eq 1 ]] || { log_error "expected 1 fastqc_data.txt in ZIP"; exit 1; }
[[ $(printf '%s\n' "$summary_entries" | grep -c .) -eq 1 ]] || { log_error "expected 1 summary.txt in ZIP"; exit 1; }
[[ "$(dirname "$data_entries")" == "$(dirname "$summary_entries")" ]] || { log_error "mismatched ZIP roots"; exit 1; }
[[ "$(dirname "$data_entries")" == "fixture.R1_fastqc" ]] || { log_error "unexpected ZIP root: $(dirname "$data_entries")"; exit 1; }
log "✓ ZIP archive passed integrity and member layout checks"

actual_summary="$meta_temp_dir/actual_summary.txt"
actual_data="$meta_temp_dir/actual_fastqc_data.txt"
expected_summary="$meta_temp_dir/expected_summary.txt"
expected_data="$meta_temp_dir/expected_fastqc_data.txt"

unzip -p "$zip_file" "$summary_entries" > "$actual_summary"
unzip -p "$zip_file" "$data_entries" > "$actual_data"

cat <<'EOF' > "$expected_summary"
PASS	Basic Statistics	fixture.R1.fastq.gz
FAIL	Per base sequence quality	fixture.R1.fastq.gz
FAIL	Per sequence quality scores	fixture.R1.fastq.gz
FAIL	Per base sequence content	fixture.R1.fastq.gz
FAIL	Per sequence GC content	fixture.R1.fastq.gz
PASS	Per base N content	fixture.R1.fastq.gz
WARN	Sequence Length Distribution	fixture.R1.fastq.gz
FAIL	Sequence Duplication Levels	fixture.R1.fastq.gz
FAIL	Overrepresented sequences	fixture.R1.fastq.gz
PASS	Adapter Content	fixture.R1.fastq.gz
EOF

awk 'BEGIN {
  OFS = "\t"
  print "##FastQC", "0.11.9"
  print ">>Basic Statistics", "pass"
  print "#Measure", "Value"
  print "Filename", "fixture.R1.fastq.gz"
  print "File type", "Conventional base calls"
  print "Encoding", "Sanger / Illumina 1.9"
  print "Total Sequences", "120"
  print "Sequences flagged as poor quality", "0"
  print "Sequence length", "60-72"
  print "%GC", "63"
  print ">>END_MODULE"

  print ">>Per base sequence quality", "fail"
  print "#Base", "Mean", "Median", "Lower Quartile", "Upper Quartile", "10th Percentile", "90th Percentile"
  for (i = 1; i <= 60; i++) print i, "20.0", "0.0", "0.0", "40.0", "0.0", "40.0"
  for (i = 61; i <= 72; i++) print i, "0.0", "NaN", "NaN", "NaN", "NaN", "NaN"
  print ">>END_MODULE"

  print ">>Per sequence quality scores", "fail"
  print "#Quality", "Count"
  for (q = 0; q <= 40; q++) print q, (q == 0 || q == 40 ? "60.0" : "0.0")
  print ">>END_MODULE"

  print ">>Per base sequence content", "fail"
  print "#Base", "G", "A", "T", "C"
  for (i = 1; i <= 72; i++) {
    m = i % 4
    if (m == 1) print i, (i <= 60 ? "50.0" : "100.0"), (i <= 60 ? "50.0" : "0.0"), "0.0", "0.0"
    else if (m == 2) print i, "0.0", "0.0", "0.0", "100.0"
    else if (m == 3) print i, "100.0", "0.0", "0.0", "0.0"
    else print i, "0.0", "0.0", "100.0", "0.0"
  }
  print ">>END_MODULE"

  print ">>Per sequence GC content", "fail"
  print "#GC Content", "Count"
  for (gc = 0; gc <= 100; gc++) {
    c = "0.0"
    if (gc == 49 || gc == 51 || gc == 74 || gc == 76) c = "30.0"
    else if (gc == 50 || gc == 75) c = "60.0"
    print gc, c
  }
  print ">>END_MODULE"

  print ">>Per base N content", "pass"
  print "#Base", "N-Count"
  for (i = 1; i <= 72; i++) print i, "0.0"
  print ">>END_MODULE"

  print ">>Sequence Length Distribution", "warn"
  print "#Length", "Count"
  for (l = 60; l <= 72; l++) print l, (l == 60 || l == 72 ? "60.0" : "0.0")
  print ">>END_MODULE"

  print ">>Sequence Duplication Levels", "fail"
  print "#Total Deduplicated Percentage", "1.6666666666666667"
  print "#Duplication Level", "Percentage of deduplicated", "Percentage of total"
  split("1 2 3 4 5 6 7 8 9 >10 >50 >100 >500 >1k >5k >10k+", lvls, " ")
  for (i = 1; i <= 16; i++) {
    v = (lvls[i] == ">50" ? "100.0" : "0.0")
    print lvls[i], v, v
  }
  print ">>END_MODULE"

  print ">>Overrepresented sequences", "fail"
  print "#Sequence", "Count", "Percentage", "Possible Source"
  print "ACGTACGTACGTACGTACGTACGTACGTACGTACGTACGTACGTACGTACGTACGTACGT", "60", "50.0", "No Hit"
  print "GCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGTGCGT", "60", "50.0", "No Hit"
  print ">>END_MODULE"

  print ">>Adapter Content", "pass"
  print "#Position", "Illumina Universal Adapter", "Illumina Small RNA 3\x27 Adapter", "Illumina Small RNA 5\x27 Adapter", "Nextera Transposase Sequence", "SOLID Small RNA Adapter"
  for (i = 1; i <= 61; i++) print i, "0.0", "0.0", "0.0", "0.0", "0.0"
  print ">>END_MODULE"
}' > "$expected_data"

diff -u "$expected_summary" "$actual_summary"
log "✓ summary.txt matches fixed Biobox v0.5.0 FastQC baseline"

diff -u "$expected_data" "$actual_data"
log "✓ fastqc_data.txt matches fixed Biobox v0.5.0 FastQC baseline"

check_file_contains /var/software_versions.txt "^fastqc: 0\.11\.9$" "software versions file"

print_test_summary "fastqc tests"
