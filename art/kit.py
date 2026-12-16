"""Small linked, flat-shaded meshes. Coordinates are decimetres with Z up.
No asset libraries, input geometry or external images are needed.
"""

import random
from math import cos, pi, sin

import bpy
from mathutils import Vector

PALETTE = {
    "ink": "122433",
    "black": "0a1422",
    "shadow": "233747",
    "hull": "345262",
    "tin": "64828a",
    "slate": "3c5365",
    "edge": "74959d",
    "stone": "849691",
    "plaster": "e1c599",
    "white": "fff0c9",
    "chalk": "eaf0d4",
    "brick": "a65537",
    "rust": "ce6735",
    "copper": "e38345",
    "orange": "f99a3d",
    "red": "dd4029",
    "wine": "892e31",
    "saffron": "ffc553",
    "amber": "ffce74",
    "mint": "67ffcc",
    "glass": "2e7884",
    "pine": "194947",
    "fir": "245f51",
    "spruce": "367462",
    "leaf": "85a958",
    "wood": "6a4534",
    "bark": "473e3b",
    "moss": "7a935d",
    "foam": "afdcdc",
    "ice": "d9f4f4",
    "hostile": "f72d36",
    "brass": "ce924a",
    "violet": "544d6a",
    "plum": "382d49",
    "ember": "ff8d2a",
    "light": "ffe095",
    "signal": "78ffde",
    "laser": "ff2217",
    "ocean": "125974",
}
EMIT = {"ember": 2.8, "light": 3.4, "signal": 3.8, "laser": 4.5, "ice": 0.13}
MATS, MESHES = {}, {}
S = 0.10
TAU = 2 * pi


