import sys, json, os, collections
src = sys.argv[1]
out = sys.argv[2]
rows = []
for fn in sorted(os.listdir(src)):
    text = open(os.path.join(src, fn), encoding="utf-8").read()
    body = text.split("[==[\n", 1)[1].rsplit("\n]==]", 1)[0]
    for line in body.split("\n"):
        f = line.split("|")
        rows.append({
            "top": f[0], "parent": f[1], "name": f[2], "cls": f[3], "shape": f[4], "mat": f[5], "var": f[6],
            "color": [int(v) for v in f[7].split(",")], "transp": float(f[8]),
            "pos": [float(v) for v in f[9].split(",")], "rot": [float(v) for v in f[10].split(",")],
            "size": [float(v) for v in f[11].split(",")], "path": f[12], "attrs": f[13], "collide": f[14] == "true",
        })
json.dump(rows, open(out, "w"))
c = collections.Counter((r["top"].split("_")[0], r["name"], r["cls"], r["var"] or r["mat"]) for r in rows)
for k, v in sorted(c.items(), key=lambda kv: -kv[1]):
    print(v, *k)
