"""Full-detail Godot versions of the Meshy models.
Reads art/models/<category>/<id>.glb, writes godot/models/<id>.glb.
Keeps every triangle and the full texture. Only two changes, the same as the web game's light copies:
  - racers lose their legs (they sit inside a vehicle)
  - the saucer loses its own closed dome (the game adds a see-through glass dome)
Usage: python3 godot/tools/make_godot_models.py [id ...]
"""
import os, sys, glob
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
sys.path.insert(0, os.path.join(ROOT, 'art', 'tools'))
import make_game_models as mg  # noqa: E402

OUT = os.path.join(ROOT, 'godot', 'models')

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    for src in sorted(glob.glob(os.path.join(ROOT, 'art', 'models', '*', '*.glb'))):
        id = os.path.basename(src)[:-4]
        if only and id not in only:
            continue
        P, N, UV, I, img = mg.read(src)
        cut = mg.SEATED.get(id, 0)
        if cut:
            y0 = P[:, 1].min() + cut * (P[:, 1].max() - P[:, 1].min())
            I = I[(P[I][:, :, 1] > y0).any(axis=1)]
        if id == 'saucer':
            I = mg.drop_dome(P, I)
        dst = os.path.join(OUT, id + '.glb')
        mg.write(dst, P, N, UV, I, img)
        print(f'{id:16s} {len(I):6d} tris  {os.path.getsize(dst) // 1024:5d} KB')
