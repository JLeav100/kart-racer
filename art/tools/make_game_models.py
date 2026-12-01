"""Make light game versions of the Meshy models: fewer triangles, smaller textures.
Reads art/models/<category>/<id>.glb, writes assets/models/<id>.glb.
Usage: python3 art/tools/make_game_models.py           (all, using TARGETS below)
Simplifies by vertex clustering (keeps texture seams apart by also clustering on UV).
Optional per-model 'cut': drop triangles whose vertices are all below this height
fraction (0 = feet, 1 = top), for racers sitting inside a vehicle.
"""
import json, struct, io, os, glob
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
# id: (target triangles, texture px, cut fraction)
DEFAULT = (3000, 512, 0)
TARGETS = {
  'kart': (6000, 1024, 0), 'bike': (6000, 1024, 0), 'saucer': (6000, 1024, 0),
  'spooky-tree': (2200, 512, 0), 'gravestones': (2000, 512, 0), 'pumpkin-patch': (2000, 512, 0),
  'lantern-post': (1500, 256, 0), 'ghost-crowd': (3000, 512, 0),
  'manor': (8000, 1024, 0), 'start-arch': (4000, 1024, 0), 'mausoleum': (4000, 1024, 0),
}
RACERS = ['robot', 'alien', 'ghost', 'cowboy', 'cowgirl', 'frankie', 'bride', 'angel-girl', 'angel-boy', 'chicken', 'banana']
# racers sit in their vehicle, so their legs (below this height fraction) are dropped
SEATED = {'robot': .3, 'alien': .3, 'ghost': 0, 'cowboy': .42, 'cowgirl': .42, 'frankie': .38, 'bride': .42,
          'angel-girl': .42, 'angel-boy': .42, 'chicken': .28, 'banana': .35}
for r in RACERS:
    TARGETS[r] = (5000, 512, SEATED[r])

def drop_dome(P, I):
    # the saucer's own dome is opaque; the game puts a lid and a see-through glass dome there instead
    y = P[I][:, :, 1].mean(1)
    h0, h1 = P[:, 1].min(), P[:, 1].max()
    return I[y < h0 + 0.58 * (h1 - h0)]

def read(path):
    d = open(path, 'rb').read()
    L = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + L]); binc = d[28 + L:]
    def acc(i, dt, n):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        return np.frombuffer(binc[o:o + a['count'] * n * 4], dtype=dt).reshape(-1, n).copy()
    pr = j['meshes'][0]['primitives'][0]; at = pr['attributes']
    P = acc(at['POSITION'], '<f4', 3); N = acc(at['NORMAL'], '<f4', 3); UV = acc(at['TEXCOORD_0'], '<f4', 2)
    I = acc(pr['indices'], '<u4', 1).reshape(-1, 3)
    bv = j['bufferViews'][j['images'][0]['bufferView']]
    img = Image.open(io.BytesIO(binc[bv['byteOffset']:bv['byteOffset'] + bv['byteLength']])).convert('RGB')
    return P, N, UV, I, img

def cluster(P, N, UV, I, res):
    lo, hi = P.min(0), P.max(0); size = (hi - lo).max() / res
    cell = np.floor((P - lo) / size).astype(np.int64)
    # vertices only merge when they are close in space AND on the same part of the texture,
    # so texture seams stay sharp
    uvc = np.floor(np.mod(UV, 1.0) * min(1023, max(16, res))).astype(np.int64)
    key = (((cell[:, 0] * 2048 + cell[:, 1]) * 2048 + cell[:, 2]) * 1048576 + uvc[:, 0] * 1024 + np.minimum(uvc[:, 1], 1023))
    uniq, inv = np.unique(key, return_inverse=True)
    k = len(uniq)
    cnt = np.bincount(inv, minlength=k).astype(np.float32)[:, None]
    mean = np.zeros((k, 3), np.float32); np.add.at(mean, inv, P); mean /= cnt
    # position comes from the spatial cell alone, so both sides of a texture seam
    # move to the same spot and no cracks open up
    skey = (cell[:, 0] * 2048 + cell[:, 1]) * 2048 + cell[:, 2]
    su, sinv = np.unique(skey, return_inverse=True)
    smean = np.zeros((len(su), 3), np.float32); np.add.at(smean, sinv, P)
    smean /= np.bincount(sinv).astype(np.float32)[:, None]
    # keep a real vertex (closest to the cluster's middle) so its UV is valid
    d = np.linalg.norm(P - mean[inv], axis=1)
    order = np.lexsort((d, inv))
    first = order[np.r_[True, inv[order][1:] != inv[order][:-1]]]
    rep = np.empty(k, np.int64); rep[inv[first]] = first
    P2, UV2 = smean[sinv[rep]], UV[rep]
    N2 = np.zeros((k, 3), np.float32); np.add.at(N2, inv, N)
    N2 /= np.maximum(np.linalg.norm(N2, axis=1, keepdims=True), 1e-6)
    T = inv[I]
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])
    T = T[ok]
    _, keep = np.unique(np.sort(T, axis=1), axis=0, return_index=True)
    return P2, N2, UV2, T[np.sort(keep)]

