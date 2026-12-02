# ods2v2 - from-scratch ODS2 implementation
#
# v1.3
#
# Sanitizers are ON by default for dev builds to catch my bad bugs.
# `make release` builds without them for a normal, fast binary
# once things are stable.
#
# DEPENDENCY NOTE: the main `ods2` tool uses a BSD copy of
# linenoise (third_party/linenoise/, BSD licensed, single .c/.h file)
# for interactive-mode command history and line editing (up/down
# arrows, Ctrl-A/E/W). Vendored rather than linked as a system
# library specifically so `make` keeps working with zero external
# dependencies everywhere - no separate install step on any platform.

CC       = gcc
CFLAGS   = -Wall -Wextra -std=c11 -Iinclude -g -D_FILE_OFFSET_BITS=64
SANFLAGS = -fsanitize=address,undefined
BUILD    = build

# Shared sources for any tool that mounts/reads/writes a volume
# through the full ods2_volume.h API - most tools need this complete
# set even if they don't exercise every piece of it.
VOLUME_SRCS = src/ods5_names.c src/ods5_header.c src/ods2_volume.c src/ods2_validate.c src/ods2_checksum.c \
              src/ods2_retrieval.c src/ods2_directory.c src/ods2_bitmap.c \
              src/ods2_header_build.c src/ods2_directory_write.c src/ods2_time.c \
              src/ods2_text_var.c src/ods2_records.c src/ods2_acl.c

TOOLS = ods2 ods2_init read_home_block read_file_header ods2_ls ods2_cat ods2_mkdir \
        ods2_put ods2_check_headers ods2_dump_root ods2_dump_header ods2_rm ods2_filedump

# `ods2` is the actual, intended day-to-day interface (DIR,
# CREATE/DIRECTORY, COPY, TYPE, DELETE, SET DEFAULT - everything a
# normal user needs, all in one binary). Built by default via
#  make test / make all / make tools.
MAIN_TOOLS = ods2 ods2_init

# These ten tools are single-purpose tools used while building this
# project - each testing or inspecting one specific piece in
# isolation. See README.md - not built by default - `make dev-tools` builds them.
DEV_TOOLS = read_home_block read_file_header ods2_ls ods2_cat ods2_mkdir \
            ods2_put ods2_check_headers ods2_dump_root ods2_dump_header ods2_rm ods2_filedump

$(BUILD)/ods2_make_loop: tests/ods2_make_loop.c $(VOLUME_SRCS) include/ods2_volume.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_make_loop.c $(VOLUME_SRCS) -o $@

TESTS = $(BUILD)/ods2_ondisk_selftest $(BUILD)/ods2_checksum_selftest $(BUILD)/ods2_validate_selftest $(BUILD)/ods2_bitmap_selftest $(BUILD)/ods2_indexf_selftest $(BUILD)/ods2_retrieval_selftest $(BUILD)/ods2_root_header_selftest $(BUILD)/ods2_directory_selftest $(BUILD)/ods2_volume_selftest $(BUILD)/ods2_wildcard_selftest $(BUILD)/ods2_read_file_selftest $(BUILD)/ods2_header_build_selftest $(BUILD)/ods2_directory_write_selftest $(BUILD)/ods2_path_selftest $(BUILD)/ods2_versions_selftest $(BUILD)/ods2_dirsearch_selftest $(BUILD)/ods2_time_selftest $(BUILD)/ods2_file_alloc_selftest $(BUILD)/ods2_dir_order_selftest $(BUILD)/ods2_dir_eof_selftest $(BUILD)/ods2_verlimit_selftest $(BUILD)/ods2_fid_selftest $(BUILD)/ods2_integrity_selftest $(BUILD)/ods2_large_file_selftest $(BUILD)/ods2_record_attrs_selftest $(BUILD)/ods2_indexf_large_selftest $(BUILD)/ods2_text_var_selftest $(BUILD)/ods5_names_selftest $(BUILD)/ods5_directory_selftest $(BUILD)/ods5_header_selftest $(BUILD)/ods5_indexf_chain_selftest $(BUILD)/ods5_write_selftest $(BUILD)/ods5_review_selftest $(BUILD)/ods2_records_selftest $(BUILD)/ods2_acl_selftest $(BUILD)/ods2_newver_selftest

.PHONY: all test test-large tools dev-tools release clean starter-volume

all: test tools dev-tools starter-volume

# STARTER VOLUME: a genuine, empty ODS-2 volume, real VMS 7.1's own
# INITIALIZE (RA92 geometry, 2,940,951 blocks)
#
# `make starter-volume` decompresses it to ./transfer.dsk in the
# current directory. Won't overwrite an existing transfer.dsk

starter-volume: samples/empty_ods2_volume.dsk.gz
	@if [ -e transfer.dsk ]; then \
		echo "transfer.dsk already exists - not overwriting it. Move it aside" \
			"first, or gunzip -c samples/empty_ods2_volume.dsk.gz > some_other_name.dsk"; \
		exit 1; \
	fi
	gunzip -c samples/empty_ods2_volume.dsk.gz > transfer.dsk
	@echo "Created transfer.dsk - a fresh, empty, real-VMS-INITIALIZE'd ODS-2 volume."
	@echo "Try: ./ods2 transfer.dsk DIR"

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/ods2_ondisk_selftest: tests/ods2_ondisk_selftest.c include/ods2_ondisk.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) $< -o $@

