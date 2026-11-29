"""Turn approved concept images into 3D models with Meshy image-to-3D (about 30 credits each, textured).
Usage: python3 art/tools/generate_models.py <id> [id ...]
Writes art/models/<category>/<id>.glb plus a preview .png; task ids in art/models/tasks.json.
"""
import json, os, sys, time, base64, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.join(os.path.dirname(__file__), '..')
API = 'https://api.meshy.ai/openapi/v1/image-to-3d'

def call(url, body=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body else None,
                                 headers={'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(req, timeout=120))

def make(a):
    src = os.path.join(ROOT, 'concepts', a['category'], a['id'] + '.jpg')
    img = 'data:image/jpeg;base64,' + base64.b64encode(open(src, 'rb').read()).decode()
    tid = call(API, {'image_url': img, 'ai_model': 'latest', 'should_texture': True, 'enable_pbr': False,
                     'should_remesh': True, 'target_polycount': 15000, 'topology': 'triangle'})['result']
    while True:
        time.sleep(10)
        t = call(f'{API}/{tid}')
        if t['status'] in ('SUCCEEDED', 'FAILED', 'CANCELED'): break
    if t['status'] != 'SUCCEEDED':
        return a['id'], tid, 'FAILED ' + str(t.get('task_error'))
    out = os.path.join(ROOT, 'models', a['category'])
    os.makedirs(out, exist_ok=True)
    open(os.path.join(out, a['id'] + '.glb'), 'wb').write(urllib.request.urlopen(t['model_urls']['glb'], timeout=300).read())
    open(os.path.join(out, a['id'] + '.png'), 'wb').write(urllib.request.urlopen(t['thumbnail_url'], timeout=120).read())
    return a['id'], tid, 'ok (%s credits)' % t.get('consumed_credits')

if __name__ == '__main__':
    cat = {a['id']: a for a in json.load(open(os.path.join(ROOT, 'catalog.json')))}
    todo = [cat[i] for i in sys.argv[1:]]
    tp = os.path.join(ROOT, 'models', 'tasks.json')
    tasks = json.load(open(tp)) if os.path.exists(tp) else {}
    with ThreadPoolExecutor(4) as ex:
        for id, tid, st in ex.map(make, todo):
            print(id, st, flush=True); tasks[id] = tid
    json.dump(tasks, open(tp, 'w'), indent=1)
