#!/bin/sh
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
#
# cli_header_name_check.sh - RENAME of a file whose header is damaged (IDOFFSET / MPOFFSET not usable) is refused and writes nothing (review 79 E1). The checks are in
# tests/header_name_refuse_check.py. Called by `make test`; run from the project root.
TMPDIR="${TMPDIR:-samples}"
export TMPDIR
python3 -I tests/header_name_refuse_check.py