$(BUILD)/ods2_checksum_selftest: tests/ods2_checksum_selftest.c src/ods2_checksum.c include/ods2_checksum.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_checksum_selftest.c src/ods2_checksum.c -o $@

$(BUILD)/ods2_validate_selftest: tests/ods2_validate_selftest.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c include/ods2_validate.h include/ods2_ondisk.h include/ods2_checksum.h include/ods2_retrieval.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_validate_selftest.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c -o $@

$(BUILD)/ods2_bitmap_selftest: tests/ods2_bitmap_selftest.c src/ods2_bitmap.c include/ods2_bitmap.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_bitmap_selftest.c src/ods2_bitmap.c -o $@

$(BUILD)/ods2_indexf_selftest: tests/ods2_indexf_selftest.c src/ods2_indexf.c include/ods2_indexf.h include/ods2_ondisk.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_indexf_selftest.c src/ods2_indexf.c -o $@

$(BUILD)/ods2_retrieval_selftest: tests/ods2_retrieval_selftest.c src/ods2_retrieval.c include/ods2_retrieval.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_retrieval_selftest.c src/ods2_retrieval.c -o $@

$(BUILD)/ods2_root_header_selftest: tests/ods2_root_header_selftest.c src/ods2_retrieval.c include/ods2_retrieval.h include/ods2_ondisk.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_root_header_selftest.c src/ods2_retrieval.c -o $@

$(BUILD)/ods2_directory_selftest: tests/ods2_directory_selftest.c src/ods2_directory.c include/ods2_directory.h include/ods2_ondisk.h src/ods5_names.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_directory_selftest.c src/ods2_directory.c src/ods5_names.c -o $@

samples/synthetic_disk.img: samples/sample.bin samples/indexf_headers.bin samples/root_dir.bin tools/build_synthetic_disk.py
	python3 tools/build_synthetic_disk.py

$(BUILD)/ods2_volume_selftest: tests/ods2_volume_selftest.c src/ods2_volume.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c src/ods2_directory.c src/ods2_bitmap.c src/ods2_header_build.c src/ods2_directory_write.c src/ods2_time.c include/ods2_volume.h include/ods2_time.h samples/synthetic_disk.img src/ods5_names.c src/ods5_header.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_volume_selftest.c src/ods2_volume.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c src/ods2_directory.c src/ods2_bitmap.c src/ods2_header_build.c src/ods2_directory_write.c src/ods2_time.c src/ods5_names.c src/ods5_header.c -o $@

$(BUILD)/ods2_wildcard_selftest: tests/ods2_wildcard_selftest.c src/ods2_wildcard.c include/ods2_wildcard.h src/ods5_names.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_wildcard_selftest.c src/ods2_wildcard.c src/ods5_names.c -o $@

$(BUILD)/ods2_read_file_selftest: tests/ods2_read_file_selftest.c src/ods2_volume.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c src/ods2_directory.c src/ods2_bitmap.c src/ods2_header_build.c src/ods2_directory_write.c src/ods2_time.c include/ods2_volume.h include/ods2_time.h src/ods5_names.c src/ods5_header.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_read_file_selftest.c src/ods2_volume.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c src/ods2_directory.c src/ods2_bitmap.c src/ods2_header_build.c src/ods2_directory_write.c src/ods2_time.c src/ods5_names.c src/ods5_header.c -o $@

$(BUILD)/ods2_header_build_selftest: tests/ods2_header_build_selftest.c src/ods2_header_build.c src/ods5_names.c src/ods2_time.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c include/ods2_header_build.h include/ods2_time.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_header_build_selftest.c src/ods2_header_build.c src/ods5_names.c src/ods2_time.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c -o $@

$(BUILD)/ods2_directory_write_selftest: tests/ods2_directory_write_selftest.c src/ods2_directory_write.c src/ods2_directory.c include/ods2_directory_write.h include/ods2_directory.h src/ods5_names.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_directory_write_selftest.c src/ods2_directory_write.c src/ods2_directory.c src/ods5_names.c -o $@
$(BUILD)/ods2_newver_selftest: tests/ods2_newver_selftest.c src/ods2_directory_write.c src/ods2_directory.c include/ods2_directory_write.h include/ods2_directory.h src/ods5_names.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_newver_selftest.c src/ods2_directory_write.c src/ods2_directory.c src/ods5_names.c -o $@

$(BUILD)/ods2_path_selftest: tests/ods2_path_selftest.c src/ods2_path.c src/ods2_wildcard.c include/ods2_path.h include/ods2_wildcard.h src/ods5_names.c src/ods5_fold_table.h include/ods5_names.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_path_selftest.c src/ods2_path.c src/ods2_wildcard.c src/ods5_names.c -o $@

$(BUILD)/ods2_dirsearch_selftest: tests/ods2_dirsearch_selftest.c src/ods2_init.c include/ods2_init.h $(VOLUME_SRCS) include/ods2_volume.h include/ods2_directory.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_dirsearch_selftest.c src/ods2_init.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_versions_selftest: tests/ods2_versions_selftest.c $(VOLUME_SRCS) include/ods2_volume.h include/ods2_directory.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_versions_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods5_names_selftest: tests/ods5_names_selftest.c src/ods5_names.c src/ods2_wildcard.c include/ods5_names.h include/ods2_wildcard.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_names_selftest.c src/ods5_names.c src/ods2_wildcard.c -o $@

