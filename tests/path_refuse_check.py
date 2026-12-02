#!/usr/bin/env python3
# MIT License - Copyright (c) 2026 Douglas P. Fields, Jr. (symbolics@lisp.engineer) (see LICENSE)
"""path_refuse_check.py - a directory spelling that does not fit a fixed buffer is refused, never cut; EXPORT reads "no version" as the highest (review 79 A1, A2, A3).

A1  PURGE over a tree copied the walk's directory spelling into a fixed 2,048-byte buffer, cut it, and looked the cut spelling up again: with two directories whose spellings are the same up to the
    2,047th character, a version in the wrong directory was deleted ("[..K.<35 T>]F.TXT;1 deleted" while the 40-T directory kept ;3 and ;2). SET FILE/VERSION_LIMIT kept the last directory the same
    way, so the second of two directories with one cut spelling was skipped.
A2  a relative path under a long default directory (SET DEFAULT) was joined into a fixed buffer without looking at the result: TYPE, DELETE and COPY acted in ANOTHER directory with exit 0.
A3  EXPORT with no version typed exported every version to one host name (with /OVERWRITE the OLDEST one stayed); no version means the highest, as for COPY and TYPE (README: ";0 / no version
    mean the highest").
The long tree is made by IMPORT (ODS-5: ten directories of 200 characters, K, and under K directories of 35, 36, 40 and 37 ("T*35-A") characters; the 40-character directory's F.TXT has three versions, made by
IMPORT/NEW_VERSION of three host names that fold to one). Review 80 added the boundary and the shape that made the version-limit walk skip a directory: a directory of exactly 2,048
characters (T*36, two versions), one of 2,049 that sorts BEFORE the one of 2,047 and cuts to it (T*35-A: "-" sorts before the "." of ".DIR"), and an F.TXT in [000000] that must survive a command
that acts in the master directory when it should have refused. Run from the project root (./ods2, ./ods2_init built)."""
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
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


def script(img, lines, work):
    path = os.path.join(work, 'cmd.txt')
    with open(path, 'w') as f:
        f.write('\n'.join(lines) + '\n')
    return run([ODS2, img, '@' + path])


def sha(p):
    return hashlib.sha256(open(p, 'rb').read()).hexdigest()


def mkvol(work, level, name, size='16384'):
    img = os.path.join(work, name)
    if os.path.exists(img):
        os.remove(img)
    rc, out = run([INIT, img, size, '--structure=%d' % level, '--label=R79'])
    assert rc == 0, out
    return img


def listing(img, spec):
    rc, out = run([ODS2, img, 'DIR %s' % spec])
    return sorted(re.sub(r'\s+;', ';', ln.strip()) for ln in out.split('\n') if re.match(r'^\S.*\s*;\d+\s*$', ln.strip()) and not ln.startswith(('Directory', 'Total', '%')))


def long_tree(work, part='a', ext=True):
    """host tree: ten directories of 200 characters (2,009 characters of spelling), then K, then T*35 (2,047 characters of spelling), T*36 (2,048), T*35-A (2,049, sorts before T*35) and T*40 (2,052). Part a: T35/F.TXT and T40/f.txt, T40/F.txt (versions 1 and 2 of F.TXT once
    imported); part b: T40/F.TXT (a third version). With a default version limit of 2 on the T40 directory the third version prunes the first: T40 holds F.TXT;2 and ;3, T35 holds F.TXT;1 (review 79's case)"""
    root = os.path.join(work, 'host_' + part + ('x' if ext else ''))
    shutil.rmtree(root, ignore_errors=True)
    cur = root
    names = []
    for i in range(10):
        nm = chr(ord('A') + i) * 200
        names.append(nm)
        cur = os.path.join(cur, nm)
    k = os.path.join(cur, 'K')
    t35 = os.path.join(k, 'T' * 35)
    t40 = os.path.join(k, 'T' * 40)
    t36 = os.path.join(k, 'T' * 36)
    t35a = os.path.join(k, 'T' * 35 + '-A')
    os.makedirs(t35)
    os.makedirs(t40)
    if ext:
        os.makedirs(t36)
        os.makedirs(t35a)
    if part == '0':
        pass
    elif part == 'a':
        open(os.path.join(t35, 'F.TXT'), 'w').write('only-copy-in-T35\n')
        for nm, body in (('f.txt', 'T40 version one\n'), ('F.txt', 'T40 version two\n')):
            open(os.path.join(t40, nm), 'w').write(body)
            if ext:
                open(os.path.join(t36, nm), 'w').write('T36 ' + body[4:])
        if ext:
            open(os.path.join(t35a, 'F.TXT'), 'w').write('only-copy-in-T35-A\n')
            open(os.path.join(root, 'F.TXT'), 'w').write('master directory F.TXT\n')
    else:
        for d in (t35, t35a) if ext else (t35,):
            os.rmdir(d)
        if ext:
            open(os.path.join(t36, 'F.TXT'), 'w').write('T36 version three\n')
        open(os.path.join(t40, 'F.TXT'), 'w').write('T40 version three\n')
    return root, names


