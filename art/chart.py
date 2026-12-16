"""Isometric relief charts. Clip each ground triangle to the contour bands,
extrude cliff walls and fit a level pad under each interactive map coordinate.
One decimetre = one unscaled design unit. Camera crops with 90/150 units of bleed.
"""

import os
import random
from bisect import bisect
from itertools import pairwise
from math import atan2, ceil, cos, exp, hypot, pi, radians, sin, sqrt

from kit import TAU, Geo, S, obj, place

TILT = 39
C = cos(radians(TILT))
D = sin(radians(TILT))
# Left to right in each row, wandering river / lake, peaks, main road, landmark stations.
PLANS = {
    "bend": (
        [
            (880, 26),
            (658, 235),
            (615, 320),
            (498, 368),
            (336, 399),
            (291, 487),
            (367, 592),
            (367, 656),
            (179, 703),
            (-20, 652),
            (-200, 653),
        ],
        [(92, 152, 96, 189), (600, 821, 76, 164), (394, 104, 41, 88)],
        [
            (-88, 831),
            (93, 754),
            (392, 751),
            (511, 636),
            (483, 548),
            (454, 355),
            (329, 260),
            (296, 167),
            (170, 85),
            (28, -32),
        ],
        [
            ("works", 104, 565, -0.45, 1.45),
            ("row", 148, 781, 0.15, 1.26),
            ("row", 153, 825, 0.15, 1.26),
            ("row", 225, 782, 0.15, 1.1),
            ("shelter", 261, 191, 0.45, 1.1),
            ("pylon", 53, 325, 0.19, 1.08),
            ("pylon", 112, 430, 0.19, 1.12),
            ("lighthouse", 512, 206, -0.2, 1.07),
            ("crane", 513, 456, 0.21, 0.91),
            ("van", 398, 769, 0.65, 1.1),
        ],
    ),
    "quays": (
        [
            (20, -220),
            (86, 42),
            (226, 191),
            (222, 257),
            (144, 327),
            (123, 408),
            (239, 468),
            (380, 474),
            (441, 542),
            (488, 602),
            (685, 597),
            (933, 783),
        ],
        [(596, 104, 76, 164), (51, 804, 65, 123), (269, 652, 35, 104)],
        [
            (-54, 624),
            (138, 655),
            (339, 601),
            (406, 390),
            (299, 338),
            (330, 183),
            (433, 132),
            (618, 145),
            (800, 251),
        ],
        [
            ("works", 312, 681, 0.17, 1.35),
            ("crane", 582, 670, 2.1, 1.26),
            ("row", 541, 289, -0.26, 1.13),
            ("row", 560, 235, -0.26, 1.2),
            ("row", 566, 183, -0.26, 1.14),
            ("pylon", 97, 211, -0.4, 1.35),
            ("crane", 330, 403, -1.1, 1.2),
            ("tower", 679, 94, 0, 0.7),
        ],
    ),
    "headland": (
        [
            (-130, 60),
            (67, 95),
            (148, 165),
            (274, 214),
            (366, 213),
            (434, 242),
            (420, 361),
            (335, 487),
            (299, 705),
            (209, 801),
            (-111, 920),
        ],
        [(180, 330, 115, 170), (619, 199, 67, 130), (514, 873, 38, 178)],
        [
            (633, 1070),
            (564, 855),
            (444, 710),
            (537, 548),
            (607, 449),
            (572, 344),
            (483, 219),
            (317, 174),
            (147, 240),
            (67, 319),
            (-41, 407),
        ],
        [
            ("works", 97, 686, 0.12, 1.28),
            ("row", 564, 804, -0.18, 1.32),
            ("row", 580, 848, -0.18, 1.19),
            ("shelter", 618, 391, -0.31, 1.14),
            ("lighthouse", 457, 167, 0.5, 1.31),
            ("crane", 403, 622, -2.22, 1.05),
            ("tower", 88, 240, -0.2, 1.09),
            ("pylon", 109, 470, 0.22, 1.05),
            ("pylon", 90, 573, 0.2, 1),
        ],
    ),
    "beck": (
        [
            (-116, 817),
            (120, 730),
            (302, 697),
            (410, 608),
            (318, 498),
            (362, 371),
            (511, 288),
            (666, 248),
            (796, 58),
        ],
        [(141, 448, 167, 128), (513, 460, 128, 193), (275, 157, 112, 109), (29, 747, 46, 157)],
        [
            (-80, 693),
            (132, 663),
            (224, 689),
            (352, 628),
            (277, 506),
            (382, 402),
            (408, 265),
            (293, 215),
            (175, 171),
            (41, 174),
            (-65, 243),
        ],
        [
            ("mill", 122, 799, 0.2, 1.18),
            ("row", 83, 619, 0.21, 0.95),
            ("row", 98, 658, 0.21, 1.1),
            ("shelter", 423, 194, -0.33, 1.04),
            ("stones", 141, 447, 0.5, 1.29),
            ("pylon", 545, 609, 0.1, 1.14),
            ("pylon", 606, 729, 0.1, 1.17),
        ],
    ),
    "viaduct": (
        [
            (216, -140),
            (316, 89),
            (430, 196),
            (444, 298),
            (468, 461),
            (440, 572),
            (344, 682),
            (126, 765),
            (-100, 776),
        ],
        [(38, 313, 130, 166), (364, 373, 89, 108), (669, 415, 163, 163), (526, 818, 78, 143)],
        [
            (-66, 243),
            (133, 193),
            (246, 244),
            (275, 381),
            (247, 516),
            (288, 604),
            (440, 713),
            (479, 832),
            (400, 958),
        ],
        [
            ("mill", 622, 202, -0.34, 1.14),
            ("cottage", 101, 202, 0.4, 1.25),
            ("stones", 371, 309, 0.45, 1.21),
            ("row", 615, 815, -0.12, 1.1),
            ("shelter", 266, 855, 0.3, 1.1),
            ("pylon", 492, 516, 0.22, 1.12),
        ],
    ),
    "fair": (
        [
            (767, -143),
            (636, 155),
            (509, 212),
            (414, 369),
            (395, 452),
            (424, 537),
            (466, 551),
            (357, 672),
            (245, 689),
            (193, 805),
            (342, 1057),
        ],
        [(94, 477, 104, 144), (531, 483, 154, 149), (360, 60, 104, 142), (611, 836, 85, 150)],
        [
            (-90, 358),
            (137, 478),
            (215, 482),
            (279, 332),
            (281, 213),
            (369, 160),
            (454, 211),
            (531, 312),
            (719, 289),
        ],
        [
            ("mill", 584, 714, -0.14, 1.1),
            ("row", 197, 287, -0.36, 1.04),
            ("tent", 106, 630, 0.33, 1.35),
            ("tent", 202, 777, 0.25, 0.91),
            ("tent", 245, 808, 0.1, 0.8),
            ("stones", 484, 372, 0.3, 1.27),
            ("shelter", 463, 103, 0.23, 1.19),
            ("tower", 672, 381, 0.04, 0.8),
        ],
    ),
    "island": (
        [(-150, 58), (47, 177), (172, 187), (288, 694), (341, 356), (492, 307), (679, 364), (846, 284)],
        [(141, 545, 84, 187), (567, 822, 78, 131), (356, 98, 46, 80)],
        [(-80, 736), (91, 664), (241, 659), (360, 764), (530, 728), (646, 638), (639, 423), (756, 323)],
        [
            ("lighthouse", 455, 149, -0.18, 1.39),
            ("wharf", 91, 575, 0.35, 1.18),
            ("wharf", 144, 602, 0.41, 1.3),
            ("croft", 124, 369, 0.74, 1.15),
            ("crane", 609, 741, 2.79, 1.2),
            ("wharf", 464, 866, -0.33, 1.1),
            ("wharf", 522, 878, -0.33, 1.2),
        ],
    ),
    "inlet": (
        [(364, -145), (274, 39), (433, 226), (325, 477), (311, 789), (248, 561), (389, 308), (650, 68)],
        [(160, 162, 92, 149), (61, 696, 35, 183), (671, 453, 80, 173)],
        [
            (-105, 243),
            (117, 315),
            (149, 418),
            (70, 541),
            (150, 710),
            (273, 759),
            (441, 764),
            (487, 549),
            (660, 482),
            (792, 239),
        ],
        [
            ("lighthouse", 153, 150, 0.09, 1.24),
            ("crane", 169, 538, -0.45, 1.17),
            ("wharf", 250, 721, -0.43, 1.23),
            ("wharf", 301, 758, -0.5, 1.13),
            ("shelter", 470, 554, 0.44, 1.25),
            ("tower", 646, 298, -0.02, 1.0),
            ("pylon", 631, 712, 0.2, 1.17),
        ],
    ),
    "twins": (
        [
            (-81, 222),
            (84, 352),
            (411, 246),
            (319, 65),
            (363, 491),
            (231, 713),
            (301, 513),
            (510, 401),
            (777, 277),
        ],
        [(122, 434, 67, 146), (600, 255, 79, 148), (450, 867, 41, 140)],
        [(21, 909), (252, 769), (407, 746), (523, 624), (509, 531), (619, 483), (726, 492)],
        [
            ("lighthouse", 109, 169, 0.22, 1.22),
            ("lighthouse", 584, 136, 0.25, 1.39),
            ("wharf", 490, 787, 0.35, 1.27),
            ("wharf", 543, 766, 0.35, 1.12),
            ("crane", 395, 710, 2.63, 1.13),
            ("shelter", 180, 498, -0.18, 1.05),
            ("tower", 681, 745, 0, 0.93),
        ],
    ),
    "loch": (
        [(-51, 913), (172, 725), (333, 636), (340, 504), (280, 346), (396, 173), (598, 95), (855, -106)],
        [(606, 511, 184, 185), (158, 341, 153, 132), (122, 757, 69, 200), (242, 101, 113, 108)],
        [(-31, 699), (96, 569), (116, 469), (53, 343), (139, 186), (321, 161), (491, 237), (705, 173)],
        [
            ("croft", 95, 720, 0.08, 1.26),
            ("stones", 243, 430, 0.27, 1.27),
            ("tower", 590, 561, 0.13, 1.27),
            ("shelter", 99, 178, -0.23, 1.12),
            ("croft", 596, 814, -0.25, 1.13),
            ("pylon", 618, 392, 0.05, 1.15),
        ],
    ),
    "rail": (
        [(-78, 432), (135, 399), (249, 423), (350, 546), (483, 569), (586, 510), (745, 547), (800, 706)],
        [(353, 328, 162, 159), (49, 819, 107, 188), (616, 786, 138, 164), (133, 111, 128, 133)],
        [(-145, 99), (173, 201), (278, 198), (392, 343), (580, 231), (652, 197), (802, 192)],
        [
            ("croft", 158, 247, 0.14, 1.04),
            ("shelter", 611, 159, -0.36, 1.15),
            ("stones", 470, 759, 0.14, 1.26),
            ("tower", 660, 444, 0.31, 0.94),
            ("van", 318, 797, -0.51, 1.3),
            ("pylon", 501, 356, 0.04, 1.18),
        ],
    ),
    "summit": (
        [
            (-116, 909),
            (114, 783),
            (298, 752),
            (422, 660),
            (427, 541),
            (321, 375),
            (398, 259),
            (601, 321),
            (834, 408),
        ],
        [
            (349, 461, 203, 133),
            (124, 258, 161, 140),
            (557, 686, 100, 135),
            (545, 198, 135, 114),
            (112, 835, 121, 127),
        ],
        [(-87, 365), (145, 319), (233, 387), (284, 190), (513, 96), (694, 148), (796, 151)],
        [
            ("croft", 80, 235, 0.11, 1.25),
            ("croft", 645, 257, -0.13, 1.17),
            ("stones", 98, 552, 0.4, 1.32),
            ("pylon", 226, 785, 0.06, 0.97),
            ("pylon", 523, 796, 0.38, 1),
            ("tower", 488, 374, 0.04, 1.48),
            ("shelter", 387, 173, -0.24, 0.97),
        ],
    ),
}

