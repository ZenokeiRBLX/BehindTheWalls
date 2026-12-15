import json
import os
import sys

if len(sys.argv) > 4:
    sys.path.append(sys.argv[4])

import numpy as np
from PIL import Image

manifest_path, out_dir, only = sys.argv[1], sys.argv[2], sys.argv[3]
names = set(only.split(",")) if only else None
SIZE = 1024
AO_STRENGTH = 0.85
os.makedirs(out_dir, exist_ok=True)


def load(path, mode="RGB"):
    img = Image.open(path).convert(mode)
    if max(img.size) > SIZE:
        img = img.resize((SIZE, SIZE), Image.LANCZOS)
    return np.asarray(img).astype(np.float32) / 255.0


def save(arr, path):
    arr = np.clip(arr, 0.0, 1.0)
    Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8)).save(path, optimize=True)


def flat(arr):
    return float(arr.max() - arr.min()) < 0.04


def pick(images, *keys):
    for name, path in images.items():
        low = name.lower()
        if any(k in low for k in keys):
            return path
    for name, path in images.items():
        low = os.path.basename(path).lower()
        if any(k in low for k in keys):
            return path
    return None


with open(manifest_path) as f:
    manifest = json.load(f)

report_path = os.path.join(out_dir, "textures.json")
report = {}
if os.path.exists(report_path):
    with open(report_path) as f:
        report = json.load(f)
for name, entry in manifest.items():
    if names and name not in names:
        continue
    for material, images in entry.get("materials", {}).items():
        label = name if len(entry["materials"]) == 1 else name + "_" + "".join(c if c.isalnum() else "_" for c in material)
        diff = pick(images, "diff", "albedo", "basecolor", "base_color", "col")
        arm = pick(images, "arm", "metallic-", "roughness")
        nor = pick(images, "nor_gl", "normal", "nor")
        rough = pick(images, "rough")
        metal = pick(images, "metal")
        out = {}
        ao = None
        if arm:
            packed = load(arm)
            ao = packed[..., 0]
            rough_arr = packed[..., 1]
            metal_arr = packed[..., 2]
        else:
            rough_arr = load(rough, "L") if rough else None
            metal_arr = load(metal, "L") if metal else None
        if diff:
            color = load(diff)
            if ao is not None and color.shape[:2] == ao.shape[:2] and not flat(ao):
                color = color * (1.0 - AO_STRENGTH + AO_STRENGTH * ao[..., None])
            path = os.path.join(out_dir, label + "_Color.png")
            save(color, path)
            out["Color"] = path
        if nor:
            path = os.path.join(out_dir, label + "_Normal.png")
            save(load(nor), path)
            out["Normal"] = path
        if rough_arr is not None and not flat(rough_arr):
            path = os.path.join(out_dir, label + "_Rough.png")
            save(rough_arr, path)
            out["Rough"] = path
        elif rough_arr is not None:
            out["RoughValue"] = float(rough_arr.mean())
        if metal_arr is not None and not flat(metal_arr):
            path = os.path.join(out_dir, label + "_Metal.png")
            save(metal_arr, path)
            out["Metal"] = path
        elif metal_arr is not None:
            out["MetalValue"] = float(metal_arr.mean())
        report[label] = out
        print(label, sorted(out.keys()))

with open(report_path, "w") as f:
    json.dump(report, f, indent=1)