$(BUILD)/ods5_directory_selftest: tests/ods5_directory_selftest.c src/ods2_directory.c src/ods2_wildcard.c src/ods2_path.c src/ods5_names.c include/ods2_directory.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_directory_selftest.c src/ods2_directory.c src/ods2_wildcard.c src/ods2_path.c src/ods5_names.c -o $@

$(BUILD)/ods5_header_selftest: tests/ods5_header_selftest.c src/ods5_header.c src/ods5_names.c include/ods5_header.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_header_selftest.c src/ods5_header.c src/ods5_names.c -o $@

$(BUILD)/ods5_indexf_chain_selftest: tests/ods5_indexf_chain_selftest.c $(VOLUME_SRCS) include/ods2_volume.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_indexf_chain_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods5_write_selftest: tests/ods5_write_selftest.c src/ods2_init.c include/ods2_init.h $(VOLUME_SRCS) include/ods2_volume.h include/ods5_names.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_write_selftest.c src/ods2_init.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods5_review_selftest: tests/ods5_review_selftest.c src/ods2_init.c include/ods2_init.h $(VOLUME_SRCS) include/ods2_volume.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods5_review_selftest.c src/ods2_init.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_time_selftest: tests/ods2_time_selftest.c src/ods2_time.c include/ods2_time.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_time_selftest.c src/ods2_time.c -o $@

$(BUILD)/ods2_file_alloc_selftest: tests/ods2_file_alloc_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_file_alloc_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_dir_order_selftest: tests/ods2_dir_order_selftest.c $(VOLUME_SRCS) include/ods2_volume.h include/ods2_directory.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_dir_order_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_integrity_selftest: tests/ods2_integrity_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) -DODS2_FAULT_INJECTION $(SANFLAGS) tests/ods2_integrity_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_fid_selftest: tests/ods2_fid_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_fid_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_verlimit_selftest: tests/ods2_verlimit_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_verlimit_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_dir_eof_selftest: tests/ods2_dir_eof_selftest.c $(VOLUME_SRCS) include/ods2_volume.h include/ods2_directory.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_dir_eof_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_large_file_selftest: tests/ods2_large_file_selftest.c $(VOLUME_SRCS) include/ods2_volume.h include/ods2_header_build.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_large_file_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_record_attrs_selftest: tests/ods2_record_attrs_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_record_attrs_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_indexf_large_selftest: tests/ods2_indexf_large_selftest.c $(VOLUME_SRCS) include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) -D_DEFAULT_SOURCE tests/ods2_indexf_large_selftest.c $(VOLUME_SRCS) -o $@

$(BUILD)/ods2_acl_selftest: tests/ods2_acl_selftest.c src/ods2_acl.c include/ods2_acl.h include/ods2_ondisk.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_acl_selftest.c src/ods2_acl.c -o $@

$(BUILD)/ods2_records_selftest: tests/ods2_records_selftest.c src/ods2_records.c include/ods2_records.h include/ods2_volume.h | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_records_selftest.c src/ods2_records.c -o $@

$(BUILD)/ods2_text_var_selftest: tests/ods2_text_var_selftest.c $(VOLUME_SRCS) include/ods2_text_var.h include/ods2_volume.h samples/synthetic_disk.img | $(BUILD)
	$(CC) $(CFLAGS) $(SANFLAGS) tests/ods2_text_var_selftest.c $(VOLUME_SRCS) -o $@

ods2_init: tools/ods2_init.c src/ods2_init.c include/ods2_init.h $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_init.c src/ods2_init.c $(VOLUME_SRCS) -o $@

# --- CLI tools (built directly into the project root, e.g. ./ods2_ls,
#     not into build/, since that's where they're actually run from) ---

tools: $(MAIN_TOOLS)

dev-tools: $(DEV_TOOLS)

read_home_block: tools/read_home_block.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c include/ods2_validate.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/read_home_block.c src/ods2_validate.c src/ods2_checksum.c src/ods2_retrieval.c -o $@

read_file_header: tools/read_file_header.c include/ods2_ondisk.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/read_file_header.c -o $@

ods2_ls: tools/ods2_ls.c $(VOLUME_SRCS) src/ods2_wildcard.c include/ods2_volume.h include/ods2_wildcard.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_ls.c $(VOLUME_SRCS) src/ods2_wildcard.c -o $@

ods2_filedump: tools/ods2_filedump.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_filedump.c $(VOLUME_SRCS) -o $@

ods2_cat: tools/ods2_cat.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c include/ods2_volume.h include/ods2_path.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_cat.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c -o $@

ods2_mkdir: tools/ods2_mkdir.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_mkdir.c $(VOLUME_SRCS) -o $@

ods2_put: tools/ods2_put.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_put.c $(VOLUME_SRCS) -o $@

ods2_check_headers: tools/ods2_check_headers.c $(VOLUME_SRCS) include/ods2_volume.h include/ods2_validate.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_check_headers.c $(VOLUME_SRCS) -o $@

ods2_dump_root: tools/ods2_dump_root.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_dump_root.c $(VOLUME_SRCS) -o $@

ods2_dump_header: tools/ods2_dump_header.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_dump_header.c $(VOLUME_SRCS) -o $@

