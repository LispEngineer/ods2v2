#!/bin/sh
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
#
# cli_fold_table_check.sh - src/ods5_fold_table.h is exactly what tools/gen_ods5_fold.py writes (Unicode 16.0.0, the version the generator pins), and carries the Unicode licence notice.
# SKIPs the comparison when this Python's unicodedata is another version (the generator refuses to run). Called by `make test`; run from the project root.
TMPDIR="${TMPDIR:-samples}"
fails=0
if python3 -I tools/gen_ods5_fold.py > "$TMPDIR/fold_gen.h" 2> "$TMPDIR/fold_gen.err"; then
    if cmp -s "$TMPDIR/fold_gen.h" src/ods5_fold_table.h; then echo "PASS: src/ods5_fold_table.h is what tools/gen_ods5_fold.py writes"; else echo "FAIL: src/ods5_fold_table.h differs from the generator's output"; fails=1; fi
else
    if grep -q "this Python has Unicode" "$TMPDIR/fold_gen.err"; then echo "SKIP: $(cat "$TMPDIR/fold_gen.err")"; else echo "FAIL: the generator failed: $(cat "$TMPDIR/fold_gen.err")"; fails=1; fi
fi
rm -f "$TMPDIR/fold_gen.h" "$TMPDIR/fold_gen.err"
if grep -q 'Unicode License v3' src/ods5_fold_table.h && grep -q 'UNICODE LICENSE V3' LICENSE && grep -q 'Copyright (c) 1991-2024 Unicode, Inc.' src/ods5_fold_table.h; then echo "PASS: the table names the Unicode License v3 and LICENSE carries its text"; else echo "FAIL: the Unicode licence notice is missing from the table header or from LICENSE"; fails=1; fi
[ "$fails" -eq 0 ] || exit 1
echo "cli_fold_table_check: all checks passed"
