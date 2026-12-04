"""Materials for the cargo kit. Names are what Godot sees (cargo_*); the hub and vehicle
scripts look some of them up by name (window glass glows at night, stripes take a fleet colour)."""
import os
import bpy
from textures import OUT as TEX_DIR, SCALE

# name: (base colour hex or texture name, roughness, metallic, emission strength)
SPEC = {
    # buildings
    "clad_ochre": ("tex:clad_ochre", 0.85, 0.0, 0),
    "clad_sage": ("tex:clad_sage", 0.6, 0.15, 0),
    "clad_silver": ("tex:clad_silver", 0.45, 0.35, 0),
    "clad_pale": ("tex:clad_pale", 0.5, 0.2, 0),
    "clad_cream": ("#ebe3cf", 0.85, 0.0, 0),
    "clad_teal": ("#24575c", 0.55, 0.1, 0),
    "brick_buff": ("tex:brick_buff", 0.9, 0.0, 0),
    "roof_metal": ("tex:roof_metal", 0.5, 0.3, 0),
    "trim_white": ("#f1efe8", 0.7, 0.0, 0),
    "trim_dark": ("#3b4048", 0.5, 0.2, 0),
    "frame_teal": ("#1d3f45", 0.45, 0.2, 0),
    "timber": ("#c08a4a", 0.75, 0.0, 0),
    "timber_dark": ("#7b5532", 0.8, 0.0, 0),
    "concrete": ("#cbc8c0", 0.92, 0.0, 0),
    "plinth": ("#a9a69f", 0.92, 0.0, 0),
    "apron": ("tex:apron", 0.95, 0.0, 0),
    "gravel": ("tex:gravel", 1.0, 0.0, 0),
    "paving": ("tex:paving", 0.9, 0.0, 0),
    "kerb": ("#c4c3bf", 0.9, 0.0, 0),
    "asphalt": ("#5f6670", 0.95, 0.0, 0),
    "paint_white": ("#eeeeea", 0.8, 0.0, 0),
    "paint_yellow": ("#e7b52a", 0.7, 0.0, 0),
    "rubber": ("#26272b", 0.9, 0.0, 0),
    "shutter": ("tex:shutter", 0.55, 0.3, 0),
    "dock_seal": ("#2d2f34", 0.9, 0.0, 0),
    "solar": ("tex:solar", 0.25, 0.4, 0),
    "steel": ("#9aa1aa", 0.35, 0.7, 0),
    "glass": ("#5d7684", 0.08, 0.3, 0),           # windows (glow at night in game)
    "backing": ("#2b2f36", 0.9, 0.0, 0),          # dark panel behind upper / closed windows
    "lamp": ("#fff4dc", 0.4, 0.0, 2.0),
    "lawn": ("#7fae57", 1.0, 0.0, 0),
    "leaf": ("#5f9a4a", 0.9, 0.0, 0),
    "leaf_dark": ("#3f7a45", 0.9, 0.0, 0),
    "bark": ("#6d5038", 0.9, 0.0, 0),
    "stone": ("#a3a19c", 0.9, 0.0, 0),
    "pallet": ("#c9a46a", 0.9, 0.0, 0),
    "crate": ("#b98a52", 0.9, 0.0, 0),
    "wrap": ("#dfe6e9", 0.4, 0.0, 0),
    # office interior
    "office_floor": ("#c9b796", 0.7, 0.0, 0),
    "office_wall": ("#efebe2", 0.9, 0.0, 0),
    "desk": ("#a8794a", 0.6, 0.0, 0),
    "desk_top": ("#e6dfd2", 0.5, 0.0, 0),
    "fabric": ("#3f5a73", 0.95, 0.0, 0),
    "screen": ("#1d2633", 0.2, 0.0, 0.6),
    "map_board": ("tex:map_board", 0.8, 0.0, 0),
    "plant_pot": ("#d9d2c6", 0.8, 0.0, 0),
    # vehicles
    "paint_ochre": ("#d6a032", 0.35, 0.1, 0),
    "paint_sage": ("#8aa070", 0.38, 0.1, 0),
    "paint_slate": ("#566a92", 0.38, 0.1, 0),
    "paint_teal": ("#1f5052", 0.32, 0.15, 0),
    "box_white": ("#f0efe9", 0.45, 0.0, 0),
    "trailer_pale": ("#ece9df", 0.45, 0.0, 0),
    "curtain": ("tex:curtain", 0.85, 0.0, 0),
    "stripe_cream": ("#f4ecd2", 0.4, 0.0, 0),     # twin stripe on dark bodies
    "stripe_green": ("#5a8a5e", 0.4, 0.0, 0),     # twin stripe on white boxes
    "vglass": ("#2a3a46", 0.06, 0.4, 0),
    "chassis": ("#2f3237", 0.6, 0.3, 0),
    "bumper": ("#4a4e55", 0.55, 0.2, 0),
    "tyre": ("#232427", 0.9, 0.0, 0),
    "rim": ("#c2c6cc", 0.3, 0.7, 0),
    "headlight": ("#fff8e6", 0.1, 0.0, 1.0),
    "taillight": ("#c8342c", 0.3, 0.0, 0.6),
    "amber": ("#f2a31b", 0.3, 0.0, 1.2),
    "grille": ("#2c2f34", 0.6, 0.3, 0),
}


def hexcol(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # sRGB -> linear for the node colour
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1.0,)


def make_all():
    mats = {}
    for name, (col, rough, metal, emit) in SPEC.items():
        m = bpy.data.materials.new("cargo_" + name)
        m.use_nodes = True if hasattr(m, "use_nodes") else None
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if col.startswith("tex:"):
            tex = col[4:]
            img = bpy.data.images.load(os.path.join(TEX_DIR, tex + ".png"), check_existing=True)
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = img
            nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
            base = (1, 1, 1, 1)
        else:
            base = hexcol(col)
            bsdf.inputs["Base Color"].default_value = base
        if emit > 0:
            bsdf.inputs["Emission Color"].default_value = base
            bsdf.inputs["Emission Strength"].default_value = emit
        m.diffuse_color = base
        mats[name] = m
    return mats


def uv_scales():
    """Geo uv scale per material: textures cover SCALE metres."""
    out = {}
    for name, (col, *_r) in SPEC.items():
        if col.startswith("tex:"):
            out[name] = 1.0 / SCALE.get(col[4:], 1.0)
    return out
