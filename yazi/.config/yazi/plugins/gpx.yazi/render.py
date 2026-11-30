import math
import os
import subprocess
import sys
import tempfile
import urllib.request
import xml.etree.ElementTree as ET

TILE_URL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
USER_AGENT = "yazi-gpx-preview/1.0"
TILE = 256
MAX_POINTS = 2000


def read_points(path):
    points = []
    for el in ET.parse(path).iter():
        if el.tag.rsplit("}", 1)[-1] in ("trkpt", "rtept", "wpt"):
            points.append((float(el.get("lat")), float(el.get("lon"))))
    return points


def to_pixels(lat, lon, zoom):
    size = TILE * 2**zoom
    lat = math.radians(lat)
    x = (lon + 180) / 360 * size
    y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * size
    return x, y


def fetch_tile(folder, z, x, y):
    path = os.path.join(folder, f"{z}-{x}-{y}.png")
    if not os.path.exists(path):
        request = urllib.request.Request(TILE_URL.format(z=z, x=x, y=y), headers={"User-Agent": USER_AGENT})
        with urllib.request.urlopen(request, timeout=5) as response:
            data = response.read()
        with open(path + ".part", "wb") as f:
            f.write(data)
        os.replace(path + ".part", path)
    return path


def main():
    gpx, cache, width, height = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
    points = read_points(gpx)
    if not points:
        sys.exit("no track points in the file")

    for zoom in range(17, -1, -1):
        xs, ys = zip(*(to_pixels(lat, lon, zoom) for lat, lon in points))
        if max(xs) - min(xs) <= 0.85 * width and max(ys) - min(ys) <= 0.85 * height:
            break
    left = (min(xs) + max(xs)) / 2 - width / 2
    top = (min(ys) + max(ys)) / 2 - height / 2

    folder = os.path.join(os.path.dirname(cache), "gpx-tiles")
    os.makedirs(folder, exist_ok=True)
    count = 2**zoom
    tiles = []
    try:
        for ty in range(max(0, math.floor(top / TILE)), min(count, math.floor((top + height - 1) / TILE) + 1)):
            for tx in range(math.floor(left / TILE), math.floor((left + width - 1) / TILE) + 1):
                path = fetch_tile(folder, zoom, tx % count, ty)
                tiles += [path, "-geometry", f"{round(tx * TILE - left):+d}{round(ty * TILE - top):+d}", "-composite"]
        attribution = ["-gravity", "SouthEast", "-font", "/System/Library/Fonts/Helvetica.ttc", "-pointsize", "11",
                       "-fill", "#333", "-undercolor", "#ffffffb0", "-annotate", "+2+2", "© OpenStreetMap contributors"]
    except OSError:
        tiles, attribution = [], []
        open(cache + ".nomap", "w").close()

    step = max(1, len(points) // MAX_POINTS)
    line = [(x - left, y - top) for x, y in zip(xs, ys)]
    line = line[::step] + [line[-1]]
    (sx, sy), (ex, ey) = line[0], line[-1]
    mvg = (
        "fill none stroke '#A020F0' stroke-width 3 stroke-linecap round stroke-linejoin round\n"
        "polyline " + " ".join(f"{x:.1f},{y:.1f}" for x, y in line) + "\n"
        f"stroke white stroke-width 2 fill green circle {sx:.1f},{sy:.1f} {sx + 6:.1f},{sy:.1f}\n"
        f"fill black circle {ex:.1f},{ey:.1f} {ex + 6:.1f},{ey:.1f}\n"
    )
    with tempfile.NamedTemporaryFile("w", suffix=".mvg") as f:
        f.write(mvg)
        f.flush()
        subprocess.run(["magick", "-size", f"{width}x{height}", "xc:#f2efe9", *tiles, "-draw", f"@{f.name}",
                        *attribution, f"PNG:{cache}"], check=True)


main()
