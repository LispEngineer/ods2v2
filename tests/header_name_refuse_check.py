#!/usr/bin/env python3
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
"""header_name_refuse_check.py - RENAME of a file whose header is damaged (IDOFFSET / MPOFFSET not usable) is refused and writes nothing (review 79 E1).

rename_impl reached ods2_header_set_name for a primary or adopted entry without a successful ods5_read_ident, and the function trusted the header's own IDOFFSET and MPOFFSET: an ident area that
starts below byte 80, a map offset below the ident offset (a negative length for the zero fill) or an ident area at the end of the block wrote past the 512-byte header buffer on the stack.
The header is damaged here by a host patch (checksum recomputed, so the header still reads as a header), for both levels, with the back link kept (a primary entry) and zeroed (an adopted header).
A refusal is an error message, "not renamed", exit status as for any refused RENAME, no sanitizer report, and the container byte for byte as it was. A header with a usable ident area (the control)
is renamed. Run from the project root (./ods2, ./ods2_init built)."""
import hashlib
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dirstate as DS   # noqa: E402

passes = fails = 0
ODS2 = './ods2'
INIT = './ods2_init'


def check(desc, ok, detail=''):
    global passes, fails
    if ok:
        passes += 1
        print('PASS: ' + desc)
    else:
        fails += 1
        print('FAIL: ' + desc)
        if detail:
            print('      ' + str(detail)[-900:].replace('\n', '\n      '))


def run(args):
    p = subprocess.run(args, capture_output=True, text=True, errors='replace')
    return p.returncode, p.stdout + p.stderr


def sha(p):
    return hashlib.sha256(open(p, 'rb').read()).hexdigest()


def patch(img, spec, idoff, mpoff, zero_backlink):
    num = DS.fnum(img, spec)
    lbn = DS._header_lbn(img, num)
    with open(img, 'r+b') as f:
        f.seek(lbn * 512)
        hb = bytearray(f.read(512))
        if idoff is not None:
            hb[0] = idoff
        if mpoff is not None:
            hb[1] = mpoff
        if zero_backlink:
            hb[66:72] = bytes(6)
        struct.pack_into('<H', hb, 510, sum(struct.unpack_from('<255H', hb, 0)) & 0xffff)
        f.seek(lbn * 512)
        f.write(bytes(hb))


def main():
    work = tempfile.mkdtemp(prefix='e79_', dir=os.environ.get('TMPDIR', 'samples'))
    host = os.path.join(work, 'host')
    os.makedirs(host)
    with open(os.path.join(host, 'hello.txt'), 'w') as f:
        f.write('hello\n')
    try:
        for level in (2, 5):
            base = os.path.join(work, 'base%d.img' % level)
            rc, out = run([INIT, base, '8192', '--structure=%d' % level, '--label=E79'])
            assert rc == 0, out
            rc, out = run([ODS2, base, 'IMPORT %s [000000]' % host])
            assert rc == 0, out
            spec = '[000000]HELLO.TXT;1'
            # a header as it is: renamed (the control)
            img = os.path.join(work, 'ctl%d.img' % level)
            shutil.copy(base, img)
            rc, out = run([ODS2, img, 'RENAME [000000]HELLO.TXT [000000]WORLD.TXT'])
            rc2, out2 = run([ODS2, img, 'DIR [000000]*.TXT'])
            check('level %d: control, a usable header is renamed' % level, rc == 0 and 'WORLD.TXT' in out2.upper() and 'HELLO.TXT' not in out2.upper(), (rc, out, out2))
            for idoff, mpoff in ((0, None), (39, None), (None, 39), (50, 40), (255, 255), (250, 255), (200, 100), (40, 40), (45, 45)):
                for zero in (False, True):
                    tag = 'level %d IDOFFSET=%s MPOFFSET=%s%s' % (level, idoff, mpoff, ' back link zero' if zero else '')
                    img = os.path.join(work, 'dmg%d.img' % level)
                    shutil.copy(base, img)
                    patch(img, spec, idoff, mpoff, zero)
                    before = sha(img)
                    lbn = DS._header_lbn(img, DS.fnum(img, spec))
                    hdr_before = open(img, 'rb').read()[lbn * 512:lbn * 512 + 512]
                    rc, out = run([ODS2, img, 'RENAME [000000]HELLO.TXT [000000]A_MUCH_LONGER_NEW_NAME.TXT'])
                    bad = 'AddressSanitizer' in out or 'runtime error' in out or rc < 0 or rc > 125
                    hdr_after = open(img, 'rb').read()[lbn * 512:lbn * 512 + 512]
                    if zero:
                        # an adopted header (it names no entry): the new name would be written into the header, so a header whose name area cannot be read is refused
                        check('%s: RENAME is refused, no sanitizer report, container unchanged' % tag,
                              not bad and re.search(r'(?m)^[-%]\w+-[EF]-', out) is not None and sha(img) == before and 'not renamed' in out.lower(), (rc, out[-500:]))
                    else:
                        # the header does not hold this entry's name that can be read: the entry is an alias, only the directory changes. Whatever the command does, it does not touch the header
                        # outside the one block of the file's own header and it does not write that header
                        check('%s: no sanitizer report, the file header is not written' % tag, not bad and hdr_after == hdr_before, (rc, out[-500:]))
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print('header_name_refuse_check: %d PASS, %d FAIL' % (passes, fails))
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
