#!/usr/bin/env python3
"""Read-only MMIO dump. Usage: regread.py NAME:BASE:LEN [...]  (hex BASE/LEN)
Maps /dev/mem read-only (O_RDONLY, PROT_READ) and does aligned 32-bit reads.
Prints only non-zero words."""
import mmap, os, sys

fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
for spec in sys.argv[1:]:
    name, base, length = spec.split(':')
    base, length = int(base, 16), int(length, 16)
    page = base & ~0xfff
    off0 = base - page
    size = (off0 + length + 0xfff) & ~0xfff
    mm = mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ, offset=page)
    words = memoryview(mm).cast('I')
    out = []
    for off in range(0, length, 4):
        v = words[(off0 + off) // 4]
        if v:
            out.append(f'{off:03x}={v:08x}')
    print(f'{name} {base:#x}: ' + ' '.join(out))
    del words
    mm.close()
os.close(fd)
