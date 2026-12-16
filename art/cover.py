"""The cover and adaptive launcher artwork use the same meshes as the charts."""

import math
import os
import random
from math import cos, pi, radians, sin

import bpy
from kit import MATS, TAU, Geo, colour, obj, place
from mathutils import Vector


def solid(c, power=1):
    name = "sky" + c + "x" + str(power)
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        light = nt.nodes.new("ShaderNodeEmission")
        light.inputs[0].default_value = colour(c)
        light.inputs[1].default_value = power
        nt.links.new(light.outputs[0], nt.nodes["Material Output"].inputs[0])
        MATS[name] = m
    return name


def ramp(colours, name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    coord = nt.nodes.new("ShaderNodeTexCoord")
    xyz = nt.nodes.new("ShaderNodeSeparateXYZ")
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "EASE"
    for i, (p, c) in enumerate(colours):
        item = cr.color_ramp.elements[i] if i < 2 else cr.color_ramp.elements.new(p)
        item.position = p
        item.color = colour(c)
    emission = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(coord.outputs["Generated"], xyz.inputs[0])
    nt.links.new(xyz.outputs["Z"], cr.inputs[0])
    nt.links.new(cr.outputs[0], emission.inputs[0])
    nt.links.new(emission.outputs[0], nt.nodes["Material Output"].inputs[0])
    MATS[name] = m
    return name


def title(app):
    sc = app.setup(172, samples=24, warm=1.0)
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.22, 0.39, 0.68, 1)
    bpy.data.objects["Late sun"].rotation_euler = Vector((1.4, 0.64, 0.69)).to_track_quat("Z", "Y").to_euler()
    bpy.data.objects["Late sun"].data.energy = 4.7
    bpy.data.objects["Late sun"].data.color = (1, 0.56, 0.26)
    bpy.data.objects["Blue bounce"].data.energy = 0.78
    rng = random.Random(9621)
    tilt = 70
    C = cos(radians(tilt))
    D = sin(radians(tilt))
    mid = 810 + 180 * D

    def back(x, y, v=1860):
        return (x, v, (mid - y - v * C) / D)

    def coast(x, y, z):
        return x, (mid - y - D * z) / C, z

    art = Geo()
    # Unlit skyline elements lie behind the bakes' water and islands.
    sky = ramp(
        [
            (0, "ffb25e"),
            (0.215, "ffca7a"),
            (0.302, "ff9364"),
            (0.424, "b86678"),
            (0.625, "39466c"),
            (0.838, "153653"),
            (1, "091e39"),
        ],
        "Solstice",
    )
    obj(
        "Gradient sky",
        Geo().face([back(x, y, 2290) for x, y in [(-40, 810), (760, 810), (760, -45), (-40, -45)]], sky),
    )
    for i in range(167):
        x = rng.uniform(-20, 755)
        y = rng.uniform(-30, 462)
        r = rng.uniform(0.32, 1.28)
        art.face(
            [back(x + r * cos(a * pi / 2), y + r * sin(a * pi / 2), 2120) for a in range(4)],
            solid(rng.choice(["99b5b9", "759ba6", "ffdfa5"])),
        )
    for r, c in [(128, "ffb55d"), (113, "ffca6e"), (99, "ffed9c")]:
        art.face(
            [back(504 + r * cos(a * TAU / 64), 637 + r * sin(a * TAU / 64), 1840 + r) for a in range(64)],
            solid(c, 1.20 if r < 100 else 1),
        )

    def cloud(x, y, w, h, c, depth):
        shape = [
            (-0.56, 0.18),
            (-0.49, 0.03),
            (-0.31, -0.08),
            (-0.24, -0.38),
            (-0.11, -0.54),
            (0.01, -0.47),
            (0.07, -0.23),
            (0.17, -0.18),
            (0.28, 0.03),
            (0.46, 0.08),
            (0.58, 0.20),
            (0.39, 0.22),
            (0.21, 0.27),
            (-0.06, 0.27),
            (-0.22, 0.23),
        ]
        art.face([back(x + w * i, y + h * j, depth) for i, j in shape], solid(c))

    for i, (x, y, w, h, c) in enumerate(
        [
            (37, 372, 249, 95, "714e70"),
            (646, 431, 348, 55, "a16077"),
            (690, 383, 185, 57, "76577a"),
            (34, 416, 173, 46, "bf6d74"),
            (167, 483, 157, 24, "ee956e"),
            (232, 526, 266, 24, "ffb979"),
            (604, 516, 227, 28, "ffb170"),
            (730, 557, 248, 45, "ffce81"),
            (28, 556, 156, 38, "fdac6a"),
            (616, 598, 295, 12, "ffca76"),
            (667, 577, 107, 23, "ffd28b"),
        ]
    ):
        cloud(x, y, w, h, c, 1790 - i * 4)
    for j, (y, col, powr) in enumerate(
        [(641, "b86968", 1), (678, "855778", 1), (702, "5c506b", 1), (729, "394366", 1)]
    ):
        path = [(-44, 807)]
        for x in range(-44, 801, 28):
            ridge = 31 * cos(x * 0.022 + 1 + j) + 18 * sin(x * 0.03 + j * 3)
            profile = 1 - 0.9 * math.exp(-(((x - 510) / 131) ** 2))
            path.append((x, y - (31 + ridge + rng.uniform(-8, 8)) * profile))
        path.append((795, 807))
        art.face([back(x, v, 1660 - 130 * j) for x, v in path], solid(col))
        if j == 2:
            for i in range(40):
                x = rng.uniform(5, 332)
                y1 = rng.uniform(662, 696)
                h = rng.uniform(2, 12)
                art.face(
                    [back(x + a, y1 + b, 1320 - i) for a, b in [(0, 20), (0, -h), (7, -h), (7, 20)]],
                    solid(col),
                )
    background = obj("Sun, high clouds and far fells", art)
    for o in [background, bpy.data.objects["Gradient sky"]]:
        o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    # Geometric bands in the sea change from amber to deep petrol.
    sea = Geo()
    for j, (ya, yb, col) in enumerate(
        [
            (676, 715, "c87e69"),
            (715, 749, "9a6870"),
            (749, 787, "675f71"),
            (787, 839, "385974"),
            (839, 920, "23516c"),
            (920, 1020, "144360"),
            (1020, 1240, "103b57"),
            (1240, 1750, "0a263d"),
        ]
    ):
        sea.face([coast(x, y, 0) for x, y in [(-50, ya), (790, ya), (790, yb), (-50, yb)]], solid(col))
    for i in range(2030):
        x = rng.uniform(-30, 763)
        y = rng.uniform(680, 1270)
        r = rng.uniform(3, 33)
        t = rng.uniform(0.3, 2.5)
        if abs(x - 499) < (rng.uniform(12, 93) + 0.12 * (y - 680)) and y < rng.uniform(770, 1070):
            col = rng.choice(["ffe68c", "ffbe66", "eb8d5b", "dc7254"])
        elif y < 788:
            col = rng.choice(["eea275", "aa7675", "89586b", "ed965e"])
        else:
            col = rng.choice(["397491", "234961", "306682", "51899a", "153a5a"])
        sea.face(
            [
                coast(x + w * r, y + h * t, 1 + rng.random() * 0.02)
                for w, h in [(-1, 0), (0.82, -0.36), (1, 0.08), (-0.66, 0.6)]
            ],
            solid(col),
        )
    water = obj("Shimmer", sea)
    water.visible_diffuse = False
    water.visible_glossy = False

    def land(name, points, z, cols, grass):
        g = Geo()
        vtx = [coast(x, y, z) for x, y in points]
        g.face(vtx, grass)
        for k, (x1, y1, _) in enumerate(vtx):
            x2, y2, _ = vtx[(k + 1) % len(vtx)]
            for j in range(3):
                a = z * j / 3
                b = z * (j + 1) / 3
                g.face([(x1, y1, a), (x2, y2, a), (x2, y2, b), (x1, y1, b)], rng.choice(cols))
        obj(name, g)

    land(
        "Island",
        [
            (536, 777),
            (569, 762),
            (646, 755),
            (735, 740),
            (772, 764),
            (752, 838),
            (706, 836),
            (671, 818),
            (577, 813),
            (545, 800),
        ],
        42,
        ["344160", "344960", "243551"],
        "627363",
    )
    place("lighthouse", *coast(644, 791, 42), -0.25, 1.87)
    place("croft", *coast(593, 800, 42), -0.46, 1.26)
    for i in range(8):
        place("pine", *coast(677 + i * 11, 788 + 13 * sin(i), 41), 0.9, rng.uniform(0.87, 1.97))
    land(
        "Far port",
        [
            (-38, 725),
            (13, 717),
            (103, 725),
            (186, 718),
            (262, 743),
            (358, 752),
            (391, 747),
            (432, 761),
            (371, 774),
            (124, 778),
            (-32, 798),
        ],
        25,
        ["344960", "4e4661", "273852"],
        "565569",
    )
    place("works", *coast(102, 754, 25), -0.11, 1.65)
    place("crane", *coast(318, 758, 25), -0.15, 1.32)
    place("crane", *coast(368, 753, 25), -0.2, 0.94)
    place("row", *coast(236, 757, 25), -0.14, 1.08)
    place("trawler", *coast(508, 899, 1), -0.3, 1.45)
    wake = Geo()
    for i in range(34):
        xx = rng.uniform(391, 481)
        yy = 896 - (483 - xx) * 0.084 + rng.uniform(-1, 1) * (3 + (485 - xx) * 0.1)
        wake.face(
            [coast(xx - 17, yy - 0.6, 1.2), coast(xx + 12, yy + 1.4, 1.2), coast(xx - 7, yy + 1.2, 1.2)],
            solid(rng.choice(["ffd899", "79b9bd", "508190"])),
        )
    obj("Wake", wake)
    pale = ["3a4d5e", "4c5063", "3c4958", "404557"]
    dark = ["243047", "21374a", "263b4e", "2c4555"]
    land(
        "Low shelf",
        [
            (-80, 887),
            (43, 876),
            (167, 894),
            (302, 921),
            (402, 971),
            (519, 1024),
            (551, 1132),
            (488, 1165),
            (491, 1209),
            (632, 1245),
            (782, 1231),
            (815, 1713),
            (-80, 1713),
        ],
        61,
        dark,
        "394c4e",
    )
    land(
        "Outcrop",
        [
            (-80, 849),
            (132, 866),
            (231, 909),
            (336, 914),
            (405, 952),
            (494, 1052),
            (478, 1102),
            (395, 1136),
            (468, 1187),
            (438, 1244),
            (280, 1377),
            (-80, 1425),
        ],
        106,
        pale,
        "4e6751",
    )
    land(
        "The last transmitter",
        [
            (-82, 801),
            (34, 826),
            (134, 878),
            (219, 872),
            (298, 923),
            (344, 937),
            (422, 985),
            (439, 1031),
            (392, 1092),
            (324, 1113),
            (309, 1141),
            (206, 1170),
            (162, 1277),
            (-73, 1317),
        ],
        141,
        dark,
        "6d7654",
    )
    plinth = Geo()
    x, y, z = coast(200, 961, 141)
    plinth.cyl(x, y, z, 66, 9, "stone", 61, n=8)
    plinth.cyl(x, y, z + 9, 59, 2, "shadow", 57, n=8)
    place("mast", x, y, z + 11, 0.19, 3.83)
    for i, a in enumerate((-0.47, 1.8, -2.68)):
        dx, dy = 205 * cos(a), 205 * sin(a)
        plinth.tube((x, y, z + 359), (x + dx, y + dy, z + 1), 1.03, "ink")
        plinth.box(x + dx, y + dy, z + 5, 12, 12, 10, "tin")
    place("shelter", *coast(331, 1046, 142), -0.38, 3.27)
    place("van", *coast(254, 1067, 141), 0.24, 2.09)
    for i in range(36):
        xx = rng.uniform(-60, 110)
        yy = rng.uniform(839, 1087)
        place(rng.choice(["pine", "larch"]), *coast(xx, yy, 140), rng.random() * 6, rng.uniform(1.4, 4.29))
    for i in range(28):
        xx = rng.uniform(-40, 310)
        if 208 < xx < 306:
            xx -= 121
        yy = rng.uniform(1116, 1267)
        place(
            rng.choice(["pine", "larch"]),
            *coast(xx, yy, 139 if xx < 168 else 106),
            rng.random() * 6,
            rng.uniform(0.9, 3.45),
        )
    for i in range(60):
        xx = rng.uniform(373, 777)
        yy = 1315 + rng.uniform(-35, 149) - max(0, xx - 464) * 0.29
        place("pine", *coast(xx, yy, 47), rng.random() * 6, rng.uniform(2.2, 5.5))
    for i in range(28):
        xx = rng.uniform(125, 262)
        yy = rng.uniform(1002, 1045)
        place("rock" + str(i % 5), *coast(xx, yy, 139), rng.random() * 6, rng.uniform(0.36, 1.21))
    prior_post = None
    for i in range(4):
        x1, y1, z1 = coast(324 + i * 47, 1113 - i * 19, 106)
        plinth.cyl(x1, y1, z1, 1, 17, "wood", n=5)
        if prior_post is not None:
            plinth.tube(prior_post, (x1, y1, z1 + 13), 1.11, "wood", n=4)
        prior_post = (x1, y1, z1 + 13)
    for i in range(16):
        x1, y1, z1 = coast(117 + i * 11, 1064 - i * 4, 141)
        plinth.box(x1, y1, z1 + 1, 15, 33, 1.7, "a89471", 0.62)
    obj("Guy wires and footpath", plinth)
    app.camera(360, 0, 180, 720, 1620, 1296, 2916, tilt, 4180)
    if os.getenv("HOP_SAVE"):
        app.save(app.WORK / "Cover.blend")
    app.bake("title")


