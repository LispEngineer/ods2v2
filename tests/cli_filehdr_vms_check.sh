#!/bin/sh
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
#
# cli_filehdr_vms_check.sh - the rule of the file-header change (RECPROT 0, no CONTIG, HIGHWATER = HIBLK + 1 for a user file) holds in the VMS-made ODS-2 images of ods5-cli's corpus and the VMS
# step 0 containers: tests/filehdr_vms_rule.py. VMS_CORPUS_DIR (default $VMS_EVIDENCE_DIR, else ~/tmp/vms-evidence) holds alpha84-ods2.img (V8.4-2L2) and alpha732-ods2.img (V7.3-2); WO_VMS_DIR
# (default $VMS_EVIDENCE_DIR, else ~/tmp/vms-evidence/wo) holds vax73/img/vax73-copy-2.img (VAX V7.3) and alpha84/img/alpha84-copy-2.img (V8.4). SKIP where not found. Called by `make test`.
C=${VMS_CORPUS_DIR:-${VMS_EVIDENCE_DIR:-$HOME/tmp/vms-evidence}}
D=${WO_VMS_DIR:-${VMS_EVIDENCE_DIR:-$HOME/tmp/vms-evidence}/wo}
fails=0
for img in "$C/alpha84-ods2.img" "$C/alpha732-ods2.img" "$D/vax73/img/vax73-copy-2.img" "$D/alpha84/img/alpha84-copy-2.img"; do
    if [ ! -f "$img" ]; then echo "SKIP: $img not found (VMS-made ODS-2 images)"; continue; fi
    python3 -I tests/filehdr_vms_rule.py "$img" || fails=$((fails + 1))
done
if [ $fails -ne 0 ]; then echo "cli_filehdr_vms_check: $fails FAILED"; exit 1; fi
echo "cli_filehdr_vms_check: done"
