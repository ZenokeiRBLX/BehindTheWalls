import json
import math
import os
import random
import sys

import bmesh
import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import export_geometry as eg

PERIOD = {
    "WallUpper": 12, "WallLower": 10, "Floor": 14, "Ceiling": 30, "CeilingStained": 30, "Brick": 6,
    "Concrete": 10, "Walk": 14, "Asphalt": 16, "Trim": 6, "Roof": 12, "Deck": 10, "Grid": 4, "Spire": 6,
}
CELL = 250
TILE = 5
SEED = 20261215

WALLS = {("Shell", "InnerWall"): 0.07, ("Shell", "Partition"): 0.07, ("Shell", "BrickWall"): 0.035}
TRIMS = {"Baseboard", "ChairRail", "PictureRail"}
BANDS = {"Plinth", "SillCourse", "HeadCourse", "Cornice", "Coping"}
BOXES = {
    ("Shell", "Threshold"): ("Trim", 0.04),
    ("Doors", "Threshold"): ("Trim", 0.04),
    ("Doors", "Step"): ("Concrete", 0.07),
    ("Doors", "Landing"): ("Concrete", 0.07),
    ("Entrance", "Step"): ("Concrete", 0.07),
    ("Entrance", "Landing"): ("Concrete", 0.07),
    ("Entrance", "Threshold"): ("Trim", 0.04),
    ("Entrance", "Pilaster"): ("Concrete", 0.06),
    ("Entrance", "CheekWall"): ("Brick", 0.035),
    ("Entrance", "CheekCap"): ("Concrete", 0.08),
    ("Grounds", "Sidewalk"): ("Walk", 0.12),
    ("Grounds", "Walk"): ("Walk", 0.12),
    ("Grounds", "Curb"): ("Concrete", 0.22),
    ("Grounds", "SignBase"): ("Brick", 0.035),
    ("Grounds", "SignCap"): ("Concrete", 0.08),
    ("Grounds", "FlagBase"): ("Concrete", 0.08),
    ("Tower", "TowerBody"): ("Brick", 0.035),
    ("Tower", "TowerBand"): ("Concrete", 0.06),
    ("Tower", "ClockSurround"): ("Concrete", 0.06),
    ("Tower", "LancetSill"): ("Concrete", 0.05),
    ("Tower", "LancetHead"): ("Concrete", 0.05),
}

PROFILES = {
    "Baseboard": [(0, 0), (1.0, 0), (0.98, 0.03), (0.93, 0.07), (0.85, 0.1), (0.74, 0.12), (0.62, 0.13), (0.62, 0.76), (0.7, 0.78), (0.73, 0.82), (0.7, 0.87), (0.6, 0.9), (0.48, 0.92), (0.38, 0.96), (0.3, 1.0), (0, 1.0)],
    "ChairRail": [(0, 0), (0.3, 0), (0.42, 0.04), (0.52, 0.12), (0.62, 0.18), (0.78, 0.22), (0.92, 0.3), (1.0, 0.42), (0.99, 0.55), (0.92, 0.66), (0.8, 0.73), (0.64, 0.78), (0.54, 0.86), (0.44, 0.95), (0.3, 1.0), (0, 1.0)],
    "PictureRail": [(0, 0), (0.42, 0), (0.56, 0.05), (0.66, 0.14), (0.72, 0.28), (0.78, 0.44), (0.9, 0.56), (1.0, 0.7), (0.98, 0.84), (0.88, 0.95), (0.7, 1.0), (0, 1.0)],
    "Plinth": [(0, 0), (1.0, 0), (1.0, 0.78), (0.96, 0.82), (0.45, 0.98), (0, 1.0)],
    "SillCourse": [(0, 0), (0.9, 0), (0.9, 0.14), (0.94, 0.14), (0.94, 0.06), (1.0, 0.1), (1.0, 0.58), (0.96, 0.66), (0.12, 0.98), (0, 1.0)],
    "HeadCourse": [(0, 0), (0.92, 0), (0.98, 0.05), (1.0, 0.12), (1.0, 0.86), (0.97, 0.94), (0.9, 1.0), (0, 1.0)],
    "Cornice": [(0, 0), (0.25, 0), (0.3, 0.06), (0.36, 0.12), (0.46, 0.16), (0.54, 0.24), (0.6, 0.34), (0.68, 0.4), (0.8, 0.42), (0.86, 0.46), (0.88, 0.5), (1.0, 0.52), (1.0, 0.8), (0.96, 0.86), (0.9, 0.88), (0.86, 0.94), (0.8, 1.0), (0, 1.0)],
    "Coping": [(0, 0), (1.0, 0), (1.0, 0.45), (0.97, 0.55), (0.6, 1.0), (0.4, 1.0), (0.03, 0.55), (0, 0.45), (0, 0)],
    "BoardFrame": [(0, 0), (0.6, 0), (0.82, 0.1), (1.0, 0.3), (1.0, 0.7), (0.85, 0.9), (0.6, 1.0), (0, 1.0)],
    "ChalkTray": [(0, 0), (0.9, 0), (1.0, 0.25), (1.0, 1.0), (0.9, 1.0), (0.88, 0.55), (0.12, 0.55), (0.1, 1.0), (0, 1.0)],
}
CLOSED = {"Coping"}
SWEEP_MATERIAL = {"BoardFrame": "Trim", "ChalkTray": "Trim", "Baseboard": "Trim", "ChairRail": "Trim", "PictureRail": "Trim", "Plinth": "Concrete", "SillCourse": "Concrete", "HeadCourse": "Concrete", "Cornice": "Concrete", "Coping": "Concrete"}

