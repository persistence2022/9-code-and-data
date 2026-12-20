import argparse, hashlib, io, json, struct, time, urllib.request, zipfile, zlib
from pathlib import Path

SOURCES = {"steady": ("18723855","SteadyWindDir.zip",110107273259),
           "unsteady": ("18743431","UnsteadyWindDir.zip",73380709533)}

class Archive(io.RawIOBase):
    def __init__(self, name):
        rec, item, self.size = SOURCES[name]
        self.url = f"https://zenodo.org/api/records/{rec}/files/{item}/content"
        self.at = 0
        self.start = self.size - 256*1024
        self.tail = self.range(self.start, self.size)
    def range(self, a, b):
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={a}-{b-1}"})
        for retry in range(4):
            try:
                with urllib.request.urlopen(req,timeout=60) as res:
                    expected = f"bytes {a}-{b-1}/{self.size}"
                    if res.status != 206 or res.headers["Content-Range"] != expected:
                        raise ValueError(f"Expected {expected}, got {res.headers.get('Content-Range')}")
                    data = res.read(b-a)
                    if len(data) != b-a:
                        raise EOFError("Incomplete range")
                    return data
            except Exception:
                if retry==3: raise
                time.sleep(2**retry)
    def seekable(self): return True
    def tell(self): return self.at
    def seek(self, off, whence=0):
        self.at = [0,self.at,self.size][whence]+off
        return self.at
    def read(self, n=-1):
        a = self.at
        b = self.size if n<0 else min(self.size,a+n)
        self.at = b
        if b<=a: return b""
        if a>=self.start: return self.tail[a-self.start:b-self.start]
        return self.range(a,b)

def choose(z):
    items=[p for p in z.infolist() if p.filename.startswith("DATA_test_") and p.filename.endswith(".nc")]
    items.sort(key=lambda p:int(p.filename[10:-3]))
    return items

def extract(name,folder):
    reader = Archive(name)
    with zipfile.ZipFile(reader) as z:
        item = z.getinfo("DATA_test_1.nc")
        assert item.compress_type == zipfile.ZIP_DEFLATED
        target = folder / (name + "_1.nc")
        if target.exists():
            assert target.stat().st_size == item.file_size
            print("Already present", target)
            return
        start = item.header_offset
        block = reader.range(start, start+30)
        assert block[:4]==b'PK\x03\x04'
        start += 30 + sum(struct.unpack_from('<HH',block,26))
        end = start + item.compress_size
        sha = hashlib.sha256()
        crc = 0
        inflater = zlib.decompressobj(-15)
        tmp = folder / (name+"_1.partial")
        with tmp.open('wb') as handle:
            for pos in range(start,end,16*1024*1024):
                stop = min(pos+16*1024*1024,end)
                data = inflater.decompress(reader.range(pos,stop))
                handle.write(data)
                sha.update(data)
                crc = zlib.crc32(data,crc)
                print(name,stop-start,'of',item.compress_size,flush=True)
        assert inflater.eof and item.CRC==crc and tmp.stat().st_size==item.file_size
        tmp.rename(target)
        print(name,'member SHA-256',sha.hexdigest(),flush=True)

if __name__=="__main__":
    p = argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    p.add_argument("cache", type=Path)
    p.add_argument("series", nargs="*", default=list(SOURCES))
    args = p.parse_args()
    args.cache.mkdir(exist_ok=True, parents=True)
    for s in args.series: extract(s,args.cache)
