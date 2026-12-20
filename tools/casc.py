import glob
import os
import struct
import zlib


def read_build_config(wow_dir):
    data_dir = os.path.join(wow_dir, "Data")
    lines = open(os.path.join(wow_dir, ".build.info"), encoding="utf8").read().splitlines()
    header = [h.split("!")[0] for h in lines[0].split("|")]
    for line in lines[1:]:
        row = dict(zip(header, line.split("|")))
        if row.get("Active") == "1":
            key = row["Build Key"]
            break
    else:
        raise RuntimeError("no active build in .build.info")
    cfg = {}
    for line in open(os.path.join(data_dir, "config", key[:2], key[2:4], key), encoding="utf8"):
        if " = " in line:
            k, v = line.strip().split(" = ", 1)
            cfg[k] = v.split()
    return data_dir, cfg["root"][0], cfg["encoding"][1]


def load_indices(data_dir):
    latest = {}
    for path in glob.glob(os.path.join(data_dir, "data", "*.idx")):
        name = os.path.basename(path)
        bucket, version = int(name[:2], 16), int(name[2:10], 16)
        if bucket not in latest or version > latest[bucket][0]:
            latest[bucket] = (version, path)
    index = {}
    for _, path in latest.values():
        d = open(path, "rb").read()
        size = struct.unpack_from("<I", d, 32)[0]
        for o in range(40, 40 + size, 18):
            packed = int.from_bytes(d[o + 9:o + 14], "big")
            index.setdefault(d[o:o + 9], (packed >> 30, packed & 0x3FFFFFFF, struct.unpack_from("<I", d, o + 14)[0]))
    return index


def decode_blte(d):
    if d[:4] != b"BLTE":
        raise ValueError("not BLTE")
    header_size = struct.unpack_from(">I", d, 4)[0]
    if header_size == 0:
        chunks, pos = [len(d) - 8], 8
    else:
        count = int.from_bytes(d[9:12], "big")
        chunks, pos = [struct.unpack_from(">I", d, 12 + i * 24)[0] for i in range(count)], header_size
    out = bytearray()
    for size in chunks:
        block = d[pos:pos + size]
        pos += size
        mode = block[:1]
        if mode == b"N":
            out += block[1:]
        elif mode == b"Z":
            out += zlib.decompress(block[1:])
        else:
            raise ValueError("unsupported BLTE mode %r" % mode)
    return bytes(out)


def parse_encoding(d):
    page_size = struct.unpack_from(">H", d, 5)[0] * 1024
    page_count = struct.unpack_from(">I", d, 9)[0]
    espec_size = struct.unpack_from(">I", d, 18)[0]
    start = 22 + espec_size + page_count * 32
    table = {}
    for p in range(page_count):
        page = d[start + p * page_size:start + (p + 1) * page_size]
        o = 0
        while o + 22 <= len(page) and page[o]:
            table[page[o + 6:o + 22]] = page[o + 22:o + 38]
            o += 22 + 16 * page[o]
    return table


def parse_root(d):
    header_size, version = struct.unpack_from("<II", d, 4)
    if header_size > 1000:
        header_size, version = 12, 1
    pos, files = header_size, {}
    while pos < len(d):
        if version >= 2:
            n, locale, f1, f2 = struct.unpack_from("<IIII", d, pos)
            flags = f1 | f2 | (d[pos + 16] << 17)
            pos += 17
        else:
            n, flags, locale = struct.unpack_from("<III", d, pos)
            pos += 12
        deltas = struct.unpack_from("<%di" % n, d, pos)
        pos += 4 * n
        ckeys = [d[pos + i * 16:pos + i * 16 + 16] for i in range(n)]
        pos += 16 * n
        if not flags & 0x10000000:
            pos += 8 * n
        fid = -1
        for delta, ckey in zip(deltas, ckeys):
            fid += delta + 1
            files.setdefault(fid, []).append((locale, ckey))
    return files


class Casc:
    def __init__(self, wow_dir):
        self.data_dir, root_ckey, encoding_ekey = read_build_config(wow_dir)
        self.index = load_indices(self.data_dir)
        self.handles = {}
        self.encoding = parse_encoding(self.read_ekey(bytes.fromhex(encoding_ekey)))
        self.root = parse_root(self.read_ckey(bytes.fromhex(root_ckey)))

    def read_ekey(self, ekey):
        archive, offset, size = self.index[ekey[:9]]
        if archive not in self.handles:
            self.handles[archive] = open(os.path.join(self.data_dir, "data", "data.%03d" % archive), "rb")
        f = self.handles[archive]
        f.seek(offset + 30)
        return decode_blte(f.read(size - 30))

    def read_ckey(self, ckey):
        return self.read_ekey(self.encoding[ckey])

    def exists(self, fid):
        return any(ckey in self.encoding for _, ckey in self.root.get(fid, ()))

    def read(self, fid, locale=0x4000):
        entries = sorted(self.root[fid], key=lambda e: not e[0] & locale)
        for _, ckey in entries:
            ekey = self.encoding.get(ckey)
            if ekey and ekey[:9] in self.index:
                return self.read_ekey(ekey)
        raise KeyError(fid)
