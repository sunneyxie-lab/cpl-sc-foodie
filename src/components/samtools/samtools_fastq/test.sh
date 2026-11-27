#!/bin/bash

## VIASH START
## VIASH END

source "$meta_resources_dir/test_helpers.sh"
setup_test_env

input_sam="$meta_temp_dir/input.sam"
input_bam="$meta_temp_dir/input.bam"

# Consecutive read-name groups in deliberately non-lexical order (z_pair before a_pair).
# Convert directly to BAM without reordering so input group order is preserved.
printf '@HD\tVN:1.6\tSO:unsorted\tGO:query\n@SQ\tSN:chr1\tLN:10000\n' > "$input_sam"
printf '%s\n' \
  "z_pair	321	chr1	100	60	10M	*	0	0	TTTTTTTTTT	JJJJJJJJJJ" \
  "z_pair	2113	chr1	100	60	10M	*	0	0	CCCCCCCCCC	HHHHHHHHHH" \
  "z_pair	65	chr1	100	60	10M	*	0	0	AAAAAAAAAA	*" \
  "z_pair	65	chr1	100	60	10M	*	0	0	ACGTACGTAA	ABCDEFGHIJ" \
  "z_pair	65	chr1	100	60	10M	*	0	0	GGGGGGGGGG	IIIIIIIIII" \
  "z_pair	145	chr1	300	60	10M	*	0	0	AAGTCCTGAC	0123456789" \
  "m_orphan_r1	65	chr1	500	60	10M	*	0	0	ATATATATAT	IIIIIIIIII" \
  "m_orphan_r1	385	chr1	600	60	10M	*	0	0	CGCGCGCGCG	IIIIIIIIII" \
  "m_orphan_r1	2177	chr1	700	60	10M	*	0	0	GCGCGCGCGC	IIIIIIIIII" \
  "k_orphan_r2	129	chr1	800	60	10M	*	0	0	TATATATATA	IIIIIIIIII" \
  "k_orphan_r2	321	chr1	900	60	10M	*	0	0	ACACACACAC	IIIIIIIIII" \
  "k_orphan_r2	2113	chr1	1000	60	10M	*	0	0	CACACACACA	IIIIIIIIII" \
  "g_weird	0	chr1	1100	60	10M	*	0	0	AAAACCCCGG	IIIIIIIIII" \
  "g_weird	1	chr1	1200	60	10M	*	0	0	CCCCGGGGTT	IIIIIIIIII" \
  "g_weird	193	chr1	1300	60	10M	*	0	0	GGGGTTTTAA	IIIIIIIIII" \
  "a_pair	65	chr1	1500	60	10M	*	0	0	ACGTTGCAAA	*" \
  "a_pair	65	chr1	1500	60	10M	*	0	0	TTTTTTTTTT	*" \
  "a_pair	193	chr1	1600	60	10M	*	0	0	GGGGGGGGGG	IIIIIIIIII" \
  "a_pair	1	chr1	1700	60	10M	*	0	0	CCCCCCCCCC	IIIIIIIIII" \
  "a_pair	129	chr1	1800	60	10M	*	0	0	CGTAGCTAAC	IIIIIIIIII" \
  >> "$input_sam"

samtools view -b -o "$input_bam" "$input_sam"

out_r1="$meta_temp_dir/out_R1.fq.gz"
out_r2="$meta_temp_dir/out_R2.fq.gz"

log "Running samtools_fastq on synthetic name-grouped BAM"
"$meta_executable" --input "$input_bam" --read1 "$out_r1" --read2 "$out_r2"

check_file_exists "$out_r1" "output R1 gzip FASTQ"
check_file_exists "$out_r2" "output R2 gzip FASTQ"

gzip -t "$out_r1"
gzip -t "$out_r2"
log "✓ Both output files are valid gzip archives"

actual_r1="$meta_temp_dir/actual_R1.fq"
actual_r2="$meta_temp_dir/actual_R2.fq"
expected_r1="$meta_temp_dir/expected_R1.fq"
expected_r2="$meta_temp_dir/expected_R2.fq"

gzip -dc "$out_r1" > "$actual_r1"
gzip -dc "$out_r2" > "$actual_r2"

# Expected R1:
# - z_pair: secondary/supplementary ignored; missing-quality candidate skipped; first with qualities wins
# - a_pair: all R1 candidates lack qualities -> first wins with samtools 1.19.2 native default quality ('B', ASCII 66)
# - orphans and both/neither-flagged groups excluded; non-lexical order (z_pair then a_pair) preserved
cat <<'EOF' > "$expected_r1"
@z_pair
ACGTACGTAA
+
ABCDEFGHIJ
@a_pair
ACGTTGCAAA
+
BBBBBBBBBB
EOF

# Expected R2:
# - z_pair: reverse-strand SAM (AAGTCCTGAC / 0123456789) converted to original orientation (GTCAGGACTT / 9876543210)
# - a_pair: forward-strand SAM (CGTAGCTAAC / IIIIIIIIII)
cat <<'EOF' > "$expected_r2"
@z_pair
GTCAGGACTT
+
9876543210
@a_pair
CGTAGCTAAC
+
IIIIIIIIII
EOF

diff -u "$expected_r1" "$actual_r1"
log "✓ Decompressed R1 FASTQ matches exact expected records and group order"

diff -u "$expected_r2" "$actual_r2"
log "✓ Decompressed R2 FASTQ matches exact expected records and group order"

if "$meta_executable" --input "$input_bam" --read1 "$meta_temp_dir/bad.fq" --read2 "$out_r2" 2>/dev/null; then
  log_error "expected non-.gz output path to fail"
  exit 1
fi
if "$meta_executable" --input "$input_bam" --read1 "$out_r1" --read2 "$out_r1" 2>/dev/null; then
  log_error "expected identical --read1 and --read2 paths to fail"
  exit 1
fi
log "✓ Invalid output arguments are rejected"

check_file_contains /var/software_versions.txt "^samtools: 1\.19\.2$" "software versions file"

print_test_summary "samtools_fastq tests"
