#!/usr/bin/env python3
"""font-version.py OLD NEW FONT.ttf...: raise a Cromatica Sans file's own
version from OLD to NEW (e.g. 1.0 2.1), in place: head.fontRevision
becomes NEW, and in the name table the unique ID (3, "OLD;CROMATICA;...")
and the version string (5, "Version OLD; derived from ...") say NEW.
OLD and NEW must have the same length, so no record moves. Fixes the
name and head table checksums and checkSumAdjustment; nothing else
changes. Apps bringing their own copies can then tell which files they
carry (aimanager-hub-2, 2027-01-01). Keep NEW above the last
head.fontRevision (Alegreya Sans shipped 2.004): fontconfig prefers the
higher version among copies of one face."""
import struct
import sys


def tables(d):
    n = struct.unpack('>H', d[4:6])[0]
    t = {}
    for i in range(n):
        tag, cs, off, ln = struct.unpack('>4sIII', d[12 + 16 * i:28 + 16 * i])
        t[tag.decode()] = (off, ln, 12 + 16 * i)
    return t


def csum(b):
    b = b + b'\0' * (-len(b) % 4)
    return sum(struct.unpack('>%dI' % (len(b) // 4), b)) & 0xFFFFFFFF


def restamp(path, old, new):
    if len(old) != len(new):
        sys.exit('OLD and NEW must have the same length')
    d = bytearray(open(path, 'rb').read())
    t = tables(d)
    no, nl, nrec = t['name']
    fmt, count, so = struct.unpack('>HHH', d[no:no + 6])
    changed = set()
    for i in range(count):
        pid, eid, lid, nid, ln, off = struct.unpack('>6H', d[no + 6 + 12 * i:no + 18 + 12 * i])
        if nid not in (3, 5):
            continue
        wide = pid in (0, 3)
        enc = 'utf-16-be' if wide else 'latin-1'
        a = no + so + off
        s = bytes(d[a:a + ln]).decode(enc)
        prefix = {3: old + ';', 5: 'Version ' + old + ';'}[nid]
        if not s.startswith(prefix):
            sys.exit('%s: name %d (platform %d) is %r, not %r...' % (path, nid, pid, s, prefix))
        s = prefix.replace(old, new) + s[len(prefix):]
        d[a:a + ln] = s.encode(enc)
        changed.add(nid)
    if changed != {3, 5}:
        sys.exit('%s: no name record %s' % (path, sorted({3, 5} - changed)))
    struct.pack_into('>I', d, nrec + 4, csum(bytes(d[no:no + nl])))
    ho, hl, hrec = t['head']
    struct.pack_into('>i', d, ho + 4, round(float(new) * 65536))
    struct.pack_into('>I', d, ho + 8, 0)
    struct.pack_into('>I', d, hrec + 4, csum(bytes(d[ho:ho + hl])))
    struct.pack_into('>I', d, ho + 8, (0xB1B0AFBA - csum(bytes(d))) & 0xFFFFFFFF)
    open(path, 'wb').write(bytes(d))


if __name__ == '__main__':
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    for f in sys.argv[3:]:
        restamp(f, sys.argv[1], sys.argv[2])
