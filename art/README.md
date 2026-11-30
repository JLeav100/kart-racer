# Leavitt Lanes art

- `catalog.json`: every visual the game needs (made from `tools/catalog.py`). `status`: `batch1` = 2D concept made, `later` = needs a design or approved art first, `code` = drawn by the game.
- `concepts/<category>/<id>.jpg`: 2D concept art from Meshy text-to-image (nano-banana, 3 credits each). Meshy task ids in `concepts/tasks.json`.
- `review/index.html`: the review page (published as a claude.ai artifact; approvals are saved there).
- `tools/generate_concepts.py`: makes missing concepts, or `python3 art/tools/generate_concepts.py <id>` to redo one.

Next step after approval: Meshy image-to-3D from each approved concept, saved as `.glb` files under `art/models/`.

## 3D models
- `models/<category>/<id>.glb`: Meshy image-to-3D (30 credits each, textured, ~15k triangles), textures shrunk to 1024 px with `tools/shrink_glb.py` (~1 MB each). `.png` next to each is Meshy's preview.
- `review/models.html`: the 3D review page (published artifact). Artifacts can't serve .glb, so the page loads a `.mesh.json` + `.tex.jpg` split of each model, made from the .glb at publish time.
- Racers are standing poses. In the game they ride with their legs trimmed off below the seat (hidden inside the vehicle), so no posing was needed.

## In the game
- `tools/make_game_models.py` turns `models/*/*.glb` into lighter game copies in `/assets/models/<id>.glb` (fewer triangles, 256 to 1024 px textures; racers' legs trimmed; the saucer's own dome removed so the game can add a glass one). Re-run it after changing a model: `python3 art/tools/make_game_models.py [id ...]`.
- `src/models.js` loads them at startup. Everything that uses a model falls back to the old simple shapes if that model fails to load.
