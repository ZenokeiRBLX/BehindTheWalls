import json
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import architecture as arch
import export_geometry as eg

arch.PERIOD.update({"Housing": 4, "Louvre": 4, "Tube": 4, "Lens": 4, "Paint": 5, "Chrome": 4, "Brass": 4, "Iron": 3, "Glass": 4, "Plaster": 1.2, "RawPlaster": 1.2, "TileFace": 1, "Wood": 1.5, "Cable": 2, "Shadow": 4})

rng = random.Random(7)


def basis(axis):
    ax = [axis[0], axis[1], axis[2]]
    length = math.sqrt(sum(c * c for c in ax))
    ax = [c / length for c in ax]
    ref = (0, 1, 0) if abs(ax[1]) < 0.9 else (1, 0, 0)
    u = [ax[1] * ref[2] - ax[2] * ref[1], ax[2] * ref[0] - ax[0] * ref[2], ax[0] * ref[1] - ax[1] * ref[0]]
    ul = math.sqrt(sum(c * c for c in u))
    u = [c / ul for c in u]
    v = [ax[1] * u[2] - ax[2] * u[1], ax[2] * u[0] - ax[0] * u[2], ax[0] * u[1] - ax[1] * u[0]]
    return ax, u, v


def tube(b, p0, p1, radius, segments, mat, caps=True, smooth=True):
    axis = [p1[i] - p0[i] for i in range(3)]
    length = math.sqrt(sum(c * c for c in axis))
    ax, u, v = basis(axis)
    per = arch.PERIOD[mat]
    ring0, ring1 = [], []
    for k in range(segments + 1):
        a = 2 * math.pi * k / segments
        off = [radius * (math.cos(a) * u[i] + math.sin(a) * v[i]) for i in range(3)]
        ring0.append(tuple(p0[i] + off[i] for i in range(3)))
        ring1.append(tuple(p1[i] + off[i] for i in range(3)))
    circ = 2 * math.pi * radius
    for k in range(segments):
        a = 2 * math.pi * (k + 0.5) / segments
        out = tuple(math.cos(a) * u[i] + math.sin(a) * v[i] for i in range(3))
        q = [ring0[k], ring0[k + 1], ring1[k + 1], ring1[k]]
        uvs = [(circ * k / segments / per, 0), (circ * (k + 1) / segments / per, 0), (circ * (k + 1) / segments / per, length / per), (circ * k / segments / per, length / per)]
        b.face(q, uvs, mat, outward=out, share=False, smooth=smooth)
    if caps:
        b.face(ring0[:-1], [(0.5, 0.5)] * segments, mat, outward=tuple(-c for c in ax), share=False)
        b.face(ring1[:-1], [(0.5, 0.5)] * segments, mat, outward=tuple(ax), share=False)


def slab(b, lo, hi, mat, faces=(0, 1, 2, 3, 4, 5)):
    arch.box(b, lo, hi, mat, faces=faces, bevel=False)


def save(out_dir, name, builder, manifest, extra=None):
    obj = builder.finish()
    results = eg.export_objects(out_dir, name, [obj], 1.0)
    for r in results:
        r.pop("vertices", None)
        r["model"] = name
        if extra:
            r.update(extra)
    manifest[name] = results
    eg.clear_scene()