ods2_rm: tools/ods2_rm.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c include/ods2_volume.h include/ods2_path.h
	$(CC) $(CFLAGS) $(SANFLAGS) tools/ods2_rm.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c -o $@

ods2: tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c include/ods2_volume.h include/ods2_text_var.h include/ods2_records.h include/ods2_acl.h include/ods2_path.h include/ods2_wildcard.h third_party/linenoise/linenoise.h
	$(CC) $(CFLAGS) -D_DEFAULT_SOURCE -Ithird_party/linenoise $(SANFLAGS) tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c -o $@

# The release build of ods2 (-O2, no sanitizers) that tests/cli_deep_check.sh runs under a 4 MB stack: the compiler's inlining decides how large the stack frame of a recursive walk is (at -O2
# show_directory was built into walk_directories and 2,048 levels of directory then needed 16 MB), and a sanitizer build has other frames. Made in every `make test`, whatever the flags of the test.
$(BUILD)/ods2_stack: tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c include/ods2_volume.h include/ods2_text_var.h include/ods2_records.h include/ods2_acl.h include/ods2_path.h include/ods2_wildcard.h third_party/linenoise/linenoise.h | $(BUILD)
	$(CC) $(CFLAGS) -O2 -D_DEFAULT_SOURCE -Ithird_party/linenoise tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c -o $@

# The sanitizer gate: ods2 is built with -fsanitize=address,undefined (SANFLAGS), so `make test` already runs every cli_*_check.sh under the
# sanitizers. `make sancheck` says so, refuses a binary that is not sanitized, and runs the long-argument test and every cli_*_check.sh again, in two passes
# without the unit tests' output:
#   pass 1, the normal build (AddressSanitizer + UBSan): UBSAN_OPTIONS=halt_on_error=1 ends the tool with status 1 at a UB report, and ASAN_OPTIONS=log_path writes
#     every AddressSanitizer report to a file, so a run whose output and status a test throws away (about 300 of the cli tests' 800 calls) is still seen;
#   pass 2, `make sancheck-ub`: the tools built with -fsanitize=undefined alone, whose runtime (unlike the combined one: GCC 16, measured) honours
#     UBSAN_OPTIONS=log_path, so a UB report from any call, discarded output or not, leaves a file. The normal binaries are built again afterwards.
# Any report file, any "Sanitizer" or "runtime error" text in a test's output, or a failing test fails the target.
SAN_TESTS = tests/cli_longargs_check.sh tests/cli_*_check.sh
SAN_BINS = ods2 ods2_init ods2_fault ods2_put ods2_rm ods2_mkdir ods2_dump_header ods2_deep_make
.PHONY: sancheck sancheck-ub sancheck-run
sancheck: $(TESTS) $(SAN_BINS) $(BUILD)/ods2_make_loop tools
	@nm ods2 | grep -q '__asan_init' || { echo "ods2 is not built with -fsanitize=address,undefined"; exit 1; }
	@echo "sancheck pass 1: ods2 is built with -fsanitize=address,undefined"
	@$(MAKE) --no-print-directory sancheck-run SANWHAT="address,undefined" SAN_ENV_ASAN="log_path=$(CURDIR)/$(BUILD)/sanlog" SAN_ENV_UBSAN="halt_on_error=1:print_stacktrace=1"
	@echo "sancheck pass 2: the tools built with -fsanitize=undefined alone (its runtime logs to files)"
	@trap '$(MAKE) --no-print-directory -B $(SAN_BINS) tools > /dev/null 2>&1' EXIT INT TERM HUP; \
	$(MAKE) --no-print-directory -B SANFLAGS=-fsanitize=undefined $(SAN_BINS) tools || exit 1; \
	nm ods2 | grep -q '__ubsan' || { echo "the UBSan-only build did not happen"; exit 1; }; \
	rc=0; $(MAKE) --no-print-directory sancheck-run SANWHAT="undefined" SAN_ENV_ASAN="" SAN_ENV_UBSAN="print_stacktrace=1:log_path=$(CURDIR)/$(BUILD)/sanlog" || rc=1; exit $$rc
	@nm ods2 | grep -q '__asan_init' || { echo "the normal build was not restored"; exit 1; }
	@echo "sancheck: all cli tests clean under the sanitizers (both passes)"

sancheck-run:
	@rm -f $(BUILD)/sanlog.*; export ASAN_OPTIONS="$(SAN_ENV_ASAN)" UBSAN_OPTIONS="$(SAN_ENV_UBSAN)"; failed=0; \
	for u in $(TESTS); do ODS2_NOLOCK=1 $$u > $(BUILD)/sancheck.log 2>&1 || { echo "sancheck: FAIL $$u (it makes the images the cli tests use)"; failed=1; }; done; \
	for t in $(SAN_TESTS); do \
	    if sh $$t > $(BUILD)/sancheck.log 2>&1; then echo "sancheck: PASS $$t"; else echo "sancheck: FAIL $$t"; tail -5 $(BUILD)/sancheck.log; failed=1; fi; \
	    if grep -q 'Sanitizer\|runtime error' $(BUILD)/sancheck.log; then echo "sancheck: SANITIZER TEXT in $$t"; grep -m3 'Sanitizer\|runtime error' $(BUILD)/sancheck.log; failed=1; fi; \
	    if ls $(BUILD)/sanlog.* > /dev/null 2>&1; then echo "sancheck: SANITIZER REPORT FILE after $$t (a call whose output the test discards):"; head -12 $(BUILD)/sanlog.* | cut -c1-200; rm -f $(BUILD)/sanlog.*; failed=1; fi; \
	done; \
	if [ $$failed = 0 ]; then echo "sancheck: pass clean ($(SANWHAT))"; else echo "sancheck: pass FAILED ($(SANWHAT))"; exit 1; fi