def set_default_limit(img, parent_spec, name, limit):
    """the default version limit (FAT$W_VERSIONS, header offset 50) of the directory `name` that `parent_spec` lists (found by its file ID in DIR/FULL of the parent: the spelling of the directory itself
    is too long to type)"""
    import struct
    import dirstate as DS
    rc, out = run([ODS2, img, 'DIR/FULL %s*.DIR' % parent_spec])
    m = re.search(r'(?m)^%s\.DIR;1\s*\n\s*File ID:\s*\((\d+),' % re.escape(name), out)
    assert m, out[-300:]
    lbn = DS._header_lbn(img, int(m.group(1)))
    with open(img, 'r+b') as f:
        f.seek(lbn * 512)
        hb = bytearray(f.read(512))
        struct.pack_into('<H', hb, 50, limit)
        struct.pack_into('<H', hb, 510, sum(struct.unpack_from('<255H', hb, 0)) & 0xffff)
        f.seek(lbn * 512)
        f.write(bytes(hb))


def dir_blocks(text):
    """{last directory name (the one that ends the spelling): [versions of F.TXT]} from a DIR [000000...]F.TXT;* listing"""
    res = {}
    cur = None
    for ln in text.split('\n'):
        m = re.match(r'^Directory \[(.*)\]\s*$', ln)
        if m:
            cur = m.group(1).split('.')[-1]
            res.setdefault(cur, [])
            continue
        m = re.match(r'(?i)^F\.TXT\s*;(\d+)', ln)
        if m and cur is not None:
            res[cur].append(m.group(1))
    return res


def deep_default(names):
    return '[' + '.'.join(names) + ']'


def main():
    work = tempfile.mkdtemp(prefix='r79_', dir=os.environ.get('TMPDIR', 'samples'))
    try:
        a1_a2(work, False)        # review 79's tree: T35 and T40 (fails on b8ca0a8 for PURGE: the base deletes in the wrong directory)
        a1_a2(work, True)         # review 80's: and the boundary (T36), the directory that sorts first (T35-A), a file in the master directory
        a3(work)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print('path_refuse_check: %d PASS, %d FAIL' % (passes, fails))
    sys.exit(1 if fails else 0)