def troffer():
    b = arch.Builder("Troffer")
    b.smooth_angle = 35
    hx, hz = 5.0, 2.5
    ix, iz = 4.72, 2.22
    fy = -0.06
    outer = [(-hx, fy, -hz), (hx, fy, -hz), (hx, fy, hz), (-hx, fy, hz)]
    inner = [(-ix, fy, -iz), (ix, fy, -iz), (ix, fy, iz), (-ix, fy, iz)]
    for k in range(4):
        n = (k + 1) % 4
        q = [outer[k], outer[n], inner[n], inner[k]]
        b.face(q, [(p[0] / 4, p[2] / 4) for p in q], "Housing", outward=(0, -1, 0), share=False)
        top = [(p[0], 0.0, p[2]) for p in (outer[k], outer[n])]
        q = [outer[k], outer[n], top[1], top[0]]
        mid = ((outer[k][0] + outer[n][0]) / 2, (outer[k][2] + outer[n][2]) / 2)
        b.face(q, [(0, 0), (1, 0), (1, 0.02), (0, 0.02)], "Housing", outward=(mid[0], 0, mid[1]), share=False)
    tx, tz, ty = 4.3, 1.55, 0.34
    rim = [(-ix, 0.0, -iz), (ix, 0.0, -iz), (ix, 0.0, iz), (-ix, 0.0, iz)]
    top = [(-tx, ty, -tz), (tx, ty, -tz), (tx, ty, tz), (-tx, ty, tz)]
    for k in range(4):
        n = (k + 1) % 4
        mid = ((rim[k][0] + rim[n][0]) / 2, (rim[k][2] + rim[n][2]) / 2)
        q = [inner[k], inner[n], rim[n], rim[k]]
        b.face(q, [(0, 0), (1, 0), (1, 0.02), (0, 0.02)], "Housing", outward=(-mid[0], 0, -mid[1]), share=False)
        q = [rim[k], rim[n], top[n], top[k]]
        b.face(q, [(p[0] / 4, p[2] / 4) for p in q], "Housing", outward=(-mid[0], -2, -mid[1]), share=False)
    b.face(top, [(p[0] / 4, p[2] / 4) for p in top], "Housing", outward=(0, -1, 0), share=False)
    for z in (-1.5, 0.0, 1.5):
        for sx in (-1, 1):
            slab(b, (sx * 4.55 - 0.13, 0.12, z - 0.14), (sx * 4.55 + 0.13, ty, z + 0.14), "Housing")
    for z in (-0.75, 0.75):
        blade(b, "x", z, -ix, ix)
    cells = 7
    for k in range(1, cells):
        x = -ix + k * (2 * ix / cells)
        blade(b, "z", x, -iz, iz)
    for z in (-1.5, 0.0, 1.5):
        tube(b, (-4.42, 0.2, z), (4.42, 0.2, z), 0.1, 12, "Tube")
    return b


def blade(b, axis, at, a0, a1):
    profile = [(-0.018, -0.03), (0.018, -0.03), (0.03, 0.06), (0.05, 0.16), (0.07, 0.22), (-0.07, 0.22), (-0.05, 0.16), (-0.03, 0.06)]
    pts = []
    for d, y in profile:
        pts.append((d, y))
    for k in range(len(pts)):
        n = (k + 1) % len(pts)
        (da, ya), (dc, yc) = pts[k], pts[n]
        if axis == "x":
            q = [(a0, ya, at + da), (a1, ya, at + da), (a1, yc, at + dc), (a0, yc, at + dc)]
            out = (0, -(dc - da), (yc - ya))
        else:
            q = [(at + da, ya, a0), (at + da, ya, a1), (at + dc, yc, a1), (at + dc, yc, a0)]
            out = ((yc - ya), -(dc - da), 0)
        b.face(q, [(0, 0), (1, 0), (1, 0.05), (0, 0.05)], "Louvre", outward=out, share=False, smooth=True)


def emergency():
    b = arch.Builder("Emergency")
    b.bevel = 0.06
    arch.box(b, (-1.3, -0.4, -0.55), (1.3, 0.4, 0.55), "Housing")
    lens = arch.Builder("EmergencyLens")
    for x in (-0.65, 0.65):
        tube(lens, (x - 0.45, -0.42, 0), (x + 0.45, -0.42, 0), 0.3, 14, "Lens")
    return b, lens


def exit_housing():
    b = arch.Builder("ExitHousing")
    b.bevel = 0.04
    arch.box(b, (-2.5, -0.9, -0.08), (2.5, 0.9, 0.22), "Housing")
    w = 0.2
    for lo, hi in (((-2.5, -0.9, -0.22), (2.5, -0.9 + w, -0.08)), ((-2.5, 0.9 - w, -0.22), (2.5, 0.9, -0.08)), ((-2.5, -0.9 + w, -0.22), (-2.5 + w, 0.9 - w, -0.08)), ((2.5 - w, -0.9 + w, -0.22), (2.5, 0.9 - w, -0.08))):
        arch.box(b, lo, hi, "Housing")
    arch.box(b, (-0.5, 0.9, -0.05), (0.5, 1.4, 0.15), "Housing")
    return b


