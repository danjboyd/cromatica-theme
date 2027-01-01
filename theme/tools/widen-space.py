#!/usr/bin/env python3
"""widen-space.py UNITS FONT.ttf...: set the advance width of the space
(U+0020) and no-break space (U+00A0) to UNITS font units in each TrueType
file, in place, and fix the hmtx and whole-file checksums. Nothing else
in the file changes. Cromatica Sans uses 200 (1000 units per em): the
space then renders 3 px from 13 pt at 100%, where Alegreya Sans's own
(133-165) rounds to 2 px and words run together (FONTLOG, 2027-01-01)."""
import struct
import sys

def tables(d):
    n=struct.unpack('>H',d[4:6])[0]; t={}
    for i in range(n):
        tag,cs,off,ln=struct.unpack('>4sIII',d[12+16*i:28+16*i]); t[tag.decode()]=(off,ln,12+16*i)
    return t
def gid(d,t,cp):
    off=t['cmap'][0]; n=struct.unpack('>H',d[off+2:off+4])[0]
    for i in range(n):
        pid,eid,so=struct.unpack('>HHI',d[off+4+8*i:off+12+8*i])
        s=off+so; fmt=struct.unpack('>H',d[s:s+2])[0]
        if fmt==4:
            segx2=struct.unpack('>H',d[s+6:s+8])[0]; seg=segx2//2
            ends=struct.unpack('>%dH'%seg,d[s+14:s+14+segx2]); starts=struct.unpack('>%dH'%seg,d[s+16+segx2:s+16+2*segx2])
            deltas=struct.unpack('>%dh'%seg,d[s+16+2*segx2:s+16+3*segx2]); ro=s+16+3*segx2
            ranges=struct.unpack('>%dH'%seg,d[ro:ro+segx2])
            for k in range(seg):
                if starts[k]<=cp<=ends[k]:
                    if ranges[k]==0: return (cp+deltas[k])&0xFFFF
                    a=ro+2*k+ranges[k]+2*(cp-starts[k]); g=struct.unpack('>H',d[a:a+2])[0]
                    return (g+deltas[k])&0xFFFF if g else 0
def nhm(d,t): return struct.unpack('>H',d[t['hhea'][0]+34:t['hhea'][0]+36])[0]
def adv(d,t,g):
    o=t['hmtx'][0]; i=min(g,nhm(d,t)-1); return struct.unpack('>H',d[o+4*i:o+4*i+2])[0]
def upm(d,t): return struct.unpack('>H',d[t['head'][0]+18:t['head'][0]+20])[0]

def csum(b):
    b = b + b'\0' * (-len(b) % 4)
    return sum(struct.unpack('>%dI' % (len(b) // 4), b)) & 0xFFFFFFFF

def widen(path, units):
    d = bytearray(open(path, 'rb').read())
    t = tables(d)
    hoff, hlen, hrec = t['hmtx']
    for cp in (0x20, 0xA0):
        g = gid(d, t, cp)
        if g is None or g >= nhm(d, t):
            sys.exit('%s: U+%04X has no long metric to change' % (path, cp))
        struct.pack_into('>H', d, hoff + 4 * g, units)
    struct.pack_into('>I', d, hrec + 4, csum(bytes(d[hoff:hoff + hlen])))
    head = t['head'][0]
    struct.pack_into('>I', d, head + 8, 0)
    struct.pack_into('>I', d, t['head'][2] + 4, csum(bytes(d[head:head + t['head'][1]])))
    struct.pack_into('>I', d, head + 8, (0xB1B0AFBA - csum(bytes(d))) & 0xFFFFFFFF)
    open(path, 'wb').write(bytes(d))

if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    for f in sys.argv[2:]:
        widen(f, int(sys.argv[1]))
