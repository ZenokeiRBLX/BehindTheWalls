import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import export_geometry

argv = sys.argv[sys.argv.index("--") + 1:]
out_dir, dl_dir, manifest_path = argv[0], argv[1], argv[2]
specs = argv[3:]

manifest = {}
if os.path.exists(manifest_path):
    with open(manifest_path) as f:
        manifest = json.load(f)

for spec in specs:
    parts = spec.split(":")
    name = parts[0]
    limit = int(parts[1]) if len(parts) > 1 and parts[1] else 18000
    rename = parts[2] if len(parts) > 2 and parts[2] else None
    result = export_geometry.import_polyhaven(dl_dir, name, out_dir, limit, rename)
    manifest[result["name"]] = result
    print("EXPORTED", result["name"], [(m["name"], m["triangles"], m["vertices"]) for m in result["meshes"]], "from", result["triangles_before"])

with open(manifest_path, "w") as f:
    json.dump(manifest, f, indent=1)