def lockers(open_index=None):
    b = arch.Builder("Lockers")
    b.bevel = 0.025
    n, w, h, d = 4, 1.25, 6.8, 1.5
    x0 = -n * w / 2
    fz = -d / 2
    arch.box(b, (x0, 0.42, fz + 0.02), (-x0, h - 0.18, d / 2), "Paint", faces=(2, 3, 5))
    arch.box(b, (x0 + 0.12, 0, fz + 0.12), (-x0 - 0.12, 0.42, d / 2), "Paint", faces=(0, 2, 3, 5))
    cap = [(x0 - 0.03, h - 0.18, fz - 0.04), (-x0 + 0.03, h - 0.18, fz - 0.04), (-x0 + 0.03, h, d / 2), (x0 - 0.03, h, d / 2)]
    arch.box(b, (x0 - 0.03, h - 0.24, fz - 0.04), (-x0 + 0.03, h - 0.18, d / 2), "Paint", faces=(1, 2, 3, 5))
    b.face(cap, [(p[0] / 5, p[2] / 5) for p in cap], "Paint", outward=(0, 1, -0.3), share=False)
    for side in (-1, 1):
        sx = side * -x0 + side * 0.03
        tri = [(sx, h - 0.18, fz - 0.04), (sx, h, d / 2), (sx, h - 0.18, d / 2)]
        b.face(tri, [(p[2] / 5, p[1] / 5) for p in tri], "Paint", outward=(side, 0, 0), share=False)
    trim = arch.Builder("LockerTrim")
    trim.bevel = 0.012
    for i in range(n):
        lx0 = x0 + i * w + 0.035
        lx1 = x0 + (i + 1) * w - 0.035
        door = arch.Builder("door")
        door.bevel = 0.02
        dy0, dy1 = 0.48, h - 0.26
        dz0, dz1 = fz - 0.05, fz + 0.01
        arch.box(door, (lx0, dy0, dz0), (lx1, dy1, dz1), "Paint")
        for k in range(5):
            for base in (dy1 - 0.55, dy0 + 0.75):
                y = base - k * 0.13
                arch.box(door, (lx0 + 0.2, y - 0.035, dz0 - 0.035), (lx1 - 0.2, y + 0.035, dz0), "Paint", faces=(0, 1, 2, 3, 5))
        hx = lx1 - 0.22
        arch.box(door, (hx - 0.05, 3.1, dz0 - 0.1), (hx + 0.05, 3.7, dz0), "Chrome", faces=(0, 1, 2, 3, 5))
        arch.box(door, (lx0 + 0.42, dy1 - 0.25, dz0 - 0.012), (lx1 - 0.42, dy1 - 0.12, dz0), "Brass", faces=(0, 1, 2, 3, 5))
        if open_index == i:
            angle = math.radians(-62)
            ca, sa = math.cos(angle), math.sin(angle)
            for v in door.bm.verts:
                rx, ry, rz = -v.co.x, v.co.z, v.co.y
                px, pz = rx - lx0, rz - dz1
                nx = lx0 + px * ca - pz * sa
                nz = dz1 + px * sa + pz * ca
                v.co.x, v.co.y = -nx, nz
            arch.box(b, (lx0, dy0, fz + 0.02), (lx1, dy1, fz + 0.03), "Shadow", faces=(5,), bevel=False)
        merge(b, door)
    return b


def merge(target, source):
    mapping = {}
    for v in source.bm.verts:
        mapping[v] = target.bm.verts.new(v.co)
    uv_s = source.uv
    for f in source.bm.faces:
        try:
            nf = target.bm.faces.new([mapping[v] for v in f.verts])
        except ValueError:
            continue
        nf.material_index = target.mat(source.mats[f.material_index])
        nf.smooth = f.smooth
        for l_new, l_old in zip(nf.loops, f.loops):
            l_new[target.uv].uv = l_old[uv_s].uv
    for e in source.bm.edges:
        if e[source.bw] > 0:
            key = {mapping[e.verts[0]], mapping[e.verts[1]]}
            for ne in mapping[e.verts[0]].link_edges:
                if set(ne.verts) == key:
                    ne[target.bw] = e[source.bw]
    source.bm.free()


def radiator():
    b = arch.Builder("Radiator")
    b.smooth_angle = 50
    sections, pitch = 14, 0.3
    x0 = -(sections - 1) * pitch / 2
    for s in range(sections):
        x = x0 + s * pitch
        for z in (-0.22, 0.0, 0.22):
            tube(b, (x, 0.38, z), (x, 2.82, z), 0.085, 8, "Iron", caps=False)
        for y in (0.38, 2.82):
            tube(b, (x, y, -0.26), (x, y, 0.26), 0.12, 8, "Iron")
        slab(b, (x - 0.1, 0.5, -0.05), (x + 0.1, 2.7, 0.05), "Iron")
    for y in (0.38, 2.82):
        tube(b, (x0 - 0.15, y, 0), (-x0 + 0.15, y, 0), 0.07, 8, "Iron")
    for sx in (x0, -x0):
        slab(b, (sx - 0.12, 0, -0.3), (sx + 0.12, 0.3, 0.3), "Iron")
    tube(b, (-x0 + 0.15, 0.38, 0), (-x0 + 0.55, 0.38, 0), 0.09, 8, "Iron")
    tube(b, (-x0 + 0.55, 0.38, 0), (-x0 + 0.55, 0.0, 0), 0.09, 8, "Iron")
    return b