def a1_a2(work, ext):
    root0, names = long_tree(work, '0', ext)
    img = mkvol(work, 5, 'long5%s.img' % ('x' if ext else ''), '65536')
    tagx = ' [review 80 tree]' if ext else ''
    nent, nrec = (7, 5) if ext else (3, 2)
    rc, out0 = script(img, ['IMPORT/NEW_VERSION %s [000000]' % root0], work)
    # the T40 directory exists and is empty: its default version limit becomes 2, so a name made in it takes the limit 2 (CORPUS 77: a new name takes the directory's default)
    set_default_limit(img, '[%s.K]' % '.'.join(names), 'T' * 40, 2)
    if ext:
        set_default_limit(img, '[%s.K]' % '.'.join(names), 'T' * 36, 2)         # T36 ends with ;2 and ;3 too, so that PURGE with the cut spelling would NOT be stopped by the "same version number twice" safety
    root, _ = long_tree(work, 'a', ext)
    rc, out = script(img, ['IMPORT/NEW_VERSION %s [000000]' % root], work)
    ok = rc == 0 and '%ODS2-E' not in out and '%ODS2-E' not in out0
    root_b, _ = long_tree(work, 'b', ext)
    rc, out2 = script(img, ['IMPORT/NEW_VERSION %s [000000]' % root_b], work)
    check('setup%s: the long tree is on the volume: T35 holds F.TXT;1, T40 holds F.TXT;2 and ;3 (a default limit of 2 pruned ;1 when the second import made ;3)' % tagx, ok and rc == 0 and '%ODS2-E' not in out2, (out + out2)[-600:])
    before = sha(img)
    # where the files are, as the walk spells them
    rc, out = script(img, ['DIR [000000...]F.TXT;*'], work)
    nfiles = len(re.findall(r'(?mi)^F\.TXT\s*;\d+', out))
    check('setup%s: %d entries of F.TXT (T35 one, T40 two; with the review 80 tree also the master directory one, T35-A one, T36 two), found by DIR [000000...]' % (tagx, nent), nfiles == nent, out[-600:])
    # ---- A1: PURGE over the tree
    shutil.copyfile(img, img + '.a1')
    rc, out = script(img + '.a1', ['PURGE/LOG [000000...]F.TXT'], work)
    rc2, lst = script(img + '.a1', ['DIR [000000...]F.TXT;*'], work)
    ents = re.findall(r'(?mi)^F\.TXT\s*;(\d+)', lst)
    blocks = dir_blocks(lst)
    v35 = blocks.get('T' * 35, [])
    v40 = blocks.get('T' * 40, [])
    v36 = blocks.get('T' * 36, [])
    v35a = blocks.get('T' * 35 + '-A', [])
    vroot = blocks.get('000000', [])
    check('A1: PURGE [000000...]F.TXT: the only version of the T35 file is NOT deleted (the cut spelling named it)', v35 == ['1'], (blocks and {k[:6]: v for k, v in blocks.items()}, out[-700:]))
    check('A1: the highest version of the T40 file is still there (PURGE refused its spelling or purged it in its own directory, never another directory)', v40 == ['3', '2'], (v40, out[-500:]))
    if ext:
        refused = [ln for ln in out.split('\n') if 'PATHLEN' in ln]
        check('A1 (review 80 R3): PURGE says which directory it refused, once per name: 3 PATHLEN lines (T35-A, T36, T40), the whole spelling in the FILNOTPUR line before each',
              len(refused) == 3 and all(('K.' + 'T' * n) in out for n in (36, 40)) and sum(1 for ln in out.split('\n') if 'FILNOTPUR' in ln and ']F.TXT' in ln.upper()) == 3, (refused, out[-900:]))
        check('A1 (review 80 R1): both versions of the T36 file (the spelling is exactly 2,048 characters) are still there: ["3", "2"], and the T35 file too', v36 == ['3', '2'] and v35 == ['1'], (v36, out[-500:]))
        check('A1: the only versions of the T35-A file and of the master directory F.TXT are still there', v35a == ['1'] and vroot == ['1'], (v35a, vroot))
    # the exact oracle: the T35 file's content is still readable (the relative spelling fits: 2,047 characters) and the volume is consistent
    dflt = deep_default(names)
    tgt35 = '[.K.%s]F.TXT' % ('T' * 35)        # joined: 2009 + 1 + 2 + 35 characters: fits
    tgt40 = '[.K.%s]F.TXT' % ('T' * 40)        # joined: 2052 characters: does not fit
    tgt36 = '[.K.%s]F.TXT' % ('T' * 36)        # joined: exactly 2,048 characters: does not fit (the limit is 2,047)
    rc3, o3 = script(img + '.a1', ['SET DEFAULT %s' % dflt, 'TYPE %s' % tgt35], work)
    check('A1: the T35 file still reads "only-copy-in-T35" after PURGE', 'only-copy-in-T35' in o3, o3[-400:])
    # ---- A1 second form: SET FILE/VERSION_LIMIT does not skip the second directory (it kept the last directory's spelling cut: the T40 entries equalled the T35 ones)
    shutil.copyfile(img, img + '.a1b')
    rc, out = script(img + '.a1b', ['SET FILE/VERSION_LIMIT=3 [000000...]F.TXT'], work)
    if ext:
        check('A1 (review 80 R2): SET FILE/VERSION_LIMIT=3 [000000...]F.TXT changes the records of ALL five directories (master, T35-A, T35, T36, T40: T35-A sorts first and its cut spelling is the T35 one): 5 directory records changed to 3',
              '5 directory records changed to version limit 3' in out, out[-300:])
        check('A1 (review 80 R6): ... and says 5 names looked at (not 7: a directory whose spelling does not fit is counted per name, not per version)', '5 names looked at' in out, out[-300:])
    else:
        check('A1: SET FILE/VERSION_LIMIT=3 [000000...]F.TXT changes the record of the T35 directory AND the record of the T40 directory (the T40 name took the directory default 2): 2 directory records changed to 3',
              '2 directory records changed to version limit 3' in out, out[-300:])
    # ---- A2: a relative path under the long default directory
    host = os.path.join(work, 'new.txt')
    open(host, 'w').write('written by COPY\n')
    shutil.copyfile(img, img + '.a2')
    rc, out = script(img + '.a2', ['SET DEFAULT %s' % dflt, 'TYPE %s' % tgt35], work)
    check('A2: TYPE [.K.<35 T>]F.TXT under the long default (the joined path fits, 2,047 characters) still works', 'only-copy-in-T35' in out, out[-400:])
    rc, out = script(img + '.a2', ['SET DEFAULT %s' % dflt, 'TYPE %s' % tgt40], work)
    check('A2: TYPE [.K.<40 T>]F.TXT: refused (the joined path is 2,052 characters), nothing printed from the T35 file, exit 1', rc == 1 and 'only-copy-in-T35' not in out and 'PATHLEN' in out, (rc, out[-500:]))
    if ext:
        rc, out = script(img + '.a2', ['SET DEFAULT %s' % dflt, 'TYPE %s' % tgt36], work)
        check('A2 (review 80 R1): TYPE [.K.<36 T>]F.TXT: refused (the joined path is exactly 2,048 characters), nothing printed, exit 1', rc == 1 and 'T35' not in out and 'T36' not in out and 'master' not in out and 'PATHLEN' in out, (rc, out[-500:]))
    shutil.copyfile(img, img + '.a2d')
    rc, out = script(img + '.a2d', ['SET DEFAULT %s' % dflt, 'DELETE %s' % tgt40], work)
    rc2, lst = script(img + '.a2d', ['DIR [000000...]F.TXT;*'], work)
    check('A2: DELETE [.K.<40 T>]F.TXT: refused, no F.TXT of any directory deleted (still all the entries of F.TXT), exit 1', rc == 1 and len(re.findall(r'(?mi)^F\.TXT\s*;\d+', lst)) == nent and 'DELETED' not in out, (rc, out[-400:]))
    if ext:
        shutil.copyfile(img, img + '.a2e')
        rc, out = script(img + '.a2e', ['SET DEFAULT %s' % dflt, 'DELETE %s' % tgt36], work)
        rc2, lst = script(img + '.a2e', ['DIR [000000...]F.TXT;*'], work)
        check('A2 (review 80 R1, R5): DELETE [.K.<36 T>]F.TXT: refused, still seven entries (nothing deleted in T35 or in [000000]), exit 1', rc == 1 and len(re.findall(r'(?mi)^F\.TXT\s*;\d+', lst)) == nent and 'PATHLEN' in out, (rc, out[-400:]))
    shutil.copyfile(img, img + '.a2c')
    rc, out = script(img + '.a2c', ['SET DEFAULT %s' % dflt, 'COPY %s [.K.%s]NEW.TXT' % (host, 'T' * 40)], work)
    rc2, lst = script(img + '.a2c', ['DIR [000000...]NEW.TXT;*'], work)
    if ext:
        # review 80 R4: one refusal is one PATHLEN line, and no "error searching for" with an empty spec (the directory was refused, not searched)
        for what, cmd in (('TYPE with a wildcard', 'TYPE [.K.%s]*.TXT' % ('T' * 40)), ('PURGE', 'PURGE [.K.%s]F.TXT' % ('T' * 40)), ('SET FILE/PROTECTION', 'SET FILE/PROTECTION=(W:R) [.K.%s]F.TXT' % ('T' * 40)),
                          ('SET FILE/OWNER_UIC', 'SET FILE/OWNER_UIC=[1,4] [.K.%s]F.TXT' % ('T' * 40))):
            elems = 1
            rc, out = script(img + '.a2', ['SET DEFAULT %s' % dflt, cmd], work)
            check('A2 (review 80 R4): %s of a path that does not fit: %d PATHLEN line%s, no SEARCHFAIL, no "no files purged", exit 1' % (what, elems, '' if elems == 1 else 's'),
                  rc == 1 and out.count('PATHLEN') == elems and 'SEARCHFAIL' not in out and 'NOFILPURG' not in out, (rc, out[-500:]))
    if ext:
        # review 81 N1: every match of the wildcard is a directory that does not fit (T*36 and T*40): the refusals are the whole answer, no "file not found", no "no files purged"
        rc, out = script(img + '.a2', ['SET DEFAULT %s' % deep_default(names[:9]), 'PURGE [.J*.K.%s*]F.TXT' % ('T' * 36)], work)       # the typed spelling is short (wildcards); the directories it finds are not
        check('A2 (review 81 N1): PURGE of a wildcard whose every match is a refused directory: the FILNOTPUR/PATHLEN lines (two names), no SEARCHFAIL, no "no files purged", exit 1',
              rc == 1 and out.count('PATHLEN') == 2 and 'SEARCHFAIL' not in out and 'NOFILPURG' not in out, (rc, out[-700:]))
    check('A2: COPY into [.K.<40 T>]: refused, NEW.TXT is in no directory, exit 1', rc == 1 and 'NOFILES' in lst and 'PATHLEN' in out, (rc, out[-400:], lst[-200:]))
    check('A2: the refused commands changed nothing: the image is byte for byte the one before DELETE/COPY (TYPE never writes)', sha(img + '.a2d') == before and sha(img + '.a2c') == before)
    # an ordinary short relative path is not affected
    img2 = mkvol(work, 5, 'short5.img')
    rc, out = script(img2, ['CREATE/DIRECTORY [A]', 'CREATE/DIRECTORY [A.B]', 'COPY %s [A.B]X.TXT' % host, 'SET DEFAULT [A]', 'TYPE [.B]X.TXT'], work)
    check('A2: a short default and a short relative path work as before', rc == 0 and 'written by COPY' in out, out[-400:])