rng = random.Random(SEED)


def key_of(row):
    var = row["var"]
    return var[3:] if var.startswith("HS_") else row["mat"]


def aabb(row):
    r, s, p = row["rot"], row["size"], row["pos"]
    h = [sum(abs(r[i * 3 + j]) * s[j] / 2 for j in range(3)) for i in range(3)]
    return [p[i] - h[i] for i in range(3)], [p[i] + h[i] for i in range(3)]


def newell(points):
    n = [0.0, 0.0, 0.0]
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        n[0] += (a[1] - b[1]) * (a[2] + b[2])
        n[1] += (a[2] - b[2]) * (a[0] + b[0])
        n[2] += (a[0] - b[0]) * (a[1] + b[1])
    return n


class Builder:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.bw = self.bm.edges.layers.bevel_weight.verify()
        self.verts = {}
        self.mats = []
        self.bevel = None
        self.smooth_angle = 30

    def v(self, p, share=True):
        key = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        if share and key in self.verts:
            return self.verts[key]
        vert = self.bm.verts.new((-p[0], p[2], p[1]))
        if share:
            self.verts[key] = vert
        return vert

    def mat(self, key):
        if key not in self.mats:
            self.mats.append(key)
        return self.mats.index(key)

    def face(self, pts, uvs, mat, outward=None, share=True, smooth=False):
        if outward is not None:
            n = newell(pts)
            if n[0] * outward[0] + n[1] * outward[1] + n[2] * outward[2] < 0:
                pts = list(reversed(pts))
                uvs = list(reversed(uvs))
        vs = [self.v(p, share) for p in pts]
        if len(set(vs)) < 3:
            return None
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mat(mat)
        f.smooth = smooth
        for loop, (u, w) in zip(f.loops, uvs):
            loop[self.uv].uv = (u, w)
        return f

    def finish(self):
        if not self.bm.faces:
            self.bm.free()
            return None
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(self.smooth_angle)
        for key in self.mats:
            mat = bpy.data.materials.get(key) or bpy.data.materials.new(key)
            me.materials.append(mat)
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(obj)
        if self.bevel:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = self.bevel
            mod.segments = 2
            mod.limit_method = "WEIGHT"
            mod.harden_normals = True
        return obj


builders = {}


def builder(cx, cz, kind, bevel=None, smooth=30):
    cell = (math.floor(cx / CELL), math.floor(cz / CELL))
    key = (cell, kind, bevel)
    b = builders.get(key)
    if b is None:
        b = Builder(f"{kind}_{cell[0]}_{cell[1]}_{bevel}")
        b.bevel = bevel
        b.smooth_angle = smooth
        b.cell = cell
        builders[key] = b
    return b


def box_uv(p, axis, mat):
    per = PERIOD[mat]
    if axis == 1:
        return (p[0] / per, p[2] / per)
    if axis == 0:
        return (p[2] / per, p[1] / per)
    return (p[0] / per, p[1] / per)