def jagged_outline(count, rough):
    pts = []
    for k in range(count):
        a = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / count
        r = 0.5 * rng.uniform(1 - rough, 1.0)
        pts.append((math.cos(a) * r, math.sin(a) * r))
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    sx = 1 / (max(xs) - min(xs))
    sz = 1 / (max(zs) - min(zs))
    cx, cz = (max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2
    return [((p[0] - cx) * sx, (p[1] - cz) * sz) for p in pts]


def chunk(name, top_mat, side_mat, count=9, rough=0.45, bumps=0.12):
    b = arch.Builder(name)
    b.smooth_angle = 25
    outline = jagged_outline(count, rough)
    top = [(x, 0.5 - rng.uniform(0, bumps), z) for x, z in outline]
    bottom = [(x * rng.uniform(0.92, 1.0), -0.5 + rng.uniform(0, bumps), z * rng.uniform(0.92, 1.0)) for x, z in outline]
    per = arch.PERIOD[top_mat]
    inner = [(x * 0.55 + rng.uniform(-0.04, 0.04), 0.5 - rng.uniform(0, bumps * 1.5), z * 0.55 + rng.uniform(-0.04, 0.04)) for x, _, z in top]
    peak = (rng.uniform(-0.05, 0.05), 0.5 - rng.uniform(0, bumps), rng.uniform(-0.05, 0.05))
    for k in range(len(top)):
        n = (k + 1) % len(top)
        q = [top[k], top[n], inner[n], inner[k]]
        b.face(q, [(p[0] / per + 0.3, p[2] / per + 0.2) for p in q], top_mat, outward=(0, 1, 0), share=False)
        t = [inner[k], inner[n], peak]
        b.face(t, [(p[0] / per + 0.3, p[2] / per + 0.2) for p in t], top_mat, outward=(0, 1, 0), share=False)
    b.face(bottom, [(p[0] / 1.2, p[2] / 1.2) for p in bottom], side_mat, outward=(0, -1, 0), share=False)
    for k in range(len(outline)):
        n = (k + 1) % len(outline)
        q = [bottom[k], bottom[n], top[n], top[k]]
        mx, mz = (outline[k][0] + outline[n][0]) / 2, (outline[k][1] + outline[n][1]) / 2
        u0 = k / len(outline) * 3
        u1 = (k + 1) / len(outline) * 3
        b.face(q, [(u0, 0), (u1, 0), (u1, 0.4), (u0, 0.4)], side_mat, outward=(mx, 0, mz), share=False)
    return b


def splinter(name, mat):
    b = arch.Builder(name)
    b.smooth_angle = 20
    ends = []
    for side in (-1, 1):
        teeth = []
        for k in range(5):
            t = -0.5 + k * 0.25
            teeth.append((side * (0.5 - rng.uniform(0, 0.12) if k % 2 else 0.5 - rng.uniform(0.08, 0.2)), t))
        ends.append(teeth)
    outline = [(x, z) for x, z in ends[0]] + [(x, z) for x, z in reversed(ends[1])]
    outline = [(p[0], p[1]) for p in outline]
    top = [(x, 0.5, z) for x, z in outline]
    bottom = [(x, -0.5, z) for x, z in outline]
    b.face(top, [(p[0] * 3, p[2] * 0.6) for p in top], mat, outward=(0, 1, 0), share=False)
    b.face(bottom, [(p[0] * 3, p[2] * 0.6) for p in bottom], mat, outward=(0, -1, 0), share=False)
    for k in range(len(outline)):
        n = (k + 1) % len(outline)
        q = [bottom[k], bottom[n], top[n], top[k]]
        mx, mz = (outline[k][0] + outline[n][0]) / 2, (outline[k][1] + outline[n][1]) / 2
        b.face(q, [(0, 0), (1, 0), (1, 0.2), (0, 0.2)], mat, outward=(mx, 0, mz), share=False)
    return b


def shard(name):
    b = arch.Builder(name)
    count = rng.choice((3, 4, 4, 5))
    outline = jagged_outline(count, 0.6)
    top = [(x, 0.5, z) for x, z in outline]
    bottom = [(x, -0.5, z) for x, z in outline]
    b.face(top, [(p[0], p[2]) for p in top], "Glass", outward=(0, 1, 0), share=False)
    b.face(bottom, [(p[0], p[2]) for p in bottom], "Glass", outward=(0, -1, 0), share=False)
    for k in range(len(outline)):
        n = (k + 1) % len(outline)
        q = [bottom[k], bottom[n], top[n], top[k]]
        mx, mz = (outline[k][0] + outline[n][0]) / 2, (outline[k][1] + outline[n][1]) / 2
        b.face(q, [(0, 0), (1, 0), (1, 0.1), (0, 0.1)], "Glass", outward=(mx, 0, mz), share=False)
    return b


def ceiling_tile(name, broken):
    b = arch.Builder(name)
    c = 0.06
    outline = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]
    if broken:
        outline = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.18), (0.3, 0.27), (0.22, 0.38), (0.05, 0.42), (-0.06, 0.5), (-0.5, 0.5)]
    top = [(x, 0.5, z) for x, z in outline]
    bottom = [(x * (1 - c), -0.5, z * (1 - c)) for x, z in outline]
    mid = [(x, 0.1, z) for x, z in outline]
    b.face(bottom, [((p[0] + 0.5) / 6, (p[2] + 0.5) / 6) for p in bottom], "TileFace", outward=(0, -1, 0), share=False)
    b.face(top, [((p[0] + 0.5) / 6 + 0.5, (p[2] + 0.5) / 6) for p in top], "RawPlaster", outward=(0, 1, 0), share=False)
    for k in range(len(outline)):
        n = (k + 1) % len(outline)
        mx, mz = (outline[k][0] + outline[n][0]) / 2, (outline[k][1] + outline[n][1]) / 2
        q = [bottom[k], bottom[n], mid[n], mid[k]]
        b.face(q, [((p[0] + 0.5) / 6, (p[2] + 0.5) / 6) for p in q], "TileFace", outward=(mx, -1, mz), share=False)
        q = [mid[k], mid[n], top[n], top[k]]
        b.face(q, [(0, 0), (0.2, 0), (0.2, 0.05), (0, 0.05)], "RawPlaster", outward=(mx, 0, mz), share=False)
    return b


