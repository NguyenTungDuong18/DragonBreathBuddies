"""Nén các chuỗi của một mesh do meshpack._pack trả về: base64(zstd(...)), uv đổi sang u16 (chia 32768). MeshLoader đọc khi thấy zip=true."""
import re, base64
import numpy as np
def squeeze(body):
    import zstandard
    def one(m):
        k, d = m.group(1), base64.b64decode(m.group(2))
        if k == 'uv': d = np.clip(np.round(np.frombuffer(d, '<f4') * 32768), 0, 65535).astype('<u2').tobytes()
        return f'{k}="{base64.b64encode(zstandard.ZstdCompressor(level=19).compress(d)).decode()}"'
    return re.sub(r'\b(pos|nrm|col|tri|uv|bi|bw)="([^"]*)"', one, body)[:-1] + ',zip=true}'
def read(block, key, dt):
    """đọc một chuỗi trong khối chữ {...}, nén hay không đều được"""
    d = base64.b64decode(re.search(r'\b' + key + '="([^"]*)"', block).group(1))
    if 'zip=true' in block:
        import zstandard; d = zstandard.ZstdDecompressor().decompress(d)
        if key == 'uv': return np.frombuffer(d, '<u2') / 32768
    return np.frombuffer(d, dt)