# The same CLI with the fault-injection hook (ODS2_FAULT_AFTER_WRITES, see src/ods2_volume.c), for
# tests/fault_inject.py only: the ods2 people run has no hook.
ods2_fault: tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c include/ods2_volume.h include/ods2_text_var.h include/ods2_records.h include/ods2_acl.h include/ods2_path.h include/ods2_wildcard.h third_party/linenoise/linenoise.h
	$(CC) $(CFLAGS) -DODS2_FAULT_INJECTION -D_DEFAULT_SOURCE -Ithird_party/linenoise $(SANFLAGS) tools/ods2.c $(VOLUME_SRCS) src/ods2_path.c src/ods2_wildcard.c third_party/linenoise/linenoise.c -o $@

# Makes trees deeper than the 255 levels ods2 creates (ODS2_TEST_MAX_DIR_DEPTH, in this test build only), for
# tests/cli_deep_check.sh.
ods2_deep_make: tests/ods2_deep_make.c $(VOLUME_SRCS) include/ods2_volume.h
	$(CC) $(CFLAGS) -DODS2_FAULT_INJECTION $(SANFLAGS) tests/ods2_deep_make.c $(VOLUME_SRCS) -o $@

# `make test` runs the whole suite (test-run) and ends with how many checks passed and how many were skipped (a check that needs the VMS evidence tree, or a platform tool, says SKIP when it is not
# there): a line that says "all tests passed" with 400 checks skipped is not the same news. The flags of this make (a release build's -O2, no sanitizers) are handed on.
.PHONY: test test-run
test:
	@dir="$${TMPDIR:-samples}"; mkdir -p "$$dir"; log="$$dir/make_test.$$$$.log"; \
	( $(MAKE) --no-print-directory test-run SANFLAGS="$(SANFLAGS)" CFLAGS="$(CFLAGS)"; echo $$? > "$$log.rc" ) 2>&1 | tee "$$log"; \
	rc=$$(cat "$$log.rc" 2>/dev/null || echo 1); passes=$$(grep -c '^PASS' "$$log"); skips=$$(grep -c '^SKIP' "$$log"); fails=$$(grep -c '^FAIL' "$$log"); rm -f "$$log" "$$log.rc"; \
	if [ "$$rc" = 0 ] && [ "$$fails" -gt 0 ]; then echo "--- make test: $$fails FAIL line(s) although every script exited 0: FAILED ---"; rc=1; fi; \
	if [ "$$rc" = 0 ]; then \
		if [ "$$skips" -gt 0 ]; then echo "--- make test: $$passes checks passed, 0 failed, $$skips SKIPPED (VMS evidence or a platform tool not found: see the SKIP lines above) ---"; \
		else echo "--- make test: $$passes checks passed, 0 failed, none skipped ---"; fi; \
	else echo "--- make test: FAILED ($$fails FAIL line(s), exit $$rc) ---"; fi; exit $$rc