def colour(name):
    c = PALETTE.get(name, name).strip("#")

    def srgb(v):
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return tuple(srgb(int(c[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (1.0,)


def material(name):
    if name in MATS:
        return MATS[name]
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = colour(name)
    mat.use_nodes = True
    p = mat.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = colour(name)
    p.inputs["Roughness"].default_value = 0.84
    p.inputs["Specular IOR Level"].default_value = 0.19
    if name in EMIT:
        p.inputs["Emission Color"].default_value = colour(name)
        p.inputs["Emission Strength"].default_value = EMIT[name]
    MATS[name] = mat
    return mat


class Geo:
    def __init__(self):
        self.v = []
        self.f = []
        self.m = []

    def add(self, verts, faces, mat):
        n = len(self.v)
        self.v.extend(verts)
        self.f.extend(tuple(n + i for i in f) for f in faces)
        if isinstance(mat, list):
            self.m.extend(mat)
        else:
            self.m.extend([mat] * len(faces))
        return self

    def face(self, verts, mat):
        return self.add(verts, [range(len(verts))], mat)

    def box(self, x, y, z, w, d, h, mat, a=0):
        v = [
            (
                x + i * w * 0.5 * cos(a) - j * d * 0.5 * sin(a),
                y + i * w * 0.5 * sin(a) + j * d * 0.5 * cos(a),
                z + k * h * 0.5,
            )
            for k in [-1, 1]
            for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ]
        return self.add(
            v, [(0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], mat
        )

    def tube(self, start, end, r, mat, r2=None, n=7, phase=0):
        if r2 is None:
            r2 = r
        v = (Vector(end) - Vector(start)).normalized()
        if v.length < 0.1:
            return self
        u = Vector((1, 0, 0)) if abs(v.z) > 0.999 else v.cross(Vector((0, 0, 1))).normalized()
        k = v.cross(u)
        ang = [i * TAU / n + phase for i in range(n)]
        vs = [
            tuple(Vector(s) + r0 * (u * cos(a) + k * sin(a)))
            for s, r0 in [(start, r), (end, r2)]
            for a in ang
        ]
        fs = [list(reversed(range(n))), tuple(range(n, 2 * n))]
        fs += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        return self.add(vs, fs, mat)

    def cyl(self, x, y, z, r, h, mat, r2=None, n=10, phase=0):
        return self.tube((x, y, z), (x, y, z + h), r, mat, r2, n, phase)

    def ring(self, x, y, z, r, th, mat, n=16):
        for i in range(n):
            a, b = i * TAU / n, (i + 1) * TAU / n
            self.tube((x + r * cos(a), y + r * sin(a), z), (x + r * cos(b), y + r * sin(b), z), th, mat, n=5)
        return self

    def rock(self, x, y, z, w, d, h, mat, seed=1, n=7):
        rng = random.Random(seed)
        angles = [TAU * (i + rng.uniform(-0.24, 0.24)) / n for i in range(n)]
        vs = []
        for a, r in [(0, 0.83), (0.48, 1), (0.86, 0.55)]:
            for b in angles:
                s = rng.uniform(0.82, 1.15) * r
                vs.append(
                    (
                        x + w * (s * cos(b + a * 0.38) + 0.12 * a),
                        y + d * s * sin(b + a * 0.38),
                        z + h * (a + rng.uniform(-0.12, 0.10)),
                    )
                )
        vs.append((x + w * 0.14, y + d * 0.12, z + h))
        fs = [list(reversed(range(n)))]
        for row in (0, 1):
            for i in range(n):
                j = row * n + i
                k = row * n + (i + 1) % n
                fs.extend([(j, k, k + n), (j, k + n, j + n)])
        fs.extend([(i + 2 * n, (i + 1) % n + 2 * n, 3 * n) for i in range(n)])
        return self.add(vs, fs, mat)

    def join(self, g, x=0, y=0, z=0, a=0, s=1):
        return self.add(
            [
                (x + s * (u * cos(a) - v * sin(a)), y + s * (v * cos(a) + u * sin(a)), z + s * w)
                for u, v, w in g.v
            ],
            g.f,
            g.m,
        )

    def mesh(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(q * S for q in p) for p in self.v], [], self.f)
        idx = {}
        for m in dict.fromkeys(self.m):
            idx[m] = len(idx)
            mesh.materials.append(material(m))
        mesh.polygons.foreach_set("material_index", [idx[m] for m in self.m])
        mesh.update()
        return mesh


def obj(name, mesh, x=0, y=0, z=0, a=0, s=1, parent=None):
    if isinstance(mesh, Geo):
        mesh = mesh.mesh(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = (x * S, y * S, z * S)
    o.rotation_euler.z = a
    o.scale = (s, s, s) if isinstance(s, (float, int)) else s
    return o


def cottage(w=32, d=21, h=17, wall="plaster", roof="slate", units=2, seed=2):
    rng = random.Random(seed)
    g = Geo()
    g.box(0, 0, h / 2 - 2, w, d, h + 4, wall)
    g.box(0, 0, 0.6, w + 1, d + 1, 2, "shadow")
    top = h + d * 0.38
    for j in (-1, 1):
        g.face([(j * w / 2, -d / 2, h), (j * w / 2, d / 2, h), (j * w / 2, 0, top)], wall)
        g.face(
            [
                (-w / 2 - 1, 0, top + 0.5),
                (w / 2 + 1, 0, top + 0.5),
                (w / 2 + 1, j * (d / 2 + 1.6), h - 0.4),
                (-w / 2 - 1, j * (d / 2 + 1.6), h - 0.4),
            ],
            roof,
        )
        g.box(0, j * (d / 2 + 1.4), h - 0.8, w + 2.6, 1, 1.3, "ink")
    g.box(0, 0, top + 0.5, w + 2, 1.8, 1.4, "stone" if roof == "slate" else "brick")
    for i in range(units):
        u = w / units
        x = (i + 0.5) * u - w / 2
        g.box(x - u * 0.21, -d / 2 - 0.28, 4, u * 0.25, 0.8, 8, rng.choice(["rust", "glass", "pine"]))
        for z in [5.8, 13.4] if h > 15 else [6]:
            for k in [0.20, -0.21] if z > 10 else [0.20]:
                g.box(x + u * k, -d / 2 - 0.24, z, u * 0.31, 0.6, 4.55, "shadow")
                g.box(
                    x + u * k,
                    -d / 2 - 0.65,
                    z,
                    u * 0.23,
                    0.35,
                    3.45,
                    rng.choice(["ember", "light", "amber", "glass"]),
                )
                g.box(x + u * k, -d / 2 - 0.9, z, 0.32, 0.26, 3.5, "brick")
        if i % 2 == 0:
            g.box(x - u * 0.3, 2, top, 4.7, 4, 9, "brick")
            g.box(x - u * 0.3, 2, top + 4.8, 5.4, 4.7, 1.3, "slate")
            g.cyl(x - u * 0.32, 2, top + 5.3, 1.3, 2, "rust")
    for i in (-1, 1):
        g.box(i * (w / 2 + 0.08), 0, h * 0.59, 0.5, 4, 4, "ember")
    return g


def pine(k=0):
    g = Geo().cyl(0, 0, -2, 1.5, 12, "bark", 1.1, n=6)
    for i in range(3):
        g.cyl(
            0,
            0,
            4 + i * 6,
            8.3 - i * 1.6,
            15 - i * 0.5,
            ["pine", "fir", "spruce", "4b8775"][i + k % 2],
            0.25,
            n=7,
            phase=i * 0.4,
        )
    if k == 2:
        g.cyl(0, 0, 21, 3.6, 10, "chalk", 0.1, n=7)
    return g


def pylon():
    g = Geo()
    for i in (-1, 1):
        for j in (-1, 1):
            g.tube((i * 9, j * 6, 0), (i * 2, j * 2, 61), 1.1, "tin", 0.8)
            for k in range(4):
                g.tube(
                    (i * (9 - k * 1.75), j * (6 - k), k * 15),
                    (-i * (7.25 - k * 1.75), j * (5 - k), (k + 1) * 15),
                    0.55,
                    "edge",
                )
    for z, w in [(34, 22), (45, 19), (55, 15)]:
        g.box(0, 0, z, w * 2, 3, 1.9, "tin")
        for i in (-1, 1):
            g.tube((i * w, 0, z), (0, 0, z + 5), 0.85, "edge")
            g.cyl(i * (w - 2), 0, z - 4, 1.7, 4, "ink")
    return g


def relay(k=0):
    g = Geo()
    c = ["mint", "orange", "chalk", "saffron"][k]
    g.cyl(0, 0, -1, 13, 4, "ink", n=8)
    g.cyl(0, 0, 3, 12.8, 2.5, "edge", 11, n=8)
    g.cyl(0, 0, 5.5, 10.5, 1.5, "signal", n=8)
    g.box(0, 0, 13, 14, 12, 12, c)
    g.box(0, -6.1, 14, 10, 1, 6, "ink")
    g.box(0, -6.7, 14, 6, 0.5, 2, "signal")
    g.cyl(0, 0, 19, 3.2, 28, "white", 1.55, n=8)
    for z in [19, 27, 35, 43]:
        g.cyl(0, 0, z, 3.2 - (z - 19) / 20, 4, "red" if k != 2 else "pine", n=8)
    for i in [-1, 1]:
        g.tube((i * 8, 1, 6), (0, 0, 34), 0.9, "ink")
    if k in (1, 3):
        for z in (29, 39):
            g.box(0, 0, z, 21, 2.6, 2.5, c)
        for i in (-1, 1):
            g.cyl(9 * i, 0, 29, 2, 14, "chalk")
    else:
        g.tube((0, -1, 31), (-7, -4, 36), 2, "ink")
        g.tube((-7, -4, 36), (-11, -6, 39), 3, "chalk", 9, n=12)
        g.tube((-11, -6, 39), (-12, -6.5, 40), 8, "tin", 7, n=12)
        g.tube((-12, -6.5, 40), (-17, -9, 44), 0.9, "white")
    g.cyl(0, 0, 46, 3.8, 4, "signal", 2.8)
    return g


def mast():
    g = Geo().cyl(0, 0, -2, 11, 5, "stone", n=8)
    for i in range(6):
        z = 3 + i * 16
        r = 8 - i * 0.94
        col = "red" if i % 2 == 0 else "white"
        for k in range(3):
            a = TAU * k / 3 - 0.45
            b = a + TAU / 3
            pos = (r * cos(a), r * sin(a), z)
            g.tube(pos, ((r - 0.94) * cos(a), (r - 0.94) * sin(a), z + 16), 1.08, col)
            g.tube(pos, ((r - 0.94) * cos(b), (r - 0.94) * sin(b), z + 16), 0.62, col)
            g.tube((r * cos(b), r * sin(b), z), ((r - 0.94) * cos(a), (r - 0.94) * sin(a), z + 16), 0.58, col)
            g.tube(pos, (r * cos(b), r * sin(b), z), 0.88, col)
    for i, z in enumerate((34, 67, 95)):
        r = 9 - 1.4 * i
        g.cyl(0, 0, z, r, 1.9, "shadow", n=8)
        g.ring(0, 0, z + 4.2, r - 0.4, 0.4, "saffron", n=8)
        for k in range(8):
            a = TAU * k / 8
            g.cyl((r - 0.4) * cos(a), (r - 0.4) * sin(a), z, 0.44, 4.2, "saffron", n=5)
    for z, a in ((43, 3.9), (60, -0.2), (81, 4.45)):
        v = Vector((cos(a), sin(a), 0.25))
        p = Vector((0, 0, z))
        g.tube(p, p + v * 10, 1, "slate")
        g.tube(p + v * 9, p + v * 13, 3, "white", 8, n=12)
        g.tube(p + v * 13, p + v * 13.8, 7.9, "edge", 7.4, n=12)
        g.tube(p + v * 13.8, p + v * 18, 1, "chalk")
    for i in range(3):
        a = i * TAU / 3
        g.cyl(4 * cos(a), 4 * sin(a), 97, 1.5, 11, "chalk")
    g.cyl(0, 0, 93, 1.1, 23, "red")
    g.cyl(0, 0, 115, 2.3, 4, "ember", 1.4)
    return g


def lighthouse():
    g = Geo().cyl(0, 0, -3, 13, 6, "stone", n=12)
    for i in range(5):
        g.cyl(0, 0, 3 + 9 * i, 10 - i * 0.74, 9, "white" if i % 2 == 0 else "red", 10 - (i + 1) * 0.74, n=12)
    g.box(0, -9.4, 7, 5, 1.8, 9, "ink")
    for i in (1, 2, 3, 4):
        g.box(0, -9.9 + i * 0.74, 6 + 9 * i, 2.1, 0.7, 4, "ember" if i % 2 else "shadow")
    g.cyl(0, 0, 48, 9.6, 2.5, "ink", n=12)
    g.cyl(0, 0, 50, 5.6, 9, "light", n=10)
    g.ring(0, 0, 54, 9, 0.5, "white")
    for i in range(8):
        a = i * pi / 4
        g.cyl(5.7 * cos(a), 5.7 * sin(a), 50, 0.48, 9, "ink", n=5)
        g.cyl(9 * cos(a), 9 * sin(a), 50, 0.35, 4, "chalk", n=5)
    g.cyl(0, 0, 59, 7.2, 5, "red", 1.3, n=10)
    g.cyl(0, 0, 63, 0.9, 5, "ink")
    return g


def trawler():
    g = Geo()
    for z, s, mat in [(0, 1, "wine"), (2, 1.07, "rust"), (5, 1.06, "chalk")]:
        v = [
            (x * s, y * s, z + dz)
            for dz in [0, 2.8]
            for x, y in [(-17, -6), (10, -6), (20, 0), (10, 6), (-17, 6)]
        ]
        g.add(
            v,
            [(0, 4, 3, 2, 1), (5, 6, 7, 8, 9)] + [(i, (i + 1) % 5, (i + 1) % 5 + 5, i + 5) for i in range(5)],
            mat,
        )
    g.box(0, 0, 8, 27, 11, 0.5, "wood")
    g.box(4, 0, 11.5, 10, 10, 7, "plaster")
    g.box(4, 0, 14.6, 10.5, 10.5, 3, "glass")
    g.box(4, 0, 16.7, 12, 11.5, 1.6, "white")
    g.box(9.3, 0, 14.5, 0.3, 8, 2.8, "light")
    g.cyl(-7, 0, 8, 0.74, 20, "tin")
    g.tube((-7, 0, 16), (-17, 0, 20), 0.9, "saffron")
    g.tube((-17, 0, 20), (-7, 0, 27), 0.35, "ink")
    g.cyl(-7, 0, 27, 0.91, 2, "ember")
    for j in (-1, 1):
        for i in (-10, 1, 8):
            g.tube((i, j * 5.8, 6), (i, j * 7, 6), 2, "ink")
    return g


def crane():
    g = Geo()
    for i in (-1, 1):
        for j in (-1, 1):
            g.tube((i * 11, 7 * j, 0), (i * 5, 4 * j, 23), 1.7, "orange")
    g.box(0, 0, 23, 19, 14, 4, "rust")
    g.box(-6, 0, 30, 15, 11, 11, "saffron")
    g.box(-6, 0, 32, 15.4, 11.4, 3, "glass")
    g.tube((0, 0, 27), (4, 0, 51), 1.7, "orange")
    g.tube((0, 0, 26), (35, 0, 46), 2, "saffron")
    g.tube((0, 0, 30), (35, 0, 49), 1.1, "saffron")
    g.tube((4, 0, 51), (35, 0, 48), 0.62, "ink")
    g.tube((-11, 0, 29), (4, 0, 51), 0.75, "ink")
    g.tube((35, 0, 46), (35, 0, 21), 0.55, "ink")
    g.cyl(35, 0, 18, 2, 4, "shadow")
    return g


def works():
    g = Geo().join(cottage(58, 31, 24, "brick", "slate", 5), 0, -7)
    for i in range(3):
        x = -20 + 19 * i
        g.cyl(x, 12, 0, 8.7, 31, "hull", 7)
        g.cyl(x, 12, 31, 6.9, 14, "tin", 3.8)
        for k in range(5):
            g.cyl(x, 12, 45 + k * 6, 3.9, 6, "chalk" if k % 2 else "red", n=8)
        g.cyl(x, 12, 74.8, 4, 1.8, "ink")
        g.cyl(x - 2.2, 9, 75, 0.92, 1.4, "ember")
        g.ring(x, 12, 26, 9, 0.8, "saffron")
        g.tube((x + 5, 7, 35), (x + 11, 1, 35), 1.8, "rust")
        g.cyl(x + 11, 1, 1, 1.8, 34, "rust")
    return g


def mill():
    g = Geo().join(cottage(62, 28, 29, "brick", "shadow", 6))
    g.cyl(-22, 17, 0, 5, 65, "brick", 3.4)
    g.cyl(-22, 17, 64, 3.7, 3, "stone")
    for i in range(9):
        g.box(-26 + i * 6.5, -14.4, 23, 3, 0.9, 5, "amber" if i % 3 else "ember")
    for j in range(3):
        g.box(-16 + j * 16, 0, 39, 10, 4, 3, "tin")
    return g


def van():
    g = Geo().box(0, 0, 5.2, 25, 11, 6, "saffron")
    g.box(-4, 0, 10, 15.8, 11, 7, "chalk")
    g.box(7, 0, 9.5, 7.4, 10.6, 4, "glass")
    g.box(7, 0, 12, 8, 11, 0.9, "saffron")
    g.box(-3, 0, 14, 10, 8, 1, "slate")
    for j in (-1, 1):
        for i in (-7.5, 7.5):
            g.tube((i, 4 * j, 3), (i, 6 * j, 3), 3, "ink", n=8)
        g.box(12.6, 3.6 * j, 5.6, 0.8, 2, 2, "light")
    return g


def shelter():
    g = Geo().join(cottage(34, 24, 14, "white", "red", 2))
    g.box(0, 0, 1, 44, 33, 2, "stone")
    g.cyl(14, -12, 1, 0.7, 26, "slate")
    g.box(20, -12, 25, 12, 1, 7, "orange")
    g.box(1, -12, 10, 8, 1, 7, "mint")
    return g


def cairn():
    g = Geo()
    for i in range(5):
        a = i * TAU / 5
        g.rock(12 * cos(a), 8 * sin(a), -3, 4, 4, 15 + i, "stone" if i % 2 else "slate", i)
    g.rock(0, 0, -3, 4, 5, 31, "edge")
    return g


def tent():
    g = Geo()
    for i in range(10):
        a = i * TAU / 10
        b = (i + 1) * TAU / 10
        p = (19 * cos(a), 19 * sin(a), 11)
        q = (19 * cos(b), 19 * sin(b), 11)
        g.face([p, q, (0, 0, 28)], "red" if i % 2 else "chalk")
        g.face([p, q, (*q[:2], -2), (*p[:2], -2)], "brick" if i % 2 else "plaster")
        g.cyl(p[0], p[1], 0, 0.6, 12, "wood")
    g.cyl(0, 0, 28, 0.7, 8, "wood")
    g.face([(0, 0, 36), (0, 0, 31), (10, 0, 34)], "saffron")
    return g


def blackout():
    # A transistor face under a battered anorak, with the two bent aerials
    # repeated on the tower and the cutter.
    g = Geo()
    g.cyl(0, 0, -4, 32, 16, "black", 23, n=9)
    g.cyl(0, 0, 10, 22, 11, "plum", 18, n=8)
    for i in (-1, 1):
        g.tube((i * 28, 2, 2), (i * 12, 0, 17), 10, "shadow", 7)
        g.tube((i * 14, 1, 44), (i * 22, 2, 70 if i < 0 else 64), 1.3, "slate", 1)
        g.cyl(i * 22, 2, 68 if i < 0 else 62, 1.8, 3, "laser")
        g.tube((i * 17, -2, 30), (i * 22, -2, 30), 6, "tin")
        g.tube((i * 22, -2, 30), (i * 24, -2, 30), 4.2, "wine")
    rings = [
        [(0, 62), (-16, 53), (-22, 38), (-20, 21), (0, 13), (20, 21), (22, 38), (16, 53)],
        [(0, 60), (-14, 51), (-19, 37), (-16, 22), (0, 15), (16, 22), (19, 37), (14, 51)],
        [(0, 54), (-12, 49), (-15, 37), (-12, 25), (0, 19), (12, 25), (15, 37), (12, 49)],
    ]
    for t in [0, 1]:
        for i in range(8):
            j = (i + 1) % 8
            v = [
                (rings[k][q][0], [8, -11, -16][k], rings[k][q][1])
                for k, q in [(t, i), (t, j), (t + 1, j), (t + 1, i)]
            ]
            g.face(
                v,
                ["slate", "shadow", "ink", "black", "black", "ink", "shadow", "plum"][i]
                if t == 0
                else ["tin", "hull", "shadow", "ink", "ink", "plum", "wine", "brick"][i],
            )
    g.face([(x, -15.9, z) for x, z in rings[2]], "black")
    for i in (-1, 1):
        g.face([(i * x, -16.2, z) for x, z in [(1, 36), (13, 42), (12, 37), (1, 33)]], "laser")
        g.tube((i * 25, -16, 0), (i * 9, -18, 14), 3, "slate")
        g.box(21 * i, -17, 5, 6, 3, 3, "wine")
    for j in range(-2, 3):
        g.box(2.7 * j, -16.3, 26, 0.9, 0.5, 6 - abs(j), "tin")
    g.tube((0, -17, 2), (0, -17, 14), 1.3, "saffron")
    return g


def tower():
    g = Geo().cyl(0, 0, -2, 23, 7, "black", 18, n=6)
    for i in (-1, 1):
        g.tube((20 * i, 0, 1), (7 * i, 0, 60), 6, "shadow", 3, n=5)
        g.tube((18 * i, -4, 14), (9 * i, -4, 50), 1, "laser")
        g.tube((5 * i, 0, 51), (20 * i, 0, 98), 6.8, "black", 1, n=4)
        g.tube((17 * i, 0, 88), (20 * i, 0, 99), 1.5, "laser")
    g.cyl(0, 0, 4, 16, 55, "ink", 11, n=6)
    g.cyl(0, 0, 58, 15, 11, "wine", 18, n=6)
    g.cyl(0, 0, 69, 18, 3, "laser", 16, n=6)
    g.cyl(0, 0, 72, 17, 12, "shadow", 10, n=6)
    g.cyl(0, 0, 83, 5, 24, "ink", 2)
    g.cyl(0, 0, 107, 2, 3, "laser")
    for z in [16, 33, 47]:
        g.cyl(0, 0, z, 15, 2, "plum", n=6)
    return g


def cutter():
    g = Geo()
    g.cyl(0, 0, 18, 9, 8, "ink", 14, n=6)
    g.cyl(0, 0, 26, 14, 6, "rust", 10, n=6)
    g.box(0, -10, 24, 20, 9, 10, "black")
    for j in (-1, 1):
        g.face([(j * x, -14.75, z) for x, z in [(0.5, 24), (9, 28), (8, 24), (0.5, 21)]], "laser")
        g.tube((j * 7, 0, 26), (j * 13, 0, 43 if j < 0 else 39), 0.85, "ink")
        g.cyl(j * 13, 0, 42 if j < 0 else 38, 1.3, 2.7, "laser")
        g.tube((j * 6, 0, 21), (j * 12, -1, 11), 2, "tin")
        g.tube((j * 12, -1, 11), (j * 9, -4, 5), 1.65, "rust", 0.4)
        g.tube((j * 10, 0, 23), (j * 29, 0, 30), 3, "hull")
        g.cyl(j * 29, 0, 26, 4, 8, "ink")
        g.cyl(j * 29, 0, 30, 4.2, 3, "saffron")
        g.ring(j * 29, 0, 35, 14, 1.9, "red" if j > 0 else "orange")
        g.tube((j * 29, -14, 35), (j * 29, 0, 28), 0.92, "tin")
        g.tube((j * 29, 14, 35), (j * 29, 0, 28), 0.92, "tin")
        g.box(j * 24, 0, 28, 3, 6, 5, "white")
    g.box(-4, 1, 34, 8, 10, 5, "wine")
    for x in (2, 5, 8):
        g.box(x, 1, 32, 1.6, 6, 1.6, "tin")
    return g


def rotor():
    g = Geo().cyl(0, 0, -1, 2.4, 3.6, "tin")
    for a in [0, TAU / 3, -TAU / 3]:
        g.box(cos(a) * 7, sin(a) * 7, 0.5, 11, 3, 1.5, "chalk", a)
        g.box(cos(a) * 11, sin(a) * 11, 0.5, 2.2, 3.2, 1.65, "red", a)
    return g


def storm():
    g = Geo()
    for i, (x, y, r) in enumerate([(-18, 0, 11), (-4, 0, 16), (7, 2, 13), (20, 1, 10)]):
        g.rock(x, y, 10, r * 1.3, r, r * 1.4, "slate" if i % 2 else "hull", i)
    for j in range(6):
        g.tube((-25 + 8 * j, -8, 1 + j % 2 * 3), (-21 + 8 * j, -8, 9 + j % 2 * 3), 0.95, "foam")
    return g


def build():
    MESHES.clear()
    shapes = {
        "pine": pine(),
        "larch": pine(1),
        "snowpine": pine(2),
        "pylon": pylon(),
        "cottage": cottage(),
        "row": cottage(68, 20, 18, "brick", "slate", 5),
        "croft": cottage(30, 19, 12, "chalk", "shadow", 2),
        "wharf": cottage(43, 19, 18, "copper", "plum", 3),
        "relay": relay(),
        "peak": relay(1),
        "safe": relay(2),
        "guest": relay(3),
        "mast": mast(),
        "lighthouse": lighthouse(),
        "trawler": trawler(),
        "crane": crane(),
        "works": works(),
        "mill": mill(),
        "van": van(),
        "shelter": shelter(),
        "stones": cairn(),
        "tent": tent(),
        "blackout": blackout(),
        "tower": tower(),
        "cutter": cutter(),
        "rotor": rotor(),
        "storm": storm(),
    }
    for i in range(5):
        shapes[f"rock{i}"] = Geo().rock(0, 0, -2, 7 + i, 6, 8, "slate" if i % 2 else "stone", i)
    for name, g in shapes.items():
        MESHES[name] = g.mesh(name)
    return MESHES


def place(key, x=0, y=0, z=0, a=0, s=1):
    o = obj(key, MESHES[key], x, y, z, a, s)
    if key == "cutter":
        for i in (-1, 1):
            child = obj("impeller", MESHES["rotor"], 29 * i, 0, 35, parent=o)
            for j in range(7):
                child.rotation_euler.z = j * TAU / 18 * i
                child.keyframe_insert(data_path="rotation_euler", index=2, frame=j + 1)
            for f in child.animation_data.action.fcurves:
                for k in f.keyframe_points:
                    k.interpolation = "LINEAR"
    return o