# Maps are specified as terrestrial profiles. Site keys come directly from the game.
LEVELS = [-77, -40, -21, -10, -4, 0, 8, 18, 34, 52, 76, 101, 128, 152, 179, 208, 235]
HEIGHT = [-1, -0.86, -0.7, -0.46, -0.34, -0.22, 4, 9, 14, 22, 31, 42, 54, 67, 81, 96, 112, 128]
COLOURS = {
    "tees": "123349 153e54 17485b 1f5968 327782 70aca8 96866b 667770 496961 3c6058 537960 6f895f 87935d a89d66 b7a973 c9ad76 c9ad76 b4b99c",
    "pennines": "153951 194052 174456 28505f 42737a 69918e 88765e 708961 5e8253 73965a 647b53 747649 916555 895a56 9e7457 727877 979780 b2b3a5",
    "cymru": "103650 0e4965 165c76 197086 33909c 95cec1 d4af78 a7a372 6b935e 477c59 438371 5f996e 72a263 84ab71 99b678 bbc68b d0bf92 bcc9bb",
    "highlands": "112d49 173655 1e4660 25556c 3a7786 7299ae 6b6c72 516460 395b58 385451 556855 6e6261 72556b 7d6778 7b808e 888da1 b5c4cc e0eced",
}
SIDES = ["293d48", "3c4850", "475155", "4c595c", "3a4c51", "53605e"]


