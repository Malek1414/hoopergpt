# Decodes world-atlas land-50m TopoJSON into SVG paths for the Cairo -> Aachen route piece.
import json, math
t = json.load(open("public/ne_50m_land.geojson"))
sx, sy = t["transform"]["scale"]; tx, ty = t["transform"]["translate"]
arcs = []
for a in t["arcs"]:
    x = y = 0; pts = []
    for dx, dy in a:
        x += dx; y += dy
        pts.append((x * sx + tx, y * sy + ty))
    arcs.append(pts)
def arc(i):
    return arcs[i] if i >= 0 else arcs[~i][::-1]
LON0, LON1, LAT0, LAT1 = -6, 44, 22, 60
W, H = 1200, 1000
def merc(lat): return math.log(math.tan(math.pi / 4 + math.radians(lat) / 2))
y0, y1 = merc(LAT1), merc(LAT0)
def proj(lon, lat):
    return ((lon - LON0) / (LON1 - LON0) * W, (y0 - merc(max(-80, min(80, lat)))) / (y0 - y1) * H)
paths = []
for geom in t["objects"]["land"]["geometries"]:
    polys = geom["arcs"] if geom["type"] == "MultiPolygon" else [geom["arcs"]]
    for poly in polys:
        for ring in poly:
            pts = []
            for i in ring:
                pts.extend(arc(i)[1:] if pts else arc(i))
            if not any(LON0 - 15 < lo < LON1 + 15 and LAT0 - 15 < la < LAT1 + 15 for lo, la in pts):
                continue
            xy = [proj(lo, la) for lo, la in pts]
            d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in xy) + "Z"
            paths.append(d)
cities = {"Cairo": (31.24, 30.04), "Aachen": (6.08, 50.78)}
out = {"w": W, "h": H, "paths": paths, "cities": {k: proj(*v) for k, v in cities.items()}}
json.dump(out, open("src/map.json", "w"))
print(len(paths), out["cities"])

# graticule every 5 degrees, for a cartographic ground
grat = []
for lon in range(-10, 50, 5):
    xy = [proj(lon, la) for la in range(LAT0 - 6, LAT1 + 7)]
    grat.append("M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in xy))
for lat in range(LAT0 - 5, LAT1 + 6, 5):
    xy = [proj(lo, lat) for lo in range(LON0 - 10, LON1 + 11)]
    grat.append("M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in xy))
out["grat"] = grat
json.dump(out, open("src/map.json", "w"))
print("graticule", len(grat))
