#!/bin/sh
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
#
# cli_path_refuse_check.sh - a directory spelling that does not fit a fixed buffer is refused, never cut (PURGE over a tree, a relative path under a long default directory); EXPORT without a version
# takes the highest (review 79 A1, A2, A3). The checks are in tests/path_refuse_check.py. Called by `make test`; run from the project root.
TMPDIR="${TMPDIR:-samples}"
export TMPDIR
python3 -I tests/path_refuse_check.py