def cr(points, step):
    p = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1 : i + 3]
        n = max(2, ceil(hypot(c[0] - b[0], c[1] - b[1]) / step))
        for k in range(n):
            t = k / n
            out.append(
                tuple(
                    0.5
                    * (
                        2 * v
                        + (-u + w) * t
                        + (2 * u - 5 * v + 4 * w - r) * t * t
                        + (-u + 3 * v - 3 * w + r) * t * t * t
                    )
                    for u, v, w, r in zip(a, b, c, d)
                )
            )
    return out + [points[-1]]


def dist(x, y, p):
    return sqrt(min((x - a) ** 2 + (y - b) ** 2 for a, b in p))


def clip(tri, val, above):
    pts = []
    for i, a in enumerate(tri):
        b = tri[(i + 1) % len(tri)]
        if (a[2] >= val) == above:
            pts.append(a)
        if (a[2] >= val) != (b[2] >= val):
            t = (val - a[2]) / (b[2] - a[2])
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, val))
    return pts


def xyz(x, y, z):
    return x, (480 - y) / C, z


def render(app, m, region):
    idx = int(m["id"])
    rid = region["id"]
    coast = rid == "cymru"
    snow = rid == "highlands"
    moor = rid == "pennines"
    sc = app.setup(idx, samples=14, warm=0.88 if snow else 1.03)
    rng = random.Random(40247 + idx)
    river, peaks, road, props = PLANS[m["layout"]]
    path = cr(river, 26)
    road = cr(road, 7)
    mats = COLOURS[rid].split()

    def natural(x, y):
        v = idx * 101
        noise = (
            5 * sin(0.047 * x + 0.035 * y + v)
            + 4 * cos(0.066 * y - 0.027 * x)
            + 6 * sin(0.019 * y - 0.032 * x)
            + 1.6 * sin(0.173 * x + 0.08 * y)
        )
        hills = sum(amp * exp(-((x - a) ** 2 + (y - b) ** 2) / w**2) for a, b, amp, w in peaks)
        reach = dist(x, y, path)
        if coast:
            if idx == 7:
                land = max(
                    y - 762,
                    185 - x + 41 * cos(y * 0.018),
                    x - 605 + 31 * sin(y * 0.024),
                    131 - hypot(x - 375, y - 80),
                )
                land = max(land, 46 - abs(x - 514) - max(0, 304 - y))
            if idx == 8:
                land = max(
                    y - 740,
                    242 - x + 33 * cos(y * 0.013),
                    x - 524 + 74 * sin(0.009 * y),
                    146 - y - abs(x - 141) * 0.28,
                )
            if idx == 9:
                land = max(
                    y - 712,
                    121 - x + 40 * sin(0.015 * y),
                    x - 611 + 45 * sin(y * 0.014),
                    138 - hypot(x - 120, y - 161),
                    154 - hypot(x - 575, y - 156),
                )
            return min(27 + noise + 0.62 * hills, land * 0.7 + noise)
        width = ([0, 66, 49, 82, 23, 46, 20, 0, 0, 0, 61, 28, 38][idx]) * (
            1 + 0.2 * sin(x * 0.01 + y * 0.016)
        )
        if idx == 3:
            # A wide sea to the west of the headland and a sheltered inlet.
            reach = min(reach, abs(x - 350 - 60 * cos(0.012 * y)) if y > 250 else 999)
        h = (reach - width) * (0.75 if not moor else 0.85)
        high = 42 + noise + hills
        return min(high, h + noise * 0.66 + (0.37 if snow else 0.10) * hills)

    pads = []

    def fit(x, y, rad, h):
        z = HEIGHT[bisect(LEVELS, h)]
        pads.append((x, y + D * z, rad, h))
        return z

    for name, x, y, ty in m["sites"].values():
        h = 19 if ty == "tide" else 90 if ty == "peak" else max(24, natural(x, y))
        if h > 75:
            h = 89 if ty == "peak" else min(h, 114)
        fit(x, y, 42, h)
    for name, x, y, a, s in props:
        h = max(21, natural(x, y))
        if name in ["mill", "row", "works"]:
            h = min(h, 46)
        z = fit(x, y, (34 if name in ["row", "mill", "works"] else 21) * s, h)
        place(name, *xyz(x, y + D * z, z - 0.6), a, s)

    def ground(x, y):
        best = 1
        h = natural(x, y)
        ch = h
        for u, v, rad, plain in pads:
            ds = hypot(u - x, v - y)
            if ds < rad * 2.1:
                f = max(0, (ds - rad) / (rad * 1.1))
                if f < best:
                    ch = plain + (h - plain) * f
                    best = f
        return ch

    def surface(x, y):
        return HEIGHT[bisect(LEVELS, ground(x, y))]

    land = Geo()
    strata = Geo()

    def triangle(v):
        lo = bisect(LEVELS, min(p[2] for p in v))
        hi = bisect(LEVELS, max(p[2] for p in v))
        for b in range(lo, hi + 1):
            p = v
            if b > lo:
                p = clip(p, LEVELS[b - 1], True)
            if b < hi:
                p = clip(p, LEVELS[b], False)
            if len(p) < 3:
                continue
            z = HEIGHT[b]
            land.face([xyz(x, y, z) for x, y, _ in p], mats[b])
            if b > lo:
                pts = [q for q in p if q[2] == LEVELS[b - 1]]
                if len(pts) == 2:
                    (x, y, _), (u, t, _) = pts
                    e = HEIGHT[b - 1]
                    strata.face(
                        [xyz(x, y, z), xyz(u, t, z), xyz(u, t, e), xyz(x, y, e)],
                        rng.choice(SIDES) if b > 5 else mats[b],
                    )

    prev = None
    for j in range(84):
        row = []
        for i in range(60):
            x = -162 + i * 18 + (j % 2) * 9 + rng.uniform(-5, 5)
            y = -225 + j * 18 + rng.uniform(-5, 5)
            row.append((x, y, ground(x, y)))
            if i and prev:
                triangle([prev[i - 1], row[i - 1], row[i]])
                triangle([prev[i - 1], row[i], prev[i]])
        prev = row
    obj("Stacked contour tiles", land)
    obj("Exposed strata", strata)

    detail = Geo()

    def roadbed(points, width, mat, rail=False):
        elevations = [max(surface(x, y), 6) + 0.76 for x, y in points]

        def ramp(i):
            return max(z - abs(i - j) * 2.9 for j, z in enumerate(elevations))

        elev = [ramp(i) for i in range(len(points))]
        for i, ((x, y), (u, v)) in enumerate(pairwise(points)):
            a, b = elev[i], elev[i + 1]
            ang = atan2(-(v - y) / C, u - x)

            def side(k, t=0, start=(x, y, a), end=(u, v, b), ang=ang):
                x, y, a = start
                u, v, b = end
                return (
                    x + (u - x) * k - t * sin(ang),
                    (480 - y - (v - y) * k) / C + t * cos(ang),
                    a + (b - a) * k,
                )

            detail.face([side(0, -width), side(1, -width), side(1, width), side(0, width)], mat)
            if rail or elevations[i] < 7 or a > elevations[i] + 4:
                for t in (-width, width):
                    detail.tube(side(0, t), side(1, t), 0.87, "slate" if rail else "stone", n=4)
                if i % 3 == 0:
                    detail.cyl(x, (480 - y) / C, -2, width * 0.80, a + 2, "hull", n=6)
            if rail:
                for t in (-2.7, 2.7):
                    detail.tube(side(0, t), side(1, t), 0.72, "edge", n=4)
                detail.tube(side(0.5, -4.65), side(0.5, 4.65), 0.83, "wood", n=4)
            elif i % 3 == 0:
                detail.tube(side(0.15), side(0.85), 0.46, "plaster", n=4)

    roadbed(road, 5.7, "676361" if moor else "545858")
    other = []
    if idx in (5, 11):
        other = cr(
            [(-190, 526), (56, 563), (273, 564), (493, 466), (701, 423), (879, 463)]
            if idx == 5
            else [
                (-44, 1190),
                (101, 951),
                (291, 810),
                (297, 674),
                (178, 518),
                (232, 327),
                (124, 122),
                (55, -164),
            ],
            7,
        )
        roadbed(other, 7, "3d444a", True)
    water = Geo()
    for i in range(7300):
        x = rng.uniform(-100, 820)
        y = rng.uniform(-168, 1130)
        h = ground(x, y)
        if h < 0:
            w = rng.uniform(3, 16)
            d = rng.uniform(0.45, 1.3)
            col = rng.choice(["488e9f", "307182", "317189", "245e73", "75aeb1", "24516a"])
            if h > -14:
                col = rng.choice(["foam", "ice", "75aeb1"])
            water.face(
                [xyz(x - w, y, 0.01), xyz(x + w, y + d, 0.01), xyz(x + w * 0.21, y - d * 0.32, 0.01)], col
            )
    obj("Moving water · crests", water)
    boats = []
    for _ in range(260):
        x = rng.uniform(38, 685)
        y = rng.uniform(69, 923)
        if ground(x, y) > -23 or any(hypot(x - u, y - v) < 172 for u, v in boats) or dist(x, y, road) < 50:
            continue
        if not (coast or idx in [1, 2, 3, 10]):
            break
        if any(ground(x + 30 * cos(t * pi / 4), y + 24 * sin(t * pi / 4)) >= -4 for t in range(8)):
            continue
        a = rng.uniform(-1.4, 1.4)
        place("trawler", *xyz(x, y, 0), a, rng.uniform(0.72, 1.14))
        boats.append((x, y))
        for j in (-1, 1):
            detail.tube(
                xyz(x - 12 * cos(a), y + 12 * sin(a) * C, 0.01),
                xyz(x - 51 * cos(a + j * 0.3), y + 51 * sin(a + j * 0.3) * C, 0.01),
                0.95,
                "foam",
                0.09,
                4,
            )
        if len(boats) >= (4 if coast else 2):
            break
    for _ in range(900):
        x = rng.uniform(-100, 810)
        y = rng.uniform(-168, 1130)
        if dist(x, y, road) < 11 or (other and dist(x, y, other) < 12):
            continue
        if any((x - u) ** 2 + (y - v) ** 2 < (rad + 5) ** 2 for u, v, rad, p in pads):
            continue
        h = ground(x, y)
        if h < 1:
            continue
        z = HEIGHT[bisect(LEVELS, h)]
        if h > 130 and snow:
            place(
                "rock" + str(rng.randrange(5)), *xyz(x, y, z - 1), rng.random() * 6, rng.uniform(0.54, 1.52)
            )
        elif h < 13 or rng.random() < 0.19:
            place("rock" + str(rng.randrange(5)), *xyz(x, y, z - 2), rng.random() * 6, rng.uniform(0.39, 1.1))
        elif (
            sin(0.018 * x + 0.009 * y + idx * 0.21) + cos(0.031 * y - 0.006 * x) + 0.18 * cos(0.07 * x)
            > -0.34
        ):
            for j in range(rng.randrange(1, 5)):
                u = x + rng.uniform(-16, 16)
                v = y + rng.uniform(-16, 16)
                zz = surface(u, v)
                if zz < 4 or dist(u, v, road) < 10 or (other and dist(u, v, other) < 12):
                    continue
                kind = "snowpine" if snow and zz > 42 else rng.choice(["pine", "pine", "larch"])
                place(
                    kind, *xyz(u, v, zz - 1), rng.random() * 6, rng.uniform(0.49, 1.5 if not coast else 1.3)
                )
        else:
            for j in range(4):
                h1 = rng.uniform(1.1, 3.4)
                detail.cyl(
                    x + rng.uniform(-9, 9),
                    (480 - y) / C + rng.uniform(-8, 8),
                    z - 0.8,
                    1.7,
                    h1 + 1,
                    rng.choice(["moss", "b3ad68", "645e5b"]),
                    0.26,
                    n=4,
                )
    for name, x, y, ty in m["sites"].values():
        z = surface(x, y)
        p = next(
            (p for p in pads if p[0] == x and abs(p[1] - D * HEIGHT[bisect(LEVELS, p[3])] - y) < 0.15), None
        )
        if p:
            z = HEIGHT[bisect(LEVELS, p[3])]
        wx, wy, wz = xyz(x, y + z * D, z)
        detail.cyl(wx, wy, z - 2, 26, 3.45, "hull", 24, n=10)
        detail.cyl(wx, wy, z + 1.45, 24, 1.0, "tin", 23, n=10)
        if ty in ("source", "town"):
            ang = rng.uniform(-0.55, 0.55)
            place(
                "shelter" if ty == "source" else "cottage",
                wx + 35 * (1 if x < 360 else -1),
                wy + 9,
                wz - 0.65,
                ang,
                1.03,
            )
        elif ty in ("exposed", "peak"):
            for j in (-1, 1):
                place("rock0", wx + j * 29, wy + 8, wz - 1, j * 0.5, 1.3)
        elif ty == "safe":
            place("croft", wx - 29, wy + 6, wz - 0.5, 0.38, 0.86)
    if moor:
        for j in range(10):
            x = rng.uniform(-110, 822)
            y = rng.uniform(-160, 1090)
            a = rng.uniform(-0.7, 0.7)
            length = rng.randrange(8, 36)
            for k in range(length):
                x += 7 * cos(a)
                y += 7 * sin(a)
                if dist(x, y, road) < 12 or any((x - u) ** 2 + (y - v) ** 2 < 43**2 for u, v, _, _ in pads):
                    continue
                z = surface(x, y)
                if z > 6:
                    detail.box(*xyz(x, y, z + 1), 7, 2.9, 3.6, "8c9080" if moor else "697376", -a)
    if snow:
        # Folded corries. A broken lower snow line emphasises the steep facets.
        groups = {
            10: [(702, 373, 1.27), (35, 459, 0.84), (346, 860, 1.1), (591, 44, 0.95), (653, 981, 1.4)],
            11: [(42, 748, 1.22), (661, 867, 1.34), (647, 105, 0.95), (339, 61, 1.01), (25, 282, 0.92)],
            12: [
                (674, 596, 1.44),
                (33, 349, 1.17),
                (230, 145, 0.83),
                (60, 833, 1.11),
                (487, 971, 0.98),
                (680, 86, 1.31),
            ],
        }
        for x, y, size in groups[idx]:
            for dx, dy, scale in [(-56, 21, 0.48), (45, 26, 0.66), (0, 0, 1)]:
                xx = x + dx * size
                yy = y + dy * size
                zz = max(1, surface(xx, yy) - 6)
                w = 70 * size * scale
                h = 122 * size * scale
                ring = []
                for j in range(10):
                    a = j * TAU / 10
                    r = rng.uniform(0.74, 1.16)
                    ring.append((w * r * cos(a), w * r * sin(a), rng.uniform(0.37, 0.67)))
                peak = (-w * 0.21, w * 0.07, h)

                def q(v, t, centre=(xx, yy, zz), peak=peak, h=h):
                    xx, yy, zz = centre
                    return (
                        xx + v[0] * (1 - t) + peak[0] * t,
                        (480 - yy) / C + v[1] * (1 - t) + peak[1] * t,
                        zz - 27 + (h + 27) * t,
                    )

                for j, v in enumerate(ring):
                    u = ring[j - 1]
                    p1 = q(u, u[2])
                    p2 = q(v, v[2])
                    detail.face(
                        [q(u, 0), q(v, 0), p2, p1], rng.choice(["596481", "626984", "495671", "46516a"])
                    )
                    detail.face([p1, p2, q(u, 1)], rng.choice(["f4f7fc", "d6e3f1", "c8dbe7"]))
    obj("Roads, slate, fences and piers", detail)
    app.camera(0, 0, 0, 900, 1260, 1440, 2016, TILT)
    sc.camera.location.x = 360 * S
    if os.getenv("HOP_SAVE"):
        app.save(app.WORK / ("map_" + m["id"] + ".blend"))
    app.bake("map_" + m["id"])
