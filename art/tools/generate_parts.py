#!/usr/bin/env python3
"""Meshy image-to-3D for the ride builder's engines and wheels, from the approved concept images.
Run: python3 -I art/tools/generate_parts.py [id ...]  -> art/models/parts/<id>.glb (30 credits each)."""
import base64, json, sys, time, urllib.request, pathlib
from concurrent.futures import ThreadPoolExecutor
SRC = pathlib.Path("/mnt/project-files/ride-parts-concepts")
OUT = pathlib.Path(__file__).resolve().parents[1] / "models" / "parts"
API = "https://api.meshy.ai/openapi/v1/image-to-3d"
IDS = ["engine-putt", "engine-rocket", "engine-zippy", "engine-drift", "wheels-monster", "wheels-slick", "wheels-bouncy"]
def call(url, body=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer x", "Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=120).read())
def make(pid):
    img = "data:image/png;base64," + base64.b64encode((SRC / f"{pid}.png").read_bytes()).decode()
    tid = call(API, {"image_url": img, "ai_model": "latest", "should_texture": True, "enable_pbr": False,
                     "should_remesh": True, "target_polycount": 8000, "topology": "triangle"})["result"]
    while True:
        time.sleep(15)
        t = call(f"{API}/{tid}")
        if t["status"] in ("SUCCEEDED", "FAILED", "CANCELED"): break
    if t["status"] != "SUCCEEDED": print(pid, t["status"], t.get("task_error")); return
    urllib.request.urlretrieve(t["model_urls"]["glb"], OUT / f"{pid}.glb")
    print(pid, "ok", tid, flush=True)
if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(7) as ex: list(ex.map(make, sys.argv[1:] or IDS))