test-run: $(TESTS) $(BUILD)/ods2_make_loop $(BUILD)/ods2_stack tools ods2_put ods2_rm ods2_mkdir ods2_dump_header ods2_fault ods2_deep_make
	@[ -z "$(SANFLAGS)" ] || nm ods2 | grep -q '__asan_init' || { echo "ods2 is not built with the AddressSanitizer: a make sancheck that was stopped leaves the UBSan-only tools. Rebuild them: rm -f ods2 ods2_init ods2_fault ods2_put ods2_dump_header ods2_deep_make && make tools"; exit 1; }
	@[ -n "$(SANFLAGS)" ] || ! nm ods2 | grep -q '__asan_init' || { echo "this build has no sanitizers (make release), but ./ods2 was built with them and make would not rebuild it: the suite would test the wrong binary. Run make clean first"; exit 1; }
	@echo "--- ods2_ondisk_selftest ---"
	@$(BUILD)/ods2_ondisk_selftest
	@echo "--- ods2_checksum_selftest ---"
	@$(BUILD)/ods2_checksum_selftest
	@echo "--- ods2_validate_selftest ---"
	@$(BUILD)/ods2_validate_selftest
	@echo "--- ods2_bitmap_selftest ---"
	@$(BUILD)/ods2_bitmap_selftest
	@echo "--- ods2_indexf_selftest ---"
	@$(BUILD)/ods2_indexf_selftest
	@echo "--- ods2_retrieval_selftest ---"
	@$(BUILD)/ods2_retrieval_selftest
	@echo "--- ods2_root_header_selftest ---"
	@$(BUILD)/ods2_root_header_selftest
	@echo "--- ods2_directory_selftest ---"
	@$(BUILD)/ods2_directory_selftest
	@echo "--- ods2_volume_selftest ---"
	@ODS2_NOLOCK=1 $(BUILD)/ods2_volume_selftest   # it holds one read-only mount while it mounts the same image for write
	@echo "--- ods2_wildcard_selftest ---"
	@$(BUILD)/ods2_wildcard_selftest
	@echo "--- ods2_read_file_selftest ---"
	@$(BUILD)/ods2_read_file_selftest
	@echo "--- ods2_header_build_selftest ---"
	@$(BUILD)/ods2_header_build_selftest
	@echo "--- ods2_directory_write_selftest ---"
	@$(BUILD)/ods2_directory_write_selftest
	@echo "--- ods2_path_selftest ---"
	@$(BUILD)/ods2_path_selftest
	@echo "--- ods2_dirsearch_selftest ---"
	@$(BUILD)/ods2_dirsearch_selftest
	@echo "--- ods2_versions_selftest ---"
	@$(BUILD)/ods2_versions_selftest
	@echo "--- ods2_time_selftest ---"
	@$(BUILD)/ods2_time_selftest
	@echo "--- ods2_file_alloc_selftest ---"
	@$(BUILD)/ods2_file_alloc_selftest
	@echo "--- ods2_dir_order_selftest ---"
	@$(BUILD)/ods2_dir_order_selftest
	@echo "--- ods2_dir_eof_selftest ---"
	@$(BUILD)/ods2_dir_eof_selftest
	@echo "--- ods2_verlimit_selftest ---"
	@$(BUILD)/ods2_verlimit_selftest
	@echo "--- ods2_fid_selftest ---"
	@$(BUILD)/ods2_fid_selftest
	@echo "--- ods2_integrity_selftest ---"
	@$(BUILD)/ods2_integrity_selftest
	@echo "--- ods2_large_file_selftest ---"
	@$(BUILD)/ods2_large_file_selftest
	@echo "--- ods2_record_attrs_selftest ---"
	@$(BUILD)/ods2_record_attrs_selftest
	@echo "--- ods2_indexf_large_selftest ---"
	@$(BUILD)/ods2_indexf_large_selftest
	@echo "--- ods2_acl_selftest ---"
	@$(BUILD)/ods2_acl_selftest
	@echo "--- ods2_newver_selftest ---"
	@$(BUILD)/ods2_newver_selftest
	@echo "--- ods2_records_selftest ---"
	@$(BUILD)/ods2_records_selftest
	@echo "--- ods2_text_var_selftest ---"
	@$(BUILD)/ods2_text_var_selftest
	@echo "--- ods5_names_selftest ---"
	@$(BUILD)/ods5_names_selftest
	@echo "--- ods5_directory_selftest ---"
	@$(BUILD)/ods5_directory_selftest
	@echo "--- ods5_header_selftest ---"
	@$(BUILD)/ods5_header_selftest
	@echo "--- ods5_indexf_chain_selftest ---"
	@$(BUILD)/ods5_indexf_chain_selftest
	@echo "--- ods5_write_selftest ---"
	@$(BUILD)/ods5_write_selftest
	@echo "--- ods5_review_selftest ---"
	@$(BUILD)/ods5_review_selftest
	@echo "--- CLI file version checks ---"
	@sh tests/cli_versions_check.sh
	@echo "--- cli_newver_check (COPY makes a new version) ---"
	@sh tests/cli_newver_check.sh
	@echo "--- cli_newver_vms_check (against the directories VMS wrote) ---"
	@sh tests/cli_newver_vms_check.sh
	@echo "--- cli_purge_check (PURGE) ---"
	@sh tests/cli_purge_check.sh
	@echo "--- cli_typewild_check (TYPE with wildcards and lists) ---"
	@sh tests/cli_typewild_check.sh
	@echo "--- cli_setfile_check (SET FILE/PROTECTION and /OWNER_UIC) ---"
	@sh tests/cli_setfile_check.sh
	@echo "--- cli_setfile_ext_check (SET FILE/OWNER_UIC reaches every extension header) ---"
	@sh tests/cli_setfile_ext_check.sh
	@echo "--- cli_exthdr_vms_check (the extension headers ods2v2 makes have the layout of the VMS-made ones: the extension-header change) ---"
	@sh tests/cli_exthdr_vms_check.sh
	@echo "--- cli_exthdr_attr_check (the record-attribute fields of the extension headers: the extension-header change, item 6) ---"
	@sh tests/cli_exthdr_attr_check.sh
	@echo "--- cli_extseq_check (an extension header's back link must carry the primary header's sequence number) ---"
	@sh tests/cli_extseq_check.sh
	@echo "--- cli_wo_vms_check (TYPE, PURGE, SET FILE against what VMS did) ---"
	@sh tests/cli_wo_vms_check.sh
	@echo "--- cli_longargs_check (the sanitizer gate for command parsing: long arguments) ---"
	@if [ -z "$(SANFLAGS)" ]; then echo "SKIP: cli_longargs_check needs the sanitizers (this is a release build: make sancheck runs it)"; else sh tests/cli_longargs_check.sh; fi
	@echo "--- cli_dirhdr_check (a new directory's header as VMS makes it) ---"
	@sh tests/cli_dirhdr_check.sh
	@echo "--- cli_dirhdr_vms_check (against the directories VMS made) ---"
	@sh tests/cli_dirhdr_vms_check.sh
	@echo "--- cli_filehdr_vms_check (the file header rule in the VMS-made images) ---"
	@sh tests/cli_filehdr_vms_check.sh
	@echo "--- cli_filehdr_check (a user file's header as VMS writes it: RECPROT 0, no CONTIG, HIGHWATER = HIBLK + 1) ---"
	@sh tests/cli_filehdr_check.sh
	@echo "--- cli_mfd_check (file 4 of a new volume: RECPROT 0xFE00, revision 1, as INITIALIZE writes it) ---"
	@sh tests/cli_mfd_check.sh
	@echo "--- cli_zerofill_check (a new directory or file shows no old data of the free blocks it was given) ---"
	@sh tests/cli_zerofill_check.sh
	@echo "--- cli_scbcheck_check (ods5check checks the storage control block against the home block) ---"
	@sh tests/cli_scbcheck_check.sh
	@echo "--- cli_maxfiles_check (ods2_init clips --maxfiles as VMS INITIALIZE clips /MAXIMUM_FILES) ---"
	@sh tests/cli_maxfiles_check.sh
	@echo "--- cli_notmp_check (no C source names /tmp) ---"
	@sh tests/cli_notmp_check.sh
	@echo "--- cli_rename_check (RENAME within one directory against what VMS does, PLAN_WRITE_OPS item 5 step 1) ---"
	@sh tests/cli_rename_check.sh
	@echo "--- cli_linkcount_check (ods5check: a link count that is not the number of entries, HARDLINKS) ---"
	@sh tests/cli_linkcount_check.sh
	@echo "--- cli_dir_delete_check (DELETE never removes the last entry of a non-empty directory; ods5check: a directory entered k times, a cycle) ---"
	@sh tests/cli_dir_delete_check.sh
	@echo "--- cli_quota_check (a volume with active disk quotas, [000000]QUOTA.SYS, is not written unless --ignore-quota; QUOTA.SYS is protected) ---"
	@sh tests/cli_quota_check.sh
	@echo "--- cli_rename_dir_check (RENAME of a directory: within the parent, to another parent, the refusals, the finish of a stopped move: step 3) ---"
	@sh tests/cli_rename_dir_check.sh
	@echo "--- cli_rename_wild_check (RENAME with wildcards: step 4) ---"
	@sh tests/cli_rename_wild_check.sh
	@echo "--- cli_import_prune_check (IMPORT/NEW_VERSION never deletes a file the same IMPORT made) ---"
	@sh tests/cli_import_prune_check.sh
	@echo "--- cli_path_refuse_check (a directory spelling that does not fit is refused, never cut; EXPORT without a version takes the highest) ---"
	@sh tests/cli_path_refuse_check.sh
	@echo "--- cli_header_name_check (RENAME of a file whose header is damaged is refused, nothing written) ---"
	@sh tests/cli_header_name_check.sh
	@echo "--- cli_fold_table_check (the case-folding table is what its generator writes, and carries the Unicode licence notice) ---"
	@sh tests/cli_fold_table_check.sh
	@echo "--- cli_mpoffset_check (ods5check: the map starts at or above what the name needs, the slack zero) ---"
	@sh tests/cli_mpoffset_check.sh
	@echo "--- cli_versorder_check (versions of a name stored out of order: reads as VMS, changes refused, BAD_VERSORDER: H1) ---"
	@sh tests/cli_versorder_check.sh
	@echo "--- cli_commaesc_check (an escaped comma in a file name is no list separator) ---"
	@sh tests/cli_commaesc_check.sh
	@echo "--- CLI directory wildcard checks ---"
	@sh tests/cli_dir_wildcard_check.sh
	@echo "--- CLI directory loop checks ---"
	@sh tests/cli_dir_loop_check.sh
	@echo "--- CLI large file checks ---"
	@sh tests/cli_large_file_check.sh
	@echo "--- CLI exit status checks ---"
	@sh tests/cli_exit_status_check.sh
	@echo "--- CLI record attribute checks ---"
	@sh tests/cli_record_attrs_check.sh
	@echo "--- CLI volume label check ---"
	@sh tests/cli_volume_label_check.sh
	@echo "--- CLI ODS-5 volume check ---"
	@sh tests/cli_ods5_volume_check.sh
	@echo "--- CLI ODS-5 names check ---"
	@sh tests/cli_ods5_names_check.sh
	@echo "--- CLI ODS-5 files check ---"
	@sh tests/cli_ods5_files_check.sh
	@echo "--- cli_ods5_write_check ---"
	@sh tests/cli_ods5_write_check.sh
	@echo "--- cli_ods5_init_check ---"
	@sh tests/cli_ods5_init_check.sh
	@echo "--- cli_nmx_check (file numbers above 65535) ---"
	@sh tests/cli_nmx_check.sh
	@echo "--- cli_verlimit_check ---"
	@sh tests/cli_verlimit_check.sh
	@echo "--- cli_lock_check ---"
	@sh tests/cli_lock_check.sh
	@echo "--- cli_volume_end_check ---"
	@sh tests/cli_volume_end_check.sh
	@echo "--- cli_volsize_zero_check ---"
	@sh tests/cli_volsize_zero_check.sh
	@echo "--- cli_delete_wildcard_check ---"
	@sh tests/cli_delete_wildcard_check.sh
	@echo "--- cli_delete_wildcard_ods5_check ---"
	@sh tests/cli_delete_wildcard_ods5_check.sh
	@echo "--- cli_stream_attrs_check ---"
	@sh tests/cli_stream_attrs_check.sh
	@echo "--- cli_dirname_check ---"
	@sh tests/cli_dirname_check.sh
	@echo "--- cli_escdot_check ---"
	@sh tests/cli_escdot_check.sh
	@echo "--- cli_spool_check ---"
	@sh tests/cli_spool_check.sh
	@echo "--- cli_hugevol_check ---"
	@sh tests/cli_hugevol_check.sh
	@echo "--- cli_frag_check ---"
	@sh tests/cli_frag_check.sh
	@echo "--- cli_indexf_ext_check ---"
	@sh tests/cli_indexf_ext_check.sh
	@echo "--- cli_indexf_stall_check ---"
	@sh tests/cli_indexf_stall_check.sh
	@echo "--- cli_bitmap_check ---"
	@sh tests/cli_bitmap_check.sh
	@echo "--- cli_verorder_check ---"
	@sh tests/cli_verorder_check.sh
	@echo "--- cli_dirsearch_check ---"
	@sh tests/cli_dirsearch_check.sh
	@echo "--- cli_cluster_check ---"
	@sh tests/cli_cluster_check.sh
	@echo "--- cli_checker_sample_check ---"
	@sh tests/cli_checker_sample_check.sh
	@echo "--- cli_hostfull_check ---"
	@sh tests/cli_hostfull_check.sh
	@echo "--- cli_ods5_integrity_check ---"
	@sh tests/cli_ods5_integrity_check.sh
	@echo "--- cli_deep_check (trees deeper than 255 levels) ---"
	@sh tests/cli_deep_check.sh
	@echo "--- fault_inject (interrupted writes) ---"
	@python3 tests/fault_inject.py --quick
	@echo "--- cli_ods5_review_check ---"
	@sh tests/cli_ods5_review_check.sh
	@echo "--- cli_records_check ---"
	@sh tests/cli_records_check.sh
	@echo "--- CLI recursive DIR regression check ---"
	@if command -v timeout >/dev/null 2>&1; then \
		rm -f samples/cli_regression_disk.img; \
		cp samples/synthetic_disk.img samples/cli_regression_disk.img; \
		output=$$(timeout 10 ./ods2 samples/cli_regression_disk.img DIR "[...]*.*" 2>&1); \
		rc=$$?; \
		if [ $$rc -eq 124 ]; then \
			echo "FAIL: recursive DIR timed out - likely an infinite recursion regression" \
				"(root's self-referential 000000.DIR entry being treated as a real" \
				"subdirectory - see list_directory_recursive() in tools/ods2.c)"; \
			exit 1; \
		fi; \
		count=$$(echo "$$output" | grep -c "^Directory \[000000\]$$"); \
		if [ "$$count" -ne 1 ]; then \
			echo "FAIL: root listed $$count times during recursive DIR (expected exactly 1) -" \
				"likely the same self-reference regression"; \
			exit 1; \
		fi; \
		rm -f samples/cli_regression_disk.img; \
		echo "PASS: recursive DIR on root terminates correctly, root listed exactly once" \
			"(regression check for a real infinite-recursion bug found via real testing)"; \
	else \
		echo "SKIP: 'timeout' command not available on this platform - this check" \
			"needs it to safely test for infinite recursion without hanging the build"; \
	fi
	@echo "--- all tests passed ---"
	@echo ""
	@echo "Tools built: $(MAIN_TOOLS)"
	@echo "(Additional single-purpose/diagnostic tools available via 'make dev-tools':"
	@echo " $(DEV_TOOLS))"

