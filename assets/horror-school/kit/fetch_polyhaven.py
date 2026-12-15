import json
import os
import sys
import urllib.request

out = sys.argv[1]
names = sys.argv[2:]


def get(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "asset-browser"})
    with urllib.request.urlopen(req) as r, open(path, "wb") as f:
        f.write(r.read())


for name in names:
    req = urllib.request.Request("https://api.polyhaven.com/files/" + name, headers={"User-Agent": "asset-browser"})
    files = json.load(urllib.request.urlopen(req))
    g = files["gltf"]["1k"]["gltf"]
    base = os.path.join(out, name)
    get(g["url"], os.path.join(base, os.path.basename(g["url"])))
    for rel, info in g["include"].items():
        get(info["url"], os.path.join(base, rel))
    print(name, "ok", sorted(g["include"].keys()))
