#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Проверка моделей «Пепельного кольца» по брифу art_src/brief.md.

Только стандартная библиотека: подойдёт любой Python 3.8+ (в том числе из Blender).
Читает .glb напрямую, Godot и Blender не нужны, файлы проекта не меняет.

  python tools/check_models.py                      # проверить assets/models по контракту
  python tools/check_models.py --only scout,drone   # только выбранные модели
  python tools/check_models.py --report art_src/check_after.json
  python tools/check_models.py --strict             # незакрытые цели тоже дают код возврата 1
  python tools/check_models.py --write-baseline     # ТОЛЬКО арт-директор: переснять эталон

Статусы: FAIL — нарушен контракт (игра может сломаться), исправлять обязательно;
         TODO — цель брифа ещё не достигнута (бюджет, стиль); OK — замечаний нет.
Оси везде как в Godot/glTF: Y вверх, нос техники и фасад здания смотрят в +Z.
"""
import argparse
import colorsys
import glob
import json
import math
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(ROOT, "assets", "models")
BASELINE = os.path.join(ROOT, "art_src", "contract_baseline.json")
SIZE_GROWTH = 1.5          # предел роста суммарного размера assets/models/*.glb
RESERVED = {"Barrel", "Beacon", "Model", "ContactShadow", "PickShape", "Selected", "Head", "Cargo"}

# класс -> (треугольников не больше, поверхностей не больше, мешей-узлов не больше)
BUDGET = {
    "infantry": (3600, 5, 1), "vehicle": (3600, 5, 1), "harvester": (3600, 7, 2),
    "turret_base": (900, 3, 1), "turret_head": (700, 4, 1),
    "building_s": (4200, 6, 1), "building_l": (5500, 6, 1),
    "landmark": (None, 1, 1), "prop": (None, None, 1), "skyline": (None, None, 1),
}
TRIS_OVERRIDE = {"center_kremlin": 13000, "center_vysotka": 14200, "center_basil": 9200, "center_gum": 7000,
                 "center_mausoleum": 2400, "moscow_metro": 1800, "moscow_taxi": 1200, "moscow_electrobus": 1600,
                 "lithium_node": 900}
SURF_OVERRIDE = {"moscow_metro": 7, "moscow_taxi": 5, "moscow_electrobus": 6, "lithium_node": 6}
# Доля тёмного (яркость sRGB < 0,30). Раунд 2, решение пользователя от 26.11: шины и гусеницы снова тёмные
# (резина #2A2F31, тёмный металл #2F3A3E), поэтому у колёсной и гусеничной техники предел поднят с 25 до 35 %.
DARK_LIMIT = 0.25
DARK_LIMIT_CLASS = {"vehicle": 0.35, "harvester": 0.35}
# Танки: катки и ленты — самые плотные по вершинам детали; с тёмными траками и кожухами в цвете фракции
# замер t8 даёт 42,7 % (neuro_tank) и 42,9 % (craft_tank), поэтому им отдельный предел 45 %.
DARK_LIMIT_NAME = {"scout": 0.35, "neuro_tank": 0.45, "craft_tank": 0.45}   # scout: колёса самоката тоже резина
OWNER = {"units": "modeler-units", "world": "modeler-world", "none": "не трогаем"}
# имя -> (класс, фракция или None, владелец, половина участка по X и Z в метрах или None)
CATALOG = {}
for n in ("scout", "drone", "streamer"): CATALOG[n] = ("infantry", 0, "units", None)
for n in ("survivor", "barista", "engineer"): CATALOG[n] = ("infantry", 1, "units", None)
for n in ("cyber_buggy", "neuro_tank"): CATALOG[n] = ("vehicle", 0, "units", None)
for n in ("office_apc", "craft_tank"): CATALOG[n] = ("vehicle", 1, "units", None)
for f in (0, 1):
    CATALOG["harvester_%d" % f] = ("harvester", f, "units", None)
    CATALOG["turret_base_%d" % f] = ("turret_base", f, "units", (1.0, 1.0))
    CATALOG["turret_head_%d" % f] = ("turret_head", f, "units", (1.0, 1.0))
    CATALOG["yard_%d" % f] = ("building_l", f, "world", (3.0, 3.0))
    CATALOG["factory_%d" % f] = ("building_l", f, "world", (3.0, 3.0))
    CATALOG["refinery_%d" % f] = ("building_l", f, "world", (3.0, 2.0))
    CATALOG["generator_%d" % f] = ("building_s", f, "world", (2.0, 2.0))
    CATALOG["barracks_%d" % f] = ("building_s", f, "world", (2.0, 2.0))
for n, half in (("kremlin", (6.0, 7.0)), ("basil", (3.0, 3.0)), ("gum", (2.0, 7.0)), ("mausoleum", (1.0, 3.0)), ("vysotka", (5.0, 3.0))):
    CATALOG["center_" + n] = ("landmark", None, "world", half)
for n in ("moscow_metro", "moscow_taxi", "moscow_electrobus", "lithium_node"): CATALOG[n] = ("prop", None, "world", None)
for n in ("moscow_church", "moscow_kremlin_ruin", "moscow_vysotka"): CATALOG[n] = ("skyline", None, "none", None)
SINGLE_MESH = {"moscow_metro", "moscow_taxi", "moscow_electrobus", "lithium_node", "moscow_church",
               "moscow_kremlin_ruin", "moscow_vysotka"}   # district_art.gd берёт meshes[0].mesh БЕЗ трансформа узла,
                                                          # поэтому у них сверяются границы самого меша (от origin объекта)

COMPONENT = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load_glb(path):
    data = open(path, "rb").read()
    magic, _version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError("не GLB")
    json_len, _ = struct.unpack_from("<I4s", data, 12)
    doc = json.loads(data[20:20 + json_len])
    blob = data[20 + json_len + 8:] if len(data) > 20 + json_len + 8 else b""
    return doc, blob, len(data)


def read_accessor(doc, blob, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    fmt, size = COMPONENT[acc["componentType"]]
    width = WIDTH[acc["type"]]
    stride = view.get("byteStride") or size * width
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    scale = 1.0
    if acc.get("normalized"):
        scale = {5121: 255.0, 5123: 65535.0, 5120: 127.0, 5122: 32767.0}.get(acc["componentType"], 1.0)
    rows = []
    unpack = struct.Struct("<%d%s" % (width, fmt)).unpack_from
    for i in range(acc["count"]):
        row = unpack(blob, start + i * stride)
        rows.append(tuple(v / scale for v in row) if scale != 1.0 else row)
    return rows


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def node_matrix(node):
    if "matrix" in node:
        m = node["matrix"]
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    tx, ty, tz = node.get("translation", (0, 0, 0))
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    sx, sy, sz = node.get("scale", (1, 1, 1))
    rot = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
           [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
           [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[rot[0][0] * sx, rot[0][1] * sy, rot[0][2] * sz, tx],
            [rot[1][0] * sx, rot[1][1] * sy, rot[1][2] * sz, ty],
            [rot[2][0] * sx, rot[2][1] * sy, rot[2][2] * sz, tz],
            [0, 0, 0, 1]]


def is_identity(node):
    m = node_matrix(node)
    return all(abs(m[i][j] - (1.0 if i == j else 0.0)) < 1e-4 for i in range(4) for j in range(4))


def to_srgb(c):
    c = max(0.0, min(1.0, c))
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def classify(rgb_linear):
    """Возвращает (тёмный, тон Синдиката, тон Ордена, чужой-строго Синдиката, чужой-строго Ордена)."""
    lum = to_srgb(0.2126 * rgb_linear[0] + 0.7152 * rgb_linear[1] + 0.0722 * rgb_linear[2])
    h, s, v = colorsys.rgb_to_hsv(*(to_srgb(c) for c in rgb_linear[:3]))
    hue = h * 360.0
    syn = 140.0 <= hue <= 200.0 and s >= 0.30 and v >= 0.30
    order = 8.0 <= hue <= 50.0 and s >= 0.30 and v >= 0.35
    return lum < 0.30, syn, order, syn and s >= 0.30, order and s >= 0.45


def png_size(blob, doc, image):
    if "bufferView" not in image:
        return None
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    if blob[start:start + 8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack_from(">II", blob, start + 16)
    return None


def measure(path):
    doc, blob, size = load_glb(path)
    nodes = doc.get("nodes", [])
    info = {"bytes": size, "nodes": len(nodes), "mesh_nodes": 0, "surfaces": 0, "triangles": 0, "vertices": 0,
            "materials": sorted({m.get("name", "?") for m in doc.get("materials", [])}),
            "double_sided": sum(1 for m in doc.get("materials", []) if m.get("doubleSided")),
            "node_names": [n.get("name", "") for n in nodes], "has_color": False, "has_uv": False,
            "animations": len(doc.get("animations", [])), "skins": len(doc.get("skins", [])),
            "images": [], "bad_scale": [], "cargo": None, "surface_names": []}
    for image in doc.get("images", []):
        info["images"].append(png_size(blob, doc, image))
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    local_lo = [math.inf] * 3
    local_hi = [-math.inf] * 3
    weights = {"all": 0, "dark": 0, "syn": 0, "ord": 0, "syn_strict": 0, "ord_strict": 0, "textured": 0}
    color_cache = {}
    scene = doc["scenes"][doc.get("scene", 0)]
    stack = [(i, [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], None) for i in scene["nodes"]]
    while stack:
        index, parent, parent_name = stack.pop()
        node = nodes[index]
        world = mat_mul(parent, node_matrix(node))
        det = (world[0][0] * (world[1][1] * world[2][2] - world[1][2] * world[2][1])
               - world[0][1] * (world[1][0] * world[2][2] - world[1][2] * world[2][0])
               + world[0][2] * (world[1][0] * world[2][1] - world[1][1] * world[2][0]))
        if det <= 0:
            info["bad_scale"].append(node.get("name", "?"))
        if node.get("name") == "Cargo" and "mesh" not in node:
            kids = [nodes[c] for c in node.get("children", [])]
            info["cargo"] = {"translation": [round(world[i][3], 4) for i in range(3)],
                             "mesh_children": sum(1 for k in kids if "mesh" in k)}
        for child in node.get("children", []):
            stack.append((child, world, node.get("name")))
        if "mesh" not in node:
            continue
        info["mesh_nodes"] += 1
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            info["surfaces"] += 1
            attrs = prim["attributes"]
            pos = doc["accessors"][attrs["POSITION"]]
            count = pos["count"]
            info["vertices"] += count
            info["triangles"] += (doc["accessors"][prim["indices"]]["count"] if "indices" in prim else count) // 3
            for axis in range(3):
                local_lo[axis] = min(local_lo[axis], pos["min"][axis])
                local_hi[axis] = max(local_hi[axis], pos["max"][axis])
            for corner in range(8):
                p = [(pos["max"] if corner >> axis & 1 else pos["min"])[axis] for axis in range(3)]
                for axis in range(3):
                    value = sum(world[axis][k] * p[k] for k in range(3)) + world[axis][3]
                    lo[axis] = min(lo[axis], value)
                    hi[axis] = max(hi[axis], value)
            material = doc["materials"][prim["material"]] if "material" in prim else {}
            info["surface_names"].append(material.get("name", "?"))
            pbr = material.get("pbrMetallicRoughness", {})
            base = pbr.get("baseColorFactor", [1, 1, 1, 1])
            if "TEXCOORD_0" in attrs:
                info["has_uv"] = True
            weights["all"] += count
            if "baseColorTexture" in pbr:
                weights["textured"] += count
                if "COLOR_0" in attrs: info["has_color"] = True
                continue
            if "COLOR_0" in attrs:
                info["has_color"] = True
                if attrs["COLOR_0"] not in color_cache:
                    color_cache[attrs["COLOR_0"]] = read_accessor(doc, blob, attrs["COLOR_0"])
                colors = [(c[0] * base[0], c[1] * base[1], c[2] * base[2]) for c in color_cache[attrs["COLOR_0"]]]
            else:
                colors = None
            if colors is None:
                flags = classify(base)
                for key, flag in zip(("dark", "syn", "ord", "syn_strict", "ord_strict"), flags):
                    if flag: weights[key] += count
            else:
                for color in colors:
                    flags = classify(color)
                    for key, flag in zip(("dark", "syn", "ord", "syn_strict", "ord_strict"), flags):
                        if flag: weights[key] += 1
    info["aabb_min"] = [round(v, 4) for v in lo]
    info["aabb_max"] = [round(v, 4) for v in hi]
    info["mesh_min"] = [round(v, 4) for v in local_lo]
    info["mesh_max"] = [round(v, 4) for v in local_hi]
    flat = max(1, weights["all"] - weights["textured"])
    info["share"] = {k: round(weights[k] / flat, 4) for k in ("dark", "syn", "ord", "syn_strict", "ord_strict")}
    info["share"]["textured"] = round(weights["textured"] / max(1, weights["all"]), 4)
    return info


def check(name, info, base, problems, todo):
    klass, faction, _owner, half = CATALOG[name]
    tris_cap, surf_cap, mesh_cap = BUDGET[klass]
    tris_cap = TRIS_OVERRIDE.get(name, tris_cap if tris_cap is not None else base["triangles"])
    surf_cap = SURF_OVERRIDE.get(name, surf_cap if surf_cap is not None else base["surfaces"])
    # --- контракт
    single = name in SINGLE_MESH
    low_key, high_key = ("mesh_min", "mesh_max") if single else ("aabb_min", "aabb_max")
    if single and info["mesh_nodes"] != 1:
        problems.append("нужен ровно один меш-узел (district_art.gd берёт meshes[0]), сейчас %d" % info["mesh_nodes"])
    if not single and abs(info["aabb_min"][1]) > 0.03:
        problems.append("низ модели на высоте %.3f м, должен стоять на нуле (±0.03)" % info["aabb_min"][1])
    for axis, label in enumerate("XYZ"):
        extent = base[high_key][axis] - base[low_key][axis]
        tolerance = max(0.06, extent * (0.05 if klass == "landmark" else 0.10))
        if klass in ("turret_base", "turret_head") and axis == 1:
            tolerance = 0.01
        for side, key in (("мин", low_key), ("макс", high_key)):
            if axis == 1 and key == "aabb_min":
                continue
            if single and axis == 1 and key == "mesh_min":
                tolerance = 0.03   # origin объекта: на эту высоту рассчитаны сдвиги в district_art.gd
            delta = info[key][axis] - base[key][axis]
            if abs(delta) > tolerance + 1e-6:
                problems.append("габарит %s.%s = %.3f, эталон %.3f, допуск ±%.3f" % (label, side, info[key][axis], base[key][axis], tolerance))
    if half is not None:
        for axis, label in ((0, "X"), (2, "Z")):
            limit = half[0 if axis == 0 else 1]
            if info["aabb_min"][axis] < -limit - 1e-4 or info["aabb_max"][axis] > limit + 1e-4:
                problems.append("выходит за участок по %s: %.3f…%.3f при пределе ±%.2f" % (label, info["aabb_min"][axis], info["aabb_max"][axis], limit))
    reserved = sorted(set(info["node_names"]) & RESERVED)
    if klass == "harvester":
        reserved = [r for r in reserved if r != "Cargo"]
        cargo = info["cargo"]
        if cargo is None:
            problems.append("нет пустого узла Cargo (на него опирается base_world.gd)")
        else:
            if cargo["mesh_children"] < 1:
                problems.append("у узла Cargo нет дочерних мешей — груз не будет виден")
            want = base.get("cargo", {}).get("translation")
            if want and max(abs(a - b) for a, b in zip(cargo["translation"], want)) > 0.05:
                problems.append("узел Cargo сдвинут: %s, эталон %s (допуск 0.05)" % (cargo["translation"], want))
    if klass == "infantry":
        reserved = [r for r in reserved if r != "Head"]   # у пехоты имя Head безопасно, у зданий — нет
    if reserved:
        problems.append("зарезервированные имена узлов: %s" % ", ".join(reserved))
    if name == "moscow_metro" and "MetroRed" not in info["surface_names"]:
        problems.append("нет поверхности с материалом MetroRed (её снимает district_art.gd)")
    if info["bad_scale"]:
        problems.append("отрицательный или нулевой масштаб у узлов: %s" % ", ".join(info["bad_scale"][:4]))
    if info["animations"] or info["skins"]:
        problems.append("в файле анимации/скелеты (%d/%d) — контракт их не допускает" % (info["animations"], info["skins"]))
    for image in info["images"]:
        if image and (image[0] > 256 or image[1] > 256):
            problems.append("текстура %dx%d больше 256x256" % image)
    if len(info["images"]) > 1:
        problems.append("больше одной текстуры в файле (%d)" % len(info["images"]))
    if info["bytes"] > base["bytes"] * 2.0:
        problems.append("файл вырос более чем вдвое: %d Б при эталоне %d Б" % (info["bytes"], base["bytes"]))
    # --- цели
    if klass == "skyline":
        return
    if info["triangles"] > tris_cap: todo.append("треугольников %d > %d" % (info["triangles"], tris_cap))
    if info["surfaces"] > surf_cap: todo.append("поверхностей %d > %d" % (info["surfaces"], surf_cap))
    if info["mesh_nodes"] > mesh_cap: todo.append("меш-узлов %d > %d" % (info["mesh_nodes"], mesh_cap))
    if info["double_sided"]: todo.append("двусторонних материалов %d (нужно 0)" % info["double_sided"])
    if not info["has_color"]: todo.append("нет вершинных цветов COLOR_0 (запечённое затенение)")
    if faction is not None:
        share = info["share"]
        own = share["syn"] if faction == 0 else share["ord"]
        foreign = share["ord_strict"] if faction == 0 else share["syn_strict"]
        if own < 0.30: todo.append("цвет своей фракции %.0f%% < 30%%" % (own * 100))
        if foreign > 0.03: todo.append("тона чужой фракции %.0f%% > 3%%" % (foreign * 100))
        dark_cap = DARK_LIMIT_NAME.get(name, DARK_LIMIT_CLASS.get(klass, DARK_LIMIT))
        if share["dark"] > dark_cap:
            todo.append("тёмного (<0.30) %.0f%% > %.0f%%" % (share["dark"] * 100, dark_cap * 100))


def main():
    parser = argparse.ArgumentParser(description="Проверка .glb по контракту и бюджетам брифа")
    parser.add_argument("--models", default=MODELS)
    parser.add_argument("--baseline", default=BASELINE)
    parser.add_argument("--only", default="")
    parser.add_argument("--report", default="")
    parser.add_argument("--strict", action="store_true")
    parser.add_argument("--write-baseline", action="store_true")
    args = parser.parse_args()
    found = {os.path.splitext(os.path.basename(p))[0]: p for p in sorted(glob.glob(os.path.join(args.models, "*.glb")))}
    measured = {}
    broken = {}
    for name, path in found.items():
        try:
            measured[name] = measure(path)
        except Exception as error:   # повреждённый файл — это тоже результат проверки
            broken[name] = str(error)
    if args.write_baseline:
        payload = {name: {k: info[k] for k in ("bytes", "triangles", "vertices", "surfaces", "mesh_nodes", "aabb_min", "aabb_max", "mesh_min", "mesh_max", "cargo")}
                   for name, info in measured.items()}
        with open(args.baseline, "w", encoding="utf-8") as handle:
            json.dump({"note": "Эталон контракта: состояние assets/models до доработки. Не редактировать вручную.",
                       "total_bytes": sum(i["bytes"] for i in measured.values()), "models": payload}, handle, ensure_ascii=False, indent=1)
        print("эталон записан: %s (%d моделей, %d Б)" % (args.baseline, len(payload), sum(i["bytes"] for i in measured.values())))
        return 0
    baseline = json.load(open(args.baseline, encoding="utf-8"))
    only = {s.strip() for s in args.only.split(",") if s.strip()}
    fails = 0
    todos = 0
    rows = {}
    for name in sorted(CATALOG):
        if only and name not in only:
            continue
        problems, todo = [], []
        if name in broken:
            problems.append("файл не читается: " + broken[name])
        elif name not in measured:
            problems.append("файл отсутствует: %s.glb" % name)
        else:
            check(name, measured[name], baseline["models"][name], problems, todo)
        status = "FAIL" if problems else ("TODO" if todo else "OK")
        fails += bool(problems)
        todos += bool(todo)
        info = measured.get(name, {})
        print("%-4s %-20s %-13s тр=%-6s пов=%-3s меш=%-3s Б=%-8s %s" % (
            status, name, OWNER[CATALOG[name][2]], info.get("triangles", "-"), info.get("surfaces", "-"),
            info.get("mesh_nodes", "-"), info.get("bytes", "-"), "; ".join(problems + todo)))
        rows[name] = {"status": status, "owner": OWNER[CATALOG[name][2]], "contract": problems, "targets": todo, "measured": info}
    extra = sorted(set(found) - set(CATALOG))
    if extra and not only:
        fails += 1
        print("FAIL лишние файлы в assets/models: %s" % ", ".join(extra))
    total = sum(i["bytes"] for i in measured.values())
    limit = int(baseline["total_bytes"] * SIZE_GROWTH)
    over = total > limit
    if not only:
        fails += over
        print("%-4s суммарный размер .glb: %d Б, эталон %d Б, предел %d Б (x%.2f от эталона)" % (
            "FAIL" if over else "OK", total, baseline["total_bytes"], limit, total / baseline["total_bytes"]))
        print("     всего: треугольников %d, поверхностей %d, меш-узлов %d" % (
            sum(i["triangles"] for i in measured.values()), sum(i["surfaces"] for i in measured.values()),
            sum(i["mesh_nodes"] for i in measured.values())))
    print("ИТОГ: FAIL %d, TODO %d, проверено %d" % (fails, todos, len(rows)))
    if args.report:
        with open(args.report, "w", encoding="utf-8") as handle:
            json.dump({"fails": fails, "todos": todos, "total_bytes": total, "limit_bytes": limit, "models": rows}, handle, ensure_ascii=False, indent=1)
    return 1 if fails or (args.strict and todos) else 0


if __name__ == "__main__":
    sys.exit(main())