def icon(app):
    app.setup(samples=32, warm=1.33)
    g = Geo()
    # A semaphore mast against the same cloudless night as the title.
    g.cyl(0, 0, -5, 120, 4, "15364b", n=48)
    g.cyl(0, 0, -0.8, 46, 0.5, "194254", n=48)
    for j in (-1, 1):
        for r in (19, 28, 37):
            for k in range(-6, 6):
                a = k * 0.112
                b = a + 0.112
                g.tube(
                    (j * r * cos(a), 12 + r * sin(a), 1), (j * r * cos(b), 12 + r * sin(b), 1), 1.76, "signal"
                )
    g.tube((0, 12, 2), (0, -21, 2), 3, "chalk", 7, n=4, phase=pi / 4)
    for j in (-1, 1):
        g.tube((0, 12, 2), (j * 16, -26, 2), 2.65, "white")
    g.box(0, -15, 2, 23, 4, 3, "white")
    g.box(0, -27, 2, 39, 6, 4, "red")
    g.cyl(0, 12, 3, 10, 5, "orange", n=12)
    g.cyl(0, 12, 8, 6, 1, "light", n=12)
    obj("Beacon", g)
    app.camera(0, 0, 0, 109, 109, 512, 512, 0)
    app.bake("icon")
    app.camera(0, 0, 0, 155, 155, 432, 432, 0)
    app.bake("adaptive")
    # Android 13 monochrome icon is an alpha mask with no backdrop.
    o = bpy.data.objects["Beacon"]
    for poly in o.data.polygons:
        if o.data.materials[poly.material_index].name in ("15364b", "194254"):
            poly.select = True
        else:
            poly.select = False
    import bmesh

    mesh = bmesh.new()
    mesh.from_mesh(o.data)
    bmesh.ops.delete(mesh, geom=[f for f in mesh.faces if f.select], context="FACES")
    mesh.to_mesh(o.data)
    mesh.free()
    paper = solid("ffffff")
    for i in range(len(o.data.materials)):
        o.data.materials[i] = MATS[paper]
    app.bake("mono")
