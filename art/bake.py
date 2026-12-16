"""blender -b -t 6 --factory-startup --python-exit-code 1 -P art/bake.py -- kit sprites 01 ... 12 title"""

import json
import os
import sys
from math import cos, radians, sin
from pathlib import Path

import bpy
from mathutils import Vector

SRC = Path(__file__).resolve().parent
ROOT = SRC.parent
OUT = ROOT / "game" / "art"
WORK = ROOT / ".work" / "render"
OUT.mkdir(exist_ok=True, parents=True)
WORK.mkdir(exist_ok=True, parents=True)
sys.path.insert(0, str(SRC))
from kit import MATS, MESHES, Geo, S, build, obj, place

args = sys.argv[sys.argv.index("--") + 1 :]
sc = bpy.context.scene


def setup(seed=42, samples=12, warm=1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global sc
    sc = bpy.context.scene
    MATS.clear()
    build()
    sc.render.engine = "CYCLES"
    if os.getenv("HOP_DEVICE", "CPU") != "CPU":
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = os.getenv("HOP_DEVICE")
        prefs.refresh_devices()
        for dev in prefs.devices:
            dev.use = dev.type == os.getenv("HOP_DEVICE")
        sc.cycles.device = "GPU"
    sc.cycles.samples = int(os.getenv("HOP_SAMPLES", samples))
    sc.cycles.seed = seed
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 3
    sc.cycles.diffuse_bounces = 2
    sc.cycles.use_adaptive_sampling = False
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    # Keep the authoring machine's paths out of PNG metadata, including
    # exports made just after saving an editable scene.
    sc.render.use_stamp_filename = False
    sc.render.use_stamp_hostname = False
    sc.render.resolution_percentage = 100
    sc.render.image_settings.compression = 36
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.exposure = -0.05
    sc.render.fps = 24
    sc.frame_end = 6
    world = bpy.data.worlds.new("Sky fill")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.39, 0.58, 0.93, 1)
    bg.inputs[1].default_value = 0.85
    sun("Late sun", (-0.93, 0.40, 1.03), 3.05 * warm, (1, 0.77, 0.52), 0.14)
    sun("Blue bounce", (0.23, -0.45, 0.52), 0.74, (0.42, 0.69, 1), 0.55)
    sc.use_nodes = True
    nt = sc.node_tree
    nt.nodes.clear()
    layers = nt.nodes.new("CompositorNodeRLayers")
    glare = nt.nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.inputs["Threshold"].default_value = 1.42
    glare.inputs["Strength"].default_value = 0.37
    glare.inputs["Size"].default_value = 0.21
    target = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(layers.outputs["Image"], glare.inputs[0])
    nt.links.new(glare.outputs[0], target.inputs[0])
    return sc


def sun(name, vec, energy, col, angle):
    data = bpy.data.lights.new(name, "SUN")
    data.energy = energy
    data.color = col
    data.angle = angle
    o = bpy.data.objects.new(name, data)
    sc.collection.objects.link(o)
    o.rotation_euler = Vector(vec).to_track_quat("Z", "Y").to_euler()
    return o


def camera(x, y, z, width, height, w, h, tilt=38, dist=2800):
    """Orthographic view, tilt measured from vertical. Scale is on longest axis."""
    cam = sc.camera
    if cam is None:
        cam = bpy.data.objects.new("Chart camera", bpy.data.cameras.new("Orthographic"))
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(width, height) * S
    cam.data.clip_start = 0.01
    cam.data.clip_end = 2000
    a = radians(tilt)
    cam.location = Vector((x, y - dist * sin(a), z + dist * cos(a))) * S
    cam.rotation_euler = (a, 0, 0)
    sc.render.resolution_x = w
    sc.render.resolution_y = h


def bake(name, proof=False):
    path = WORK if proof or os.getenv("HOP_PROOF") else OUT
    sc.render.filepath = str(path / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    print("Baked", sc.render.filepath, flush=True)


def save(path):
    bpy.context.preferences.filepaths.save_version = 0
    # The Shading workspace opens an embedded file browser at the OS
    # home directory by default. A relative folder travels with the kit.
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"//"
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True, copy=True)


def kit():
    setup()
    for index, key in enumerate(MESHES):
        if key == "rotor":
            continue
        x = (index % 6 - 2.5) * 121
        y = (2 - index // 6) * 154
        place(key, x, y, 0, -0.29 if key != "blackout" else 0)
        obj("Plinth", Geo().cyl(0, 0, -6, 50, 6, "hull", n=8), x, y)
    camera(0, -70, 38, 800, 810, 1200, 1215, 55)
    save(SRC / "Harbour.blend")
    bake("kit", True)


def sprites():
    setup(samples=24, warm=1.15)
    for key, w, z, tilt, yaw in [
        ("relay", 73, 21, 53, -0.28),
        ("peak", 73, 21, 53, -0.31),
        ("safe", 73, 21, 53, -0.35),
        ("guest", 73, 21, 53, -0.24),
        ("cutter", 104, 27, 57, -0.11),
        ("tower", 134, 51, 55, 0.1),
        ("blackout", 85, 33, 79, 0.08),
        ("storm", 77, 15, 60, -0.14),
        ("mast", 140, 54, 56, -0.2),
        ("van", 42, 7, 48, -0.39),
        ("lighthouse", 90, 32, 53, 0.27),
        ("trawler", 58, 14, 45, 0.19),
    ]:
        o = place(key, a=yaw)
        camera(0, 0, z, w, w, 320, 320, tilt)
        if key == "cutter":
            for f in range(1, 7):
                sc.frame_set(f)
                bake(f"cutter{f}")
        else:
            bake(key)
        for child in list(o.children):
            bpy.data.objects.remove(child, do_unlink=True)
        bpy.data.objects.remove(o, do_unlink=True)


def run():
    if "kit" in args:
        kit()
    if "sprites" in args:
        sprites()
    if "title" in args or "icon" in args:
        import cover

        if "title" in args:
            cover.title(sys.modules[__name__])
        if "icon" in args:
            cover.icon(sys.modules[__name__])
    for r in json.loads((ROOT / "game/campaign/index.json").read_text()):
        pack = json.loads((ROOT / "game/campaign" / (r + ".json")).read_text())
        for m in pack["missions"]:
            if m["id"] in args or "maps" in args:
                import chart

                chart.render(sys.modules[__name__], m, pack)


run()