def box(b, lo, hi, mat, faces=(0, 1, 2, 3, 4, 5), bevel=True, mats=None):
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    c = [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), (x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)]
    spec = [
        ((4, 5, 6, 7), (0, 1, 0), 1), ((0, 3, 2, 1), (0, -1, 0), 1),
        ((1, 2, 6, 5), (1, 0, 0), 0), ((0, 4, 7, 3), (-1, 0, 0), 0),
        ((3, 7, 6, 2), (0, 0, 1), 2), ((0, 1, 5, 4), (0, 0, -1), 2),
    ]
    made = []
    for index in faces:
        ids, n, axis = spec[index]
        pts = [c[i] for i in ids]
        m = (mats or {}).get(index, mat)
        f = b.face(pts, [box_uv(p, axis, m) for p in pts], m, outward=n)
        if f:
            made.append(f)
    if bevel:
        for f in made:
            for e in f.edges:
                e[b.bw] = 1.0
    return made


def walls(rows):
    groups = {}
    for row in rows:
        bevel = WALLS.get((row["top"], row["name"]))
        if bevel is None:
            continue
        lo, hi = aabb(row)
        dx, dz = hi[0] - lo[0], hi[2] - lo[2]
        axis = "x" if dx >= dz else "z"
        if axis == "x":
            d0, d1, u0, u1 = lo[2], hi[2], lo[0], hi[0]
        else:
            d0, d1, u0, u1 = lo[0], hi[0], lo[2], hi[2]
        key = (row["name"], axis, round((d0 + d1) / 2, 2), round(d1 - d0, 2))
        groups.setdefault(key, {"bevel": bevel, "rects": []})["rects"].append((u0, u1, lo[1], hi[1], key_of(row)))
    count = 0
    for (name, axis, center, thick), g in groups.items():
        rects = g["rects"]
        us = sorted(set(round(v, 4) for r in rects for v in (r[0], r[1])))
        ys = sorted(set(round(v, 4) for r in rects for v in (r[2], r[3])))
        nu, ny = len(us) - 1, len(ys) - 1
        cov = [[None] * ny for _ in range(nu)]
        for i in range(nu):
            mu = (us[i] + us[i + 1]) / 2
            for j in range(ny):
                my = (ys[j] + ys[j + 1]) / 2
                for r in rects:
                    if r[0] < mu < r[1] and r[2] < my < r[3]:
                        cov[i][j] = r[4]
                        break
        df, db = center + thick / 2, center - thick / 2

        def P(u, y, d):
            return (u, y, d) if axis == "x" else (d, y, u)

        thin = (0, 0, 1) if axis == "x" else (1, 0, 0)
        along = (1, 0, 0) if axis == "x" else (0, 0, 1)
        mid_u = (us[0] + us[-1]) / 2
        b = builder(mid_u if axis == "x" else center, center if axis == "x" else mid_u, "Wall" + name, g["bevel"])
        for i in range(nu):
            for j in range(ny):
                m = cov[i][j]
                if m is None:
                    continue
                per = PERIOD[m]
                u0, u1, y0, y1 = us[i], us[i + 1], ys[j], ys[j + 1]
                for d, sgn in ((df, 1), (db, -1)):
                    pts = [P(u0, y0, d), P(u1, y0, d), P(u1, y1, d), P(u0, y1, d)]
                    b.face(pts, [(p_u / per, p_y / per) for p_u, p_y in ((u0, y0), (u1, y0), (u1, y1), (u0, y1))], m, outward=tuple(sgn * t for t in thin))
                sides = []
                if i == 0 or cov[i - 1][j] is None:
                    sides.append(("u", u0, -1, i == 0))
                if i == nu - 1 or cov[i + 1][j] is None:
                    sides.append(("u", u1, 1, i == nu - 1))
                if j > 0 and cov[i][j - 1] is None:
                    sides.append(("y", y0, -1, False))
                if j < ny - 1 and cov[i][j + 1] is None:
                    sides.append(("y", y1, 1, False))
                for kind, at, sgn, end in sides:
                    if kind == "u":
                        pts = [P(at, y0, db), P(at, y0, df), P(at, y1, df), P(at, y1, db)]
                        uvs = [(db / per, y0 / per), (df / per, y0 / per), (df / per, y1 / per), (db / per, y1 / per)]
                        out = tuple(sgn * t for t in along)
                    else:
                        pts = [P(u0, at, db), P(u1, at, db), P(u1, at, df), P(u0, at, df)]
                        uvs = [(u0 / per, db / per), (u1 / per, db / per), (u1 / per, df / per), (u0 / per, df / per)]
                        out = (0, sgn, 0)
                    f = b.face(pts, uvs, m, outward=out)
                    if f and not end:
                        for e in f.edges:
                            a, c = e.verts[0].co, e.verts[1].co
                            same = abs(a.y - c.y) < 1e-4 if axis == "x" else abs(a.x - c.x) < 1e-4
                            if same:
                                e[b.bw] = 1.0
                count += 1
    return count