def simplify(P, N, UV, I, target):
    if len(I) <= target: return P, N, UV, I
    lo_r, hi_r = 8, 1500
    best = None
    for _ in range(14):
        r = (lo_r + hi_r) / 2
        out = cluster(P, N, UV, I, r)
        if len(out[3]) > target: hi_r = r
        else: lo_r = r; best = out
    return best or cluster(P, N, UV, I, lo_r)

def write(path, P, N, UV, I, img):
    # drop unused vertices
    used = np.unique(I); remap = -np.ones(len(P), np.int64); remap[used] = np.arange(len(used))
    P, N, UV, I = P[used], N[used], UV[used], remap[I]
    buf = io.BytesIO(); img.save(buf, 'JPEG', quality=85); jpg = buf.getvalue()
    parts = [I.astype('<u4').tobytes(), P.astype('<f4').tobytes(), N.astype('<f4').tobytes(), UV.astype('<f4').tobytes(), jpg]
    views, binc = [], b''
    for i, pbytes in enumerate(parts):
        binc += b'\0' * ((4 - len(binc) % 4) % 4)
        v = {'buffer': 0, 'byteOffset': len(binc), 'byteLength': len(pbytes)}
        if i == 0: v['target'] = 34963
        elif i < 4: v['target'] = 34962
        views.append(v); binc += pbytes
    binc += b'\0' * ((4 - len(binc) % 4) % 4)
    j = {'asset': {'version': '2.0', 'generator': 'leavitt-lanes make_game_models'},
         'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0}],
         'meshes': [{'primitives': [{'attributes': {'POSITION': 1, 'NORMAL': 2, 'TEXCOORD_0': 3}, 'indices': 0, 'material': 0}]}],
         'materials': [{'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0, 'roughnessFactor': 0.8}}],
         'textures': [{'source': 0, 'sampler': 0}], 'samplers': [{'magFilter': 9729, 'minFilter': 9987}],
         'images': [{'bufferView': 4, 'mimeType': 'image/jpeg'}],
         'accessors': [
            {'bufferView': 0, 'componentType': 5125, 'count': int(I.size), 'type': 'SCALAR'},
            {'bufferView': 1, 'componentType': 5126, 'count': len(P), 'type': 'VEC3', 'min': P.min(0).tolist(), 'max': P.max(0).tolist()},
            {'bufferView': 2, 'componentType': 5126, 'count': len(P), 'type': 'VEC3'},
            {'bufferView': 3, 'componentType': 5126, 'count': len(P), 'type': 'VEC2'}],
         'bufferViews': views, 'buffers': [{'byteLength': len(binc)}]}
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * ((4 - len(js) % 4) % 4)
    out = struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(binc)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(binc), b'BIN\0') + binc
    open(path, 'wb').write(out)

if __name__ == '__main__':
    import sys
    os.makedirs(os.path.join(ROOT, 'assets', 'models'), exist_ok=True)
    only = set(sys.argv[1:])
    for src in sorted(glob.glob(os.path.join(ROOT, 'art', 'models', '*', '*.glb'))):
        id = os.path.basename(src)[:-4]
        if only and id not in only: continue
        tri, px, cut = TARGETS.get(id, DEFAULT)
        P, N, UV, I, img = read(src)
        if cut:
            y0 = P[:, 1].min() + cut * (P[:, 1].max() - P[:, 1].min())
            I = I[(P[I][:, :, 1] > y0).any(axis=1)]
        if id == 'saucer': I = drop_dome(P, I)
        P, N, UV, I = simplify(P, N, UV, I, tri)
        img.thumbnail((px, px), Image.LANCZOS)
        dst = os.path.join(ROOT, 'assets', 'models', id + '.glb')
        write(dst, P, N, UV, I, img)
        print(f'{id:16s} {len(I):6d} tris  {os.path.getsize(dst)//1024:5d} KB')
