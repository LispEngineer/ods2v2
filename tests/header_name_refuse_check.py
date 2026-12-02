#!/usr/bin/env python3
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
"""header_name_refuse_check.py - RENAME of a file whose header is damaged (IDOFFSET / MPOFFSET not usable) is refused and writes nothing.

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


def patch_raw(img, spec, fn):
    num = DS.fnum(img, spec)
    lbn = DS._header_lbn(img, num)
    with open(img, 'r+b') as f:
        f.seek(lbn * 512)
        hb = bytearray(f.read(512))
        fn(hb)
        struct.pack_into('<H', hb, 510, sum(struct.unpack_from('<255H', hb, 0)) & 0xffff)
        f.seek(lbn * 512)
        f.write(bytes(hb))


def pinned(work):
    """what only one guard decides: a level 5 name length of 255 behind a zero back link (the rename's own read of the name area), and a level 2 ident area of 20 bytes (IDOFFSET 40, MPOFFSET 50) on the
    two other paths that write the header: a stopped rename finished (the same name again) and a case-only rename (ODS-5)"""
    host = os.path.join(work, 'host2')
    os.makedirs(host, exist_ok=True)
    with open(os.path.join(host, 'Hello.txt'), 'w') as f:
        f.write('hello\n')
    base = os.path.join(work, 'pin5.img')
    rc, out = run([INIT, base, '8192', '--structure=5', '--label=E79'])
    assert rc == 0, out
    rc, out = run([ODS2, base, 'IMPORT %s [000000]' % host])
    assert rc == 0, out
    spec = '[000000]Hello.txt;1'

    def case(desc, mutate, cmd):
        img = os.path.join(work, 'pin_case.img')
        shutil.copy(base, img)
        patch_raw(img, spec, mutate)
        before = sha(img)
        rc, out = run([ODS2, img, cmd])
        bad = 'AddressSanitizer' in out or 'runtime error' in out or rc < 0 or rc > 125
        check('ODS-5 %s: refused, exit 1, no sanitizer report, the image unchanged' % desc,
              not bad and rc == 1 and re.search(r'(?m)^[-%]\w+-[EF]-', out) is not None and sha(img) == before, (rc, out[-400:]))

    def namelen255(hb):
        hb[hb[0] * 2 + 1] = 255
        hb[66:72] = bytes(6)

    def level2_ident(name):
        def fn(hb):
            hb[7] = 2                                 # structure level 2 (a level 2 ident area: the 20-byte name, then the revision and the dates)
            hb[1] = 50                                # MPOFFSET: an ident area of 20 bytes
            hb[80:100] = name.ljust(20).encode()
        return fn
    case('a name length of 255 behind a zero back link', namelen255, 'RENAME [000000]Hello.txt [000000]ZZ.TXT')
    case('a level 2 ident area of 20 bytes, a stopped rename finished (the header spells the name in another case)', level2_ident('HELLO.TXT;1'), 'RENAME [000000]Hello.txt [000000]Hello.txt')
    case('a level 2 ident area of 20 bytes, a rename that changes only the case', level2_ident('Hello.txt;1'), 'RENAME [000000]Hello.txt [000000]HELLO.TXT')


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
            # the long name (the library refuses it by itself for most damaged areas) and a short one (the rename's own check of the name area is then the only guard for some)
            for newname in ('A_MUCH_LONGER_NEW_NAME.TXT', 'ZZ.TXT'):
                for idoff, mpoff, must_refuse in ((0, None, False), (39, None, False), (None, 39, False), (50, 40, False), (255, 255, False), (250, 255, False), (200, 100, False), (40, 40, False),
                                                  (45, 45, False),
                                                  #S2: an ident area of 20 to 37 bytes at level 2 (IDOFFSET 40, MPOFFSET 50 to 58): the revision and the date would go into the map area;
                                                  # and 10 bytes at the end of the block (245, 255; back link zero: refused by the rename's own check, with the short name that check is the only guard)
                                                  (None, 50, level == 2), (None, 55, level == 2), (None, 58, level == 2), (245, 255, False), (240, 255, False)):
                    for zero in (False, True):
                        tag = 'level %d IDOFFSET=%s MPOFFSET=%s%s, new name %s' % (level, idoff, mpoff, ' back link zero' if zero else '', newname)
                        img = os.path.join(work, 'dmg%d.img' % level)
                        shutil.copy(base, img)
                        patch(img, spec, idoff, mpoff, zero)
                        before = sha(img)
                        lbn = DS._header_lbn(img, DS.fnum(img, spec))
                        hdr_before = open(img, 'rb').read()[lbn * 512:lbn * 512 + 512]
                        rc, out = run([ODS2, img, 'RENAME [000000]HELLO.TXT [000000]%s' % newname])
                        bad = 'AddressSanitizer' in out or 'runtime error' in out or rc < 0 or rc > 125
                        hdr_after = open(img, 'rb').read()[lbn * 512:lbn * 512 + 512]
                        refused = re.search(r'(?m)^[-%]\w+-[EF]-', out) is not None and sha(img) == before and re.search(r'not renamed|it is not changed', out.lower()) is not None
                        if zero or must_refuse:
                            # an adopted header (it names no entry), or a header whose ident area is too small for what a rename writes: the new name and the revision would be written into
                            # it, so it is refused, nothing written
                            check('%s: RENAME is refused, no sanitizer report, container unchanged' % tag, not bad and refused and rc == 1, (rc, out[-500:]))
                        else:
                            # the header does not hold this entry's name that can be read: the entry is an alias, only the directory changes. Whatever the command does, it does not write
                            # the file's own header
                            check('%s: no sanitizer report, the file header is not written' % tag, not bad and hdr_after == hdr_before, (rc, out[-500:]))
        pinned(work)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print('header_name_refuse_check: %d PASS, %d FAIL' % (passes, fails))
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
