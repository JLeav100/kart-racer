"""Make the 2D concept images with Meshy text-to-image (3 credits each).
Needs network access to api.meshy.ai with the key added by the environment.
Usage: python3 art/tools/generate_concepts.py [id ...]   (default: every batch1 entry without an image)
Images land in art/concepts/<category>/<id>.jpg; task ids in art/concepts/tasks.json.
"""
import json, os, sys, time, io, urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), '..')
API = 'https://api.meshy.ai/openapi/v1/text-to-image'
MODEL = 'nano-banana'

def call(url, body=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body else None,
                                 headers={'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(req, timeout=60))

def make(a):
    out = os.path.join(ROOT, 'concepts', a['category'], a['id'] + '.jpg')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    tid = call(API, {'ai_model': MODEL, 'prompt': a['prompt'], 'aspect_ratio': a['aspect']})['result']
    while True:
        time.sleep(4)
        t = call(f'{API}/{tid}')
        if t['status'] in ('SUCCEEDED', 'FAILED', 'CANCELED'): break
    if t['status'] != 'SUCCEEDED':
        return a['id'], tid, 'FAILED ' + str(t.get('task_error'))
    raw = urllib.request.urlopen(t['image_urls'][0], timeout=120).read()
    Image.open(io.BytesIO(raw)).convert('RGB').save(out, quality=88)
    return a['id'], tid, 'ok'

if __name__ == '__main__':
    cat = json.load(open(os.path.join(ROOT, 'catalog.json')))
    ids = sys.argv[1:]
    todo = [a for a in cat if a['prompt'] and (a['id'] in ids if ids else
            a['status'] == 'batch1' and not os.path.exists(os.path.join(ROOT, 'concepts', a['category'], a['id'] + '.jpg')))]
    print('making', len(todo), flush=True)
    tp = os.path.join(ROOT, 'concepts', 'tasks.json')
    tasks = json.load(open(tp)) if os.path.exists(tp) else {}
    with ThreadPoolExecutor(6) as ex:
        for id, tid, st in ex.map(make, todo):
            print(id, st, flush=True); tasks[id] = tid
    json.dump(tasks, open(tp, 'w'), indent=1)
