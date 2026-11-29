# Leavitt Lanes art

- `catalog.json`: every visual the game needs (made from `tools/catalog.py`). `status`: `batch1` = 2D concept made, `later` = needs a design or approved art first, `code` = drawn by the game.
- `concepts/<category>/<id>.jpg`: 2D concept art from Meshy text-to-image (nano-banana, 3 credits each). Meshy task ids in `concepts/tasks.json`.
- `review/index.html`: the review page (published as a claude.ai artifact; approvals are saved there).
- `tools/generate_concepts.py`: makes missing concepts, or `python3 art/tools/generate_concepts.py <id>` to redo one.

Next step after approval: Meshy image-to-3D from each approved concept, saved as `.glb` files under `art/models/`.

## 3D models
- `models/<category>/<id>.glb`: Meshy image-to-3D (30 credits each, textured, ~15k triangles), textures shrunk to 1024 px with `tools/shrink_glb.py` (~1 MB each). `.png` next to each is Meshy's preview.
- `review/models.html`: the 3D review page (published artifact). Artifacts can't serve .glb, so the page loads a `.mesh.json` + `.tex.jpg` split of each model, made from the .glb at publish time.
- Racers are standing T-ish poses; to sit them in a kart they still need posing (Meshy rigging, or a seated re-generation).
