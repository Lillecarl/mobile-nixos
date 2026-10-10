#!/usr/bin/env python3
"""Convert a raw ext4 image to Android sparse format for fastboot.

Why: fastboot (host) fails reading raw images >= ~2 GiB
(`Failed reading from userdata`). A sparse file takes the streaming
"sparse" send path instead, which works at any size.

Granularity is one 4 KiB block with runs merged, so interspersed zeros
(ext4 bitmaps, padding) still collapse. Two passes over the input, no
large temp files.

Usage: raw2sparse.py <input.raw.img> <output.sparse.img>
"""
import os
import struct
import sys

BLK = 4096
SLAB = 256 * 1024 * 1024  # read in 256 MiB slabs, classify per block
RAW, DONTCARE = 0xCAC1, 0xCAC3
ZERO_BLK = b"\0" * BLK


def scan(src: str, total: int):
    """Yield (is_zero_run, nblks) merged runs."""
    with open(src, "rb") as f:
        remaining = total
        cur_zero = None
        cur_n = 0
        while remaining > 0:
            data = f.read(min(SLAB, remaining))
            remaining -= len(data)
            mv = memoryview(data)
            for off in range(0, len(data), BLK):
                is_zero = mv[off:off + BLK] == ZERO_BLK
                if cur_zero is None:
                    cur_zero, cur_n = is_zero, 1
                elif is_zero == cur_zero:
                    cur_n += 1
                else:
                    yield cur_zero, cur_n
                    cur_zero, cur_n = is_zero, 1
        if cur_zero is not None:
            yield cur_zero, cur_n


def main(src: str, dst: str) -> None:
    total = os.path.getsize(src)
    assert total % BLK == 0, total
    nblks = total // BLK
    runs = list(scan(src, total))
    with open(src, "rb") as f, open(dst, "wb") as out:
        out.write(struct.pack("<IHHHHIIII", 0xED26FF3A, 1, 0, 28, 12,
                              BLK, nblks, len(runs), 0))
        for is_zero, n in runs:
            if is_zero:
                out.write(struct.pack("<HHII", DONTCARE, 0, n, 12))
                f.seek(n * BLK, os.SEEK_CUR)
            else:
                out.write(struct.pack("<HHII", RAW, 0, n, 12 + n * BLK))
                remaining = n * BLK
                while remaining > 0:
                    data = f.read(min(SLAB, remaining))
                    out.write(data)
                    remaining -= len(data)
    print(f"runs: {len(runs)} sparse bytes: {os.path.getsize(dst)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
