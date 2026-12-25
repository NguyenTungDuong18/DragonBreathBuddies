"""Nén các chuỗi của một mesh do meshpack._pack trả về: base64(zstd(...)), uv đổi sang u16 (chia 32768). MeshLoader đọc khi thấy zip=true."""
import re, base64
import numpy as np
def _lib():
    """máy không có gói zstandard thì mượn libzstd.dll của Git for Windows"""
    import ctypes; z = ctypes.CDLL('C:/Program Files/Git/mingw64/bin/libzstd.dll'); S = ctypes.c_size_t
    z.ZSTD_compressBound.restype = z.ZSTD_compress.restype = z.ZSTD_decompress.restype = S; z.ZSTD_getFrameContentSize.restype = ctypes.c_ulonglong
    z.ZSTD_compressBound.argtypes = [S]; z.ZSTD_compress.argtypes = [ctypes.c_char_p, S, ctypes.c_char_p, S, ctypes.c_int]; z.ZSTD_decompress.argtypes = [ctypes.c_char_p, S, ctypes.c_char_p, S]; z.ZSTD_getFrameContentSize.argtypes = [ctypes.c_char_p, S]; return ctypes, z
def pack(d):
    try: import zstandard; return zstandard.ZstdCompressor(level=19).compress(d)
    except ImportError: c, z = _lib(); n = z.ZSTD_compressBound(len(d)); b = c.create_string_buffer(n); k = z.ZSTD_compress(b, n, d, len(d), 19); return b.raw[:k]
def unpack(d):
    try: import zstandard; return zstandard.ZstdDecompressor().decompress(d)
    except ImportError: c, z = _lib(); n = z.ZSTD_getFrameContentSize(d, len(d)); b = c.create_string_buffer(n); z.ZSTD_decompress(b, n, d, len(d)); return b.raw
def squeeze(body):
    def one(m):
        k, d = m.group(1), base64.b64decode(m.group(2))
        if k == 'uv': d = np.clip(np.round(np.frombuffer(d, '<f4') * 32768), 0, 65535).astype('<u2').tobytes()
        return f'{k}="{base64.b64encode(pack(d)).decode()}"'
    return re.sub(r'\b(pos|nrm|col|tri|uv|bi|bw)="([^"]*)"', one, body)[:-1] + ',zip=true}'
def read(block, key, dt):
    """đọc một chuỗi trong khối chữ {...}, nén hay không đều được"""
    d = base64.b64decode(re.search(r'\b' + key + '="([^"]*)"', block).group(1))
    if 'zip=true' in block:
        d = unpack(d)
        if key == 'uv': return np.frombuffer(d, '<u2') / 32768
    return np.frombuffer(d, dt)