def sweep(b, profile, l0, l1, axis, back, direction, depth, y0, height, mat, closed=False):
    pts2 = [(back + direction * d * depth, y0 + h * height) for d, h in profile]
    per = PERIOD[mat]

    def P(l, dd, y):
        return (l, y, dd) if axis == "x" else (dd, y, l)

    arc = [0.0]
    for k in range(1, len(pts2)):
        arc.append(arc[-1] + math.dist(pts2[k - 1], pts2[k]))
    for k in range(len(pts2) - 1):
        (da, ya), (dc, yc) = pts2[k], pts2[k + 1]
        (pa, ha), (pc, hc) = profile[k], profile[k + 1]
        if not closed and abs(pa) < 1e-6 and abs(pc) < 1e-6:
            continue
        if abs(da - dc) < 1e-9 and abs(ya - yc) < 1e-9:
            continue
        nd, nh = (hc - ha), -(pc - pa)
        out = (0, nh, nd * direction) if axis == "x" else (nd * direction, nh, 0)
        quad = [P(l0, da, ya), P(l1, da, ya), P(l1, dc, yc), P(l0, dc, yc)]
        uvs = [(l0 / per, arc[k] / per), (l1 / per, arc[k] / per), (l1 / per, arc[k + 1] / per), (l0 / per, arc[k + 1] / per)]
        b.face(quad, uvs, mat, outward=out, smooth=True)
    ring2 = pts2[:-1] if closed else pts2
    for l, s in ((l0, -1), (l1, 1)):
        ring = [P(l, d, y) for d, y in ring2]
        uvs = [((d - back) * direction / per, y / per) for d, y in ring2]
        out = (s, 0, 0) if axis == "x" else (0, 0, s)
        b.face(ring, uvs, mat, outward=out, share=False)


def inside_xz(point, boxes):
    for lo, hi in boxes:
        if lo[0] <= point[0] <= hi[0] and lo[2] <= point[2] <= hi[2]:
            return True
    return False


def inside_any(point, boxes, pad=0.02):
    for lo, hi in boxes:
        if lo[0] - pad <= point[0] <= hi[0] + pad and lo[1] - pad <= point[1] <= hi[1] + pad and lo[2] - pad <= point[2] <= hi[2] + pad:
            return True
    return False


