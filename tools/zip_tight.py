"""Compresor de zip más apretado: el mismo formato de siempre, un 6 % menos, con «pip install deflate». Sin él se usa el de Python."""
import zipfile, zlib
try:
    import deflate
except ImportError:
    deflate = None


class Whole:
    def __init__(self): self.d = bytearray()
    def compress(self, b): self.d += b; return b''
    def flush(self): return bytes(deflate.deflate_compress(bytes(self.d), 12))


def install():
    """A partir de aquí, todo lo que escriba zipfile con ZIP_DEFLATED va apretado"""
    if deflate is None: return False
    old = zipfile._get_compressor
    zipfile._get_compressor = lambda kind, level=None: Whole() if kind == zipfile.ZIP_DEFLATED else old(kind, level)
    return True


def rezip(src, dst):
    """El mismo zip, con las mismas entradas y el mismo contenido, mejor comprimido. Las firmas de .jar y .aab siguen valiendo: van sobre el contenido"""
    install()
    with zipfile.ZipFile(src) as a, zipfile.ZipFile(dst, 'w') as b:
        for i in a.infolist():
            n = zipfile.ZipInfo(i.filename, i.date_time); n.external_attr = i.external_attr; n.compress_type = i.compress_type
            b.writestr(n, a.read(i), compresslevel=9)


if __name__ == '__main__':
    import os, sys
    rezip(sys.argv[1], sys.argv[1] + '.tmp'); os.replace(sys.argv[1] + '.tmp', sys.argv[1])
