#!/bin/sh
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
#
# cli_newver_vms_check.sh - COPY to a new version against the directories VMS itself wrote (step 0 of PLAN_WRITE_OPS: on VAX V7.3 and V8.4): tests/newver_vms_compare.py. The containers are VMS-made (not part of this repository): NEWVER_VMS_DIR, default
# ~/tmp/vms-evidence/wo, holding alpha84/img/alpha84-copy-{2,5}.img and vax73/img/vax73-copy-2.img. SKIP where they are not found. Called by `make test`.
D=${NEWVER_VMS_DIR:-${VMS_EVIDENCE_DIR:-$HOME/tmp/vms-evidence}/wo}
fails=0
run_one() { # run_one <level> <image>
    if [ ! -f "$2" ]; then echo "SKIP: $2 not found (the VMS-made containers of PLAN_WRITE_OPS step 0)"; return; fi
    python3 -I tests/newver_vms_compare.py "$1" "$2" || fails=$((fails + 1))
}
run_one 2 "$D/alpha84/img/alpha84-copy-2.img"
run_one 5 "$D/alpha84/img/alpha84-copy-5.img"
run_one 2 "$D/vax73/img/vax73-copy-2.img"
if [ $fails -ne 0 ]; then echo "cli_newver_vms_check: $fails FAILED"; exit 1; fi
echo "cli_newver_vms_check: done"