def sweeps(rows):
    wall_boxes = [aabb(r) for r in rows if (r["top"], r["name"]) in WALLS and r["name"] != "BrickWall"]
    floors = [aabb(r) for r in rows if r["top"] == "Shell" and r["name"] == "Floor"]
    count = 0
    for row in rows:
        name = row["name"]
        board = name in ("BoardFrame", "ChalkTray")
        if not ((row["top"] == "Finish" and name in TRIMS) or (row["top"] == "Shell" and name in BANDS) or board):
            continue
        lo, hi = aabb(row)
        dx, dz = hi[0] - lo[0], hi[2] - lo[2]
        if board and hi[1] - lo[1] > max(dx, dz):
            b = builder((lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, "BoxTrim", 0.05)
            box(b, lo, hi, "Trim")
            count += 1
            continue
        axis = "x" if dx >= dz else "z"
        if axis == "x":
            l0, l1, d0, d1 = lo[0], hi[0], lo[2], hi[2]
        else:
            l0, l1, d0, d1 = lo[2], hi[2], lo[0], hi[0]
        lm, ym = (l0 + l1) / 2, (lo[1] + hi[1]) / 2

        def at(l, d, y):
            return (l, y, d) if axis == "x" else (d, y, l)

        if name in TRIMS or board:
            low_side = inside_any(at(lm, d0 - 0.12, ym), wall_boxes)
            high_side = inside_any(at(lm, d1 + 0.12, ym), wall_boxes)
            back_is_low = low_side or not high_side
        else:
            low_in = inside_xz(at(lm, d0 - 3, 0), floors)
            high_in = inside_xz(at(lm, d1 + 3, 0), floors)
            back_is_low = low_in or not high_in
        back, direction = (d0, 1) if back_is_low else (d1, -1)
        cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
        b = builder(cx, cz, "Sweep", None, 40)
        sweep(b, PROFILES[name], l0, l1, axis, back, direction, d1 - d0, lo[1], hi[1] - lo[1], SWEEP_MATERIAL[name], name in CLOSED)
        count += 1
    return count


def boxes(rows):
    count = 0
    for row in rows:
        spec = BOXES.get((row["top"], row["name"]))
        if spec is None:
            continue
        mat, bevel = spec
        lo, hi = aabb(row)
        b = builder((lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, "Box" + mat, bevel)
        faces = (0, 2, 3, 4, 5) if row["name"] in ("Sidewalk", "Walk", "Step", "Landing", "Curb", "Threshold") else (0, 1, 2, 3, 4, 5)
        box(b, lo, hi, mat, faces=faces)
        count += 1
    for row in rows:
        if row["top"] == "Grounds" and row["name"] == "Road":
            lo, hi = aabb(row)
            b = builder(0, 0, "Road", None)
            step = 60
            x = lo[0]
            while x < hi[0] - 1e-6:
                x2 = min(hi[0], x + step)
                z = lo[2]
                while z < hi[2] - 1e-6:
                    z2 = min(hi[2], z + step)
                    box(b, (x, lo[1], z), (x2, hi[1], z2), "Asphalt", faces=(0,), bevel=False)
                    z = z2
                x = x2
            count += 1
    return count


def spire(rows):
    parts = [aabb(r) for r in rows if r["top"] == "Tower" and r["name"] == "Spire"]
    if not parts:
        return 0
    x0 = min(p[0][0] for p in parts)
    x1 = max(p[1][0] for p in parts)
    z0 = min(p[0][2] for p in parts)
    z1 = max(p[1][2] for p in parts)
    y0 = min(p[0][1] for p in parts)
    y1 = max(p[1][1] for p in parts)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
    b = builder(cx, cz, "Spire", None, 20)
    per = PERIOD["Spire"]
    eave, drop, kick = 0.9, 0.35, 1.8

    def ring(ex, ez, y):
        return [(cx - ex, y, cz - ez), (cx + ex, y, cz - ez), (cx + ex, y, cz + ez), (cx - ex, y, cz + ez)]

    base = ring(hx, hz, y0 - drop)
    lip_low = ring(hx + eave, hz + eave, y0 - drop)
    lip = ring(hx + eave, hz + eave, y0)
    mid = ring(hx * 0.88, hz * 0.88, y0 + kick)
    apex = (cx, y1, cz)
    for k in range(4):
        n = (k + 1) % 4
        edge = (lip[n][0] - lip[k][0], lip[n][2] - lip[k][2])
        out = (edge[1], 0, -edge[0])
        q = [lip_low[k], lip_low[n], lip[n], lip[k]]
        b.face(q, [(0, 0), (math.dist(q[0], q[1]) / per, 0), (math.dist(q[0], q[1]) / per, drop / per), (0, drop / per)], "Spire", outward=out, share=False)
        q = [base[k], base[n], lip_low[n], lip_low[k]]
        b.face(q, [(p[0] / per, p[2] / per) for p in q], "Spire", outward=(0, -1, 0), share=False)
        s1 = math.dist(lip[k], mid[k])
        q = [lip[k], lip[n], mid[n], mid[k]]
        w0, w1 = math.dist(lip[k], lip[n]), math.dist(mid[k], mid[n])
        inset = (w0 - w1) / 2
        b.face(q, [(0, 0), (w0 / per, 0), ((inset + w1) / per, s1 / per), (inset / per, s1 / per)], "Spire", outward=(out[0], 0.6, out[2]), share=False)
        s2 = math.dist(mid[k], apex)
        t = [mid[k], mid[n], apex]
        b.face(t, [(0, s1 / per), (w1 / per, s1 / per), (w1 / 2 / per, (s1 + s2) / per)], "Spire", outward=(out[0], 0.3, out[2]), share=False)
    return 1


def floors_and_roofs(rows):
    count = 0
    for row in rows:
        if row["top"] != "Shell" or row["name"] not in ("Floor", "Roof"):
            continue
        lo, hi = aabb(row)
        if row["name"] == "Floor":
            b = builder(0, 0, "Floor", None)
            long_x = (hi[0] - lo[0]) >= (hi[2] - lo[2])
            per = PERIOD["Floor"]
            ou, ov = rng.random(), rng.random()
            y = hi[1]
            pts = [(lo[0], y, lo[2]), (hi[0], y, lo[2]), (hi[0], y, hi[2]), (lo[0], y, hi[2])]
            uvs = [((p[0] / per + ou, p[2] / per + ov) if long_x else (p[2] / per + ou, p[0] / per + ov)) for p in pts]
            b.face(pts, uvs, "Floor", outward=(0, 1, 0))
        else:
            b = builder(0, 0, "Roof", None)
            box(b, lo, hi, "Roof", faces=(0, 1), bevel=False, mats={1: "Deck"})
        count += 1
    return count


def ceilings(rows):
    floors = [r for r in rows if r["top"] == "Shell" and r["name"] == "Floor"]
    ceil_rows = [r for r in rows if r["top"] == "Shell" and r["name"] == "Ceiling"]
    housings = []
    for r in rows:
        if r["name"] in ("Housing", "TrofferGap"):
            lo, hi = aabb(r)
            housings.append((lo, hi, r))
    wall_boxes = [aabb(r) for r in rows if (r["top"], r["name"]) in WALLS]
    ceil_y = min(aabb(r)[0][1] for r in ceil_rows)
    count = 0
    for fl in floors:
        flo, fhi = aabb(fl)
        rx0, rx1, rz0, rz1 = flo[0], fhi[0], flo[2], fhi[2]
        mine = []
        for r in ceil_rows:
            lo, hi = aabb(r)
            cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
            if rx0 < cx < rx1 and rz0 < cz < rz1:
                mine.append((lo, hi))
        if not mine:
            continue
        phase = None
        for lo, hi in mine:
            if abs(hi[0] - lo[0] - 30) < 0.05 and abs(hi[2] - lo[2] - 30) < 0.05:
                phase = (lo[0] % TILE, lo[2] % TILE)
                break
        blocked = []
        for lo, hi, r in housings:
            cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
            if not (rx0 < cx < rx1 and rz0 < cz < rz1):
                continue
            installed = abs((lo[1] + hi[1]) / 2 - ceil_y) < 0.8 and abs(r["rot"][4]) > 0.99
            if r["name"] == "TrofferGap" or installed:
                blocked.append((lo[0] - 0.06, hi[0] + 0.06, lo[2] - 0.06, hi[2] + 0.06, r["name"] == "Housing"))
                if phase is None:
                    phase = (round(lo[0] - 0.05, 2) % TILE, round(lo[2] - 0.05, 2) % TILE)
        if phase is None:
            phase = (rx0 % TILE, rz0 % TILE)
        xs = [rx0]
        k = math.ceil((rx0 - phase[0]) / TILE + 1e-6)
        while phase[0] + k * TILE < rx1 - 1e-6:
            xs.append(phase[0] + k * TILE)
            k += 1
        xs.append(rx1)
        zs = [rz0]
        k = math.ceil((rz0 - phase[1]) / TILE + 1e-6)
        while phase[1] + k * TILE < rz1 - 1e-6:
            zs.append(phase[1] + k * TILE)
            k += 1
        zs.append(rz1)
        nx, nz = len(xs) - 1, len(zs) - 1
        state = [[None] * nz for _ in range(nx)]
        for i in range(nx):
            mx = (xs[i] + xs[i + 1]) / 2
            for j in range(nz):
                mz = (zs[j] + zs[j + 1]) / 2
                covered = any(lo[0] < mx < hi[0] and lo[2] < mz < hi[2] for lo, hi in mine)
                if not covered:
                    continue
                trof = None
                for bx0, bx1, bz0, bz1, is_housing in blocked:
                    if bx0 < mx < bx1 and bz0 < mz < bz1:
                        trof = (bx0, bz0, is_housing)
                        break
                state[i][j] = ("T", trof) if trof else "tile"
        area = (rx1 - rx0) * (rz1 - rz0)
        leaks = [((rng.uniform(rx0, rx1), rng.uniform(rz0, rz1)), rng.uniform(5, 13)) for _ in range(max(1, int(area / 700)))]
        b = builder((rx0 + rx1) / 2, (rz0 + rz1) / 2, "Ceiling", None, 35)
        y = ceil_y
        flange, inset, chamfer, drop = 0.13, 0.1, 0.05, 0.05
        for i in range(nx):
            for j in range(nz):
                if state[i][j] != "tile":
                    continue
                roll = rng.random()
                if roll < 0.015:
                    state[i][j] = None
                    continue
                x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
                e0 = inset if i > 0 else 0.0
                e1 = inset if i < nx - 1 else 0.0
                f0 = inset if j > 0 else 0.0
                f1 = inset if j < nz - 1 else 0.0
                ox0, ox1, oz0, oz1 = x0 + e0, x1 - e1, z0 + f0, z1 - f1
                ix0, ix1, iz0, iz1 = ox0 + chamfer, ox1 - chamfer, oz0 + chamfer, oz1 - chamfer
                stained = any(math.dist(((x0 + x1) / 2, (z0 + z1) / 2), c) < rad for c, rad in leaks)
                if stained:
                    m = "CeilingStained"

                    def tuv(px, pz):
                        return ((px - phase[0]) / 30, (pz - phase[1]) / 30)
                else:
                    m = "Ceiling"
                    a, c = rng.randrange(6), rng.randrange(6)
                    turn = rng.randrange(4)
                    gx0 = xs[i] if i > 0 else phase[0] + math.floor((xs[i + 1] - phase[0]) / TILE - 1e-6) * TILE
                    gz0 = zs[j] if j > 0 else phase[1] + math.floor((zs[j + 1] - phase[1]) / TILE - 1e-6) * TILE

                    def tuv(px, pz, a=a, c=c, turn=turn, gx0=gx0, gz0=gz0):
                        s, t = (px - gx0) / TILE, (pz - gz0) / TILE
                        for _ in range(turn):
                            s, t = t, 1 - s
                        return ((a + s) / 6, (c + t) / 6)

                sag = None
                if roll > 0.965:
                    hinge = rng.randrange(4)
                    angle = math.radians(rng.uniform(4, 11))
                    sag = (hinge, angle)

                def lift(px, py, pz):
                    if sag is None:
                        return (px, py, pz)
                    hinge, angle = sag
                    if hinge == 0:
                        dist = px - x0
                    elif hinge == 1:
                        dist = x1 - px
                    elif hinge == 2:
                        dist = pz - z0
                    else:
                        dist = z1 - pz
                    return (px, py - dist * math.sin(angle), pz)

                yb = y - drop
                yt = y + 0.01
                inner = [lift(ix0, yb, iz0), lift(ix1, yb, iz0), lift(ix1, yb, iz1), lift(ix0, yb, iz1)]
                outer = [lift(ox0, yt, oz0), lift(ox1, yt, oz0), lift(ox1, yt, oz1), lift(ox0, yt, oz1)]
                b.face(inner, [tuv(p[0], p[2]) for p in inner], m, outward=(0, -1, 0), share=False)
                for k in range(4):
                    q = [outer[k], outer[(k + 1) % 4], inner[(k + 1) % 4], inner[k]]
                    b.face(q, [tuv(p[0], p[2]) for p in q], m, outward=(0, -1, 0), share=False)
                if sag:
                    top = [(p[0], p[1] + 0.2, p[2]) for p in outer]
                    for k in range(4):
                        q = [outer[k], outer[(k + 1) % 4], top[(k + 1) % 4], top[k]]
                        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
                        mx, mz = (q[0][0] + q[1][0]) / 2 - cx, (q[0][2] + q[1][2]) / 2 - cz
                        b.face(q, [tuv(p[0], p[2]) for p in q], m, outward=(mx, 0, mz), share=False)
                count += 1

        def solid(i, j):
            if i < 0 or j < 0 or i >= nx or j >= nz:
                return None
            return state[i][j]

        def bar(lo_pt, hi_pt):
            x0, z0 = lo_pt
            x1, z1 = hi_pt
            yb, yf, yw = y - 0.045, y + 0.012, y + 0.3
            box(b, (x0, yb, z0), (x1, yf, z1), "Grid", faces=(1, 2, 3, 4, 5), bevel=False)
            if abs(x1 - x0) > abs(z1 - z0):
                wz0, wz1 = (z0 + z1) / 2 - 0.025, (z0 + z1) / 2 + 0.025
                box(b, (x0, yf, wz0), (x1, yw, wz1), "Grid", faces=(4, 5), bevel=False)
            else:
                wx0, wx1 = (x0 + x1) / 2 - 0.025, (x0 + x1) / 2 + 0.025
                box(b, (wx0, yf, z0), (wx1, yw, z1), "Grid", faces=(2, 3), bevel=False)

        def needed(a, c):
            if a is None and c is None:
                return False
            if isinstance(a, tuple) and isinstance(c, tuple) and a == c:
                return False
            return True

        for i in range(1, nx):
            run = None
            for j in range(nz + 1):
                ok = j < nz and needed(solid(i - 1, j), solid(i, j))
                if ok and run is None:
                    run = j
                if not ok and run is not None:
                    bar((xs[i] - flange, zs[run]), (xs[i] + flange, zs[j]))
                    run = None
        for j in range(1, nz):
            run = None
            for i in range(nx + 1):
                ok = i < nx and needed(solid(i, j - 1), solid(i, j))
                if ok and run is None:
                    run = i
                if not ok and run is not None:
                    bar((xs[run], zs[j] - flange), (xs[i], zs[j] + flange))
                    run = None
        angle_w = 0.3
        for side in range(4):
            if side == 0:
                line, a0, a1, axis, inward = rz0, rx0, rx1, "x", 1
            elif side == 1:
                line, a0, a1, axis, inward = rz1, rx0, rx1, "x", -1
            elif side == 2:
                line, a0, a1, axis, inward = rx0, rz0, rz1, "z", 1
            else:
                line, a0, a1, axis, inward = rx1, rz0, rz1, "z", -1
            face = line + inward * 0.5
            t = a0
            run = None
            while t <= a1 + 1e-6:
                probe = (t, y - 0.6, line + inward * 0.25) if axis == "x" else (line + inward * 0.25, y - 0.6, t)
                ok = t < a1 - 0.25 and inside_any(probe, wall_boxes, 0.05)
                if ok and run is None:
                    run = t
                if not ok and run is not None:
                    seg_end = min(t, a1)
                    if axis == "x":
                        z0, z1 = sorted((face, face + inward * angle_w))
                        box(b, (run, y - 0.05, z0), (seg_end, y + 0.01, z1), "Grid", faces=(1, 2, 3, 4, 5), bevel=False)
                        z0, z1 = sorted((face, face + inward * 0.04))
                        box(b, (run, y - 0.05, z0), (seg_end, y + 0.3, z1), "Grid", faces=(4, 5), bevel=False)
                    else:
                        x0, x1 = sorted((face, face + inward * angle_w))
                        box(b, (x0, y - 0.05, run), (x1, y + 0.01, seg_end), "Grid", faces=(1, 2, 3, 4, 5), bevel=False)
                        x0, x1 = sorted((face, face + inward * 0.04))
                        box(b, (x0, y - 0.05, run), (x1, y + 0.3, seg_end), "Grid", faces=(2, 3), bevel=False)
                    run = None
                t += 0.5
    return count


def export(out_dir, manifest_path):
    by_cell = {}
    for (cell, kind, bevel), b in builders.items():
        obj = b.finish()
        if obj is not None:
            by_cell.setdefault(cell, []).append(obj)
    manifest = []
    for cell, objects in sorted(by_cell.items()):
        base = f"A{cell[0]}_{cell[1]}".replace("-", "m")
        manifest += eg.export_objects(out_dir, base, objects, 1.0)
    for item in manifest:
        item.pop("vertices", None)
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)
    return manifest


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    plan_path, out_dir, manifest_path = argv[0], argv[1], argv[2]
    rows = json.load(open(plan_path))
    eg.clear_scene()
    counts = {
        "walls": walls(rows),
        "sweeps": sweeps(rows),
        "boxes": boxes(rows),
        "floors": floors_and_roofs(rows),
        "tiles": ceilings(rows),
        "spire": spire(rows),
    }
    manifest = export(out_dir, manifest_path)
    total = sum(m["triangles"] for m in manifest)
    print("COUNTS", json.dumps(counts))
    print("MODULES", len(manifest), "TRIANGLES", total)
    for m in manifest:
        print("MOD", m["name"], m["material"], m["triangles"])


if __name__ == "__main__":
    main()
