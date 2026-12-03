#!/usr/bin/env python3
"""Скачивает CC0-текстуры с ambientCG (https://ambientcg.com) в res://textures/.
Запускается в GitHub Actions перед экспортом. Если что-то не скачалось — игра
просто использует процедурные шейдеры вместо этой текстуры."""
import io, json, os, urllib.parse, urllib.request, zipfile

UA = {"User-Agent": "Mozilla/5.0 (burger-vr texture fetcher)"}
OUT = "textures"
# имя в игре: (поисковый запрос ambientCG, какой по популярности результат взять)
SPECS = {
    "tile": ("Tiles", 0),
    "floor": ("Tiles", 6),
    "plaster": ("PaintedPlaster", 0),
    "wood": ("Planks", 0),
    "metal": ("Metal", 0),
    "snow": ("Snow", 0),
    "asphalt": ("Asphalt", 0),
}


def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


os.makedirs(OUT, exist_ok=True)
credits = []
for name, (q, idx) in SPECS.items():
    try:
        api = "https://ambientcg.com/api/v2/full_json?" + urllib.parse.urlencode(
            {"q": q, "type": "Material", "sort": "Popular", "limit": idx + 1})
        assets = json.loads(get(api)).get("foundAssets", [])
        if not assets:
            raise RuntimeError("ничего не найдено")
        asset = assets[min(idx, len(assets) - 1)]["assetId"]
        data = get("https://ambientcg.com/get?file=%s_1K-JPG.zip" % asset)
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            color = [n for n in z.namelist() if n.endswith("_Color.jpg")][0]
            with open(os.path.join(OUT, name + ".jpg"), "wb") as f:
                f.write(z.read(color))
        credits.append("%s = %s (CC0, ambientCG.com)" % (name, asset))
        print("OK", name, asset)
    except Exception as e:  # noqa
        print("SKIP", name, e)
with open(os.path.join(OUT, "CREDITS.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(credits) + "\n")
  