def a3(work):
    host1 = os.path.join(work, 'v1.txt')
    host2 = os.path.join(work, 'v2.txt')
    open(host1, 'w').write('v1\n')
    open(host2, 'w').write('v2\n')
    for level in (2, 5):
        tag = 'ODS-%d' % level
        img = mkvol(work, level, 'exp%d.img' % level, '8192')
        rc, out = script(img, ['CREATE/DIRECTORY [A]', 'COPY %s [A]F.TXT' % host1, 'COPY %s [A]F.TXT' % host2, 'COPY %s [A]G.TXT' % host1], work)
        assert rc == 0 and '%ODS2-E' not in out, out
        o1 = os.path.join(work, 'o1_%d' % level)
        o2 = os.path.join(work, 'o2_%d' % level)
        o3 = os.path.join(work, 'o3_%d' % level)
        for d in (o1, o2, o3):
            shutil.rmtree(d, ignore_errors=True)
            os.makedirs(d)
        rc, out = run([ODS2, img, 'EXPORT/OVERWRITE [A]*.* %s' % o1])
        got = open(os.path.join(o1, 'F.TXT')).read() if os.path.exists(os.path.join(o1, 'F.TXT')) else None
        check('A3 %s: EXPORT/OVERWRITE [A]*.* out: F.TXT holds the HIGHEST version (v2), exit 0' % tag, rc == 0 and got == 'v2\n', (rc, got, out[-300:]))
        rc, out = run([ODS2, img, 'EXPORT [A]*.* %s' % o2])
        got = open(os.path.join(o2, 'F.TXT')).read() if os.path.exists(os.path.join(o2, 'F.TXT')) else None
        check('A3 %s: EXPORT [A]*.* out (no /OVERWRITE): F.TXT is v2, no "File exists" error, exit 0' % tag, rc == 0 and got == 'v2\n' and 'OPENERR' not in out, (rc, got, out[-300:]))
        rc, out = run([ODS2, img, 'EXPORT [A]F.TXT %s' % os.path.join(work, 'one%d.txt' % level)])
        got = open(os.path.join(work, 'one%d.txt' % level)).read() if os.path.exists(os.path.join(work, 'one%d.txt' % level)) else None
        check('A3 %s: EXPORT [A]F.TXT one.txt: v2, exit 0, no TOOMANY' % tag, rc == 0 and got == 'v2\n' and 'TOOMANY' not in out, (rc, got, out[-300:]))
        rc, out = run([ODS2, img, 'EXPORT [A]F.TXT;1 %s' % os.path.join(work, 'oneb%d.txt' % level)])
        got = open(os.path.join(work, 'oneb%d.txt' % level)).read() if os.path.exists(os.path.join(work, 'oneb%d.txt' % level)) else None
        check('A3 %s: EXPORT [A]F.TXT;1 one.txt: a version typed is the version typed (v1)' % tag, rc == 0 and got == 'v1\n', (rc, got, out[-300:]))
        rc, out = run([ODS2, img, 'EXPORT/VERSIONS [A]*.* %s' % o3])
        bodies = sorted(open(os.path.join(dp, f)).read() for dp, dn, fn in os.walk(o3) for f in fn if f.upper().startswith('F.'))
        check('A3 %s: EXPORT/VERSIONS [A]*.* out: both versions of F.TXT are exported (v1 and v2), exit 0' % tag, rc == 0 and bodies == ['v1\n', 'v2\n'], (rc, bodies, out[-300:]))


if __name__ == '__main__':
    main()
