"""Make Meshy .glb files light enough for a 4-player web game: shrink textures to 1024 px JPEG.
Usage: python3 art/tools/shrink_glb.py file.glb [...]   (rewrites in place; skips files already small)
"""
import json, struct, sys, io
from PIL import Image

def pad(b, c=b'\0'):
    return b + c * ((4 - len(b) % 4) % 4)

def shrink(path, size=1024):
    data = open(path, 'rb').read()
    jl = struct.unpack('<I', data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    bin_start = 20 + jl + 8
    binc = data[bin_start:bin_start + struct.unpack('<I', data[20 + jl:24 + jl])[0]]
    img_views = {im['bufferView']: i for i, im in enumerate(j.get('images', []))}
    out = b''
    changed = False
    for vi, bv in enumerate(j['bufferViews']):
        chunk = binc[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
        if vi in img_views:
            im = Image.open(io.BytesIO(chunk))
            if max(im.size) > size:
                im = im.convert('RGB') if im.mode not in ('RGBA', 'LA') else im
                im.thumbnail((size, size), Image.LANCZOS)
                buf = io.BytesIO()
                if im.mode == 'RGBA':
                    im.save(buf, 'PNG', optimize=True); mime = 'image/png'
                else:
                    im.save(buf, 'JPEG', quality=85); mime = 'image/jpeg'
                chunk = buf.getvalue(); j['images'][img_views[vi]]['mimeType'] = mime
                changed = True
        out = pad(out)
        bv['byteOffset'] = len(out); bv['byteLength'] = len(chunk)
        out += chunk
    if not changed:
        return False
    out = pad(out)
    j['buffers'][0]['byteLength'] = len(out)
    js = pad(json.dumps(j, separators=(',', ':')).encode(), b' ')
    glb = struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(js) + 8 + len(out))
    glb += struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(out), b'BIN\0') + out
    open(path, 'wb').write(glb)
    return True

if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p, 'shrunk' if shrink(p) else 'already small')