def tbar(name):
    b = arch.Builder(name)
    arch.box(b, (-0.5, -0.5, -0.5), (0.5, -0.3, 0.5), "Housing", bevel=False)
    arch.box(b, (-0.5, -0.3, -0.12), (0.5, 0.5, 0.12), "Housing", faces=(0, 2, 3, 4, 5), bevel=False)
    return b


def cable(name):
    b = arch.Builder(name)
    b.smooth_angle = 80
    pts = []
    for k in range(9):
        t = k / 8
        pts.append((math.sin(t * 5.1) * 0.25 * t, -0.5 + t, math.cos(t * 3.7) * 0.2 * t))
    for k in range(8):
        tube(b, pts[k], pts[k + 1], 0.22, 6, "Cable", caps=k in (0, 7))
    return b


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out_dir, manifest_path = argv[0], argv[1]
    eg.clear_scene()
    manifest = {}
    save(out_dir, "Troffer", troffer(), manifest)
    box_b, lens_b = emergency()
    save(out_dir, "Emergency", box_b, manifest)
    save(out_dir, "EmergencyLens", lens_b, manifest)
    save(out_dir, "ExitHousing", exit_housing(), manifest)
    save(out_dir, "Lockers", lockers(), manifest)
    save(out_dir, "LockersOpen", lockers(2), manifest)
    save(out_dir, "Radiator", radiator(), manifest)
    for k in range(3):
        save(out_dir, f"PlasterChunk{k + 1}", chunk(f"PlasterChunk{k + 1}", "Plaster", "RawPlaster"), manifest, {"Unit": True})
    for k in range(2):
        save(out_dir, f"TileChunk{k + 1}", chunk(f"TileChunk{k + 1}", "TileFace", "RawPlaster", 7, 0.5, 0.05), manifest, {"Unit": True})
    for k in range(3):
        save(out_dir, f"Shard{k + 1}", shard(f"Shard{k + 1}"), manifest, {"Unit": True})
    save(out_dir, "Lath", splinter("Lath", "Wood"), manifest, {"Unit": True})
    save(out_dir, "Stud", splinter("Stud", "Wood"), manifest, {"Unit": True})
    save(out_dir, "CeilingTile", ceiling_tile("CeilingTile", False), manifest, {"Unit": True})
    save(out_dir, "BrokenTile", ceiling_tile("BrokenTile", True), manifest, {"Unit": True})
    save(out_dir, "TBar", tbar("TBar"), manifest, {"Unit": True})
    save(out_dir, "Cable", cable("Cable"), manifest, {"Unit": True})
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)
    for name, results in manifest.items():
        print("FIX", name, [(r["name"], r["material"], r["triangles"]) for r in results])


if __name__ == "__main__":
    main()
