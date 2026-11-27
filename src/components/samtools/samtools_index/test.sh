#!/bin/bash

## VIASH START
## VIASH END

source "$meta_resources_dir/test_helpers.sh"
setup_test_env

input_sam="$meta_temp_dir/sorted.sam"
input_bam="$meta_temp_dir/sorted.bam"
out_bai="$meta_temp_dir/sorted.bam.bai"

printf '@HD\tVN:1.6\tSO:coordinate\n@SQ\tSN:chr1\tLN:10000\n' > "$input_sam"
printf '%s\n' \
  "r1	0	chr1	100	60	10M	*	0	0	ACGTACGTAC	IIIIIIIIII" \
  "r2	0	chr1	5000	60	10M	*	0	0	GCTAGCTAGC	IIIIIIIIII" \
  >> "$input_sam"
samtools view -b -o "$input_bam" "$input_sam"

log "Running samtools_index on synthetic coordinate-sorted BAM"
"$meta_executable" --input "$input_bam" --output "$out_bai"

check_file_exists "$out_bai" "BAI index"
check_file_not_empty "$out_bai" "BAI index"

magic=$(od -An -tx1 -N4 "$out_bai" | tr -s ' ' | sed 's/^ //; s/ $//')
[[ "$magic" == "42 41 49 01" ]] || { log_error "expected BAI magic '42 41 49 01', got '$magic'"; exit 1; }
log "✓ Output starts with BAI magic bytes"

region1_out="$meta_temp_dir/region1.sam"
region2_out="$meta_temp_dir/region2.sam"
samtools view -X "$input_bam" "$out_bai" chr1:90-120 > "$region1_out"
samtools view -X "$input_bam" "$out_bai" chr1:4990-5020 > "$region2_out"

check_file_line_count "$region1_out" 1 "region1 indexed query"
check_file_contains "$region1_out" "^r1	" "region1 indexed query"
check_file_not_contains "$region1_out" "^r2	" "region1 indexed query"

check_file_line_count "$region2_out" 1 "region2 indexed query"
check_file_contains "$region2_out" "^r2	" "region2 indexed query"
check_file_not_contains "$region2_out" "^r1	" "region2 indexed query"
log "✓ Indexed region queries return only the expected record"

check_file_contains /var/software_versions.txt "^samtools: 1\.19\.2$" "software versions file"

print_test_summary "samtools_index tests"