# 75,000 real files on ODS-2 and ODS-5 (file numbers past 65535); about 3 minutes
test-large: tools ods2_dump_header
	@echo "--- cli_nmx_big_check ---"
	@sh tests/cli_nmx_big_check.sh
	@echo "--- cli_frag_check (12,000 files: 6,000 extents, more than 64 extension headers) ---"
	@FRAG_FILES=12000 sh tests/cli_frag_check.sh

release: CFLAGS += -O2
release: SANFLAGS =
release: test

clean:
	rm -rf $(BUILD)
	rm -f $(TOOLS) ods2_fault ods2_deep_make
	rm -f samples/synthetic_disk.img samples/synthetic_disk_working.img samples/synthetic_disk_v0.img
	rm -f samples/dirsearch_disk.img samples/dirsearch_order_ok.img samples/dirsearch_order_bad.img samples/versions_disk.img samples/versions_cli_disk.img samples/cli_wildcard_disk.img samples/cli_loop_disk.img samples/file_alloc_disk.img samples/dir_order_disk.img samples/dir_eof_disk.img samples/large_file_disk.img samples/cli_status_disk.img samples/cli_attrs_disk.img samples/record_attrs_disk.img samples/indexf_large_disk.img samples/text_var_disk.img samples/cli_label_disk.img samples/cli_label_orig.img samples/verlimit_disk.img samples/fid_disk.img samples/integrity_disk.img samples/cli_verlimit_disk.img samples/cli_lock_disk.img
	rm -f samples/cli_volend_disk.img samples/cli_volend_disk.img.bitmap samples/cli_delwild_disk.img
	rm -rf samples/cli_stream_tmp samples/cli_dirname_tmp samples/cli_volend_tmp samples/cli_volsize0_tmp samples/cli_delwild5_tmp
	rm -f $(TOOLS) ods2_fault ods2_deep_make
