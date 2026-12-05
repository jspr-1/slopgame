"""Village Mayors - modular characters, modelled from script (Blender, headless).

    python3 build_characters.py -- <out_dir> [--preview <png> [recipes...]] [--only <part,...>]

Builds one shared skeleton ("Rig") and every swappable part skinned to it:
    body_*     neck, torso, arms, hands, legs (garments hide the pieces they cover)
    head_*     head shape A/B/C x mouth open/closed, with eyes, brows, nose and ears
    hair_*     short, quiff, curly, messy, buzz, bob, long, ponytail, bun, pixie
    top_*      tee, longsleeve, turtleneck, sweater, shirt, polo, hoodie, blazer, cardigan, camp (m/f fits)
    bottom_*   trousers, jeans, wide, joggers, shorts, skirt, skirt_midi
    shoes_*    sneaker, runner, oxford, loafer, boot, workboot, flat
    acc_*      glasses, earrings, watch, belt, bowtie, lanyard, cap, beanie, bucket hat, folder
plus the animations (animations.py), and writes characters.glb and parts.json (slot, materials,
which body pieces each part hides) into <out_dir>. Godot assembles a character from a recipe by
keeping one part per slot and colouring the material slots (scripts/characters/character.gd).
"""
import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import charlib as L  # noqa: E402
import parts_body as PB  # noqa: E402
import parts_clothes as PC  # noqa: E402
import parts_shoes as PS  # noqa: E402
import parts_hair as PH  # noqa: E402
import parts_acc as PA  # noqa: E402

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.abspath('out')
PREVIEW = argv[argv.index('--preview') + 1] if '--preview' in argv else None
OUT_GD = os.path.abspath(argv[argv.index('--gd') + 1]) if '--gd' in argv else None

bpy.ops.wm.read_factory_settings(use_empty=True)
L.define_skeleton()

TOPS_M = ['tee', 'longsleeve', 'turtleneck', 'sweater', 'shirt', 'shirt_short', 'polo', 'hoodie', ('blazer', 'shirt'),
          ('blazer', 'tie'), ('blazer', 'tee'), ('camp', 'tee')]
TOPS_F = ['tee', 'longsleeve', 'turtleneck', 'sweater', 'shirt', 'hoodie', ('blazer', 'tee'), ('blazer', 'shirt'), ('cardigan', 'tee'),
          ('camp', 'tee')]
BOTTOMS = ['trousers', 'jeans', 'wide', 'joggers', 'shorts', 'skirt', 'skirt_midi']
SHOES = list(PS.STYLES.keys())
HEAD_SCALE = 1.17
HAIRS = ['short', 'quiff', 'curly', 'messy', 'buzz', 'bob', 'long', 'ponytail', 'bun', 'pixie']


def build_all(only=None):
    parts = {}
    hides = {}

    def want(n):
        return only is None or any(n.startswith(o) for o in only)
    for fit in ('m',):
        for n, p in PB.build_body(fit).items():
            parts[n] = p
    parts['body_torso_f'] = PB.build_body('f')['body_torso_f']
    head_surf = None
    for v in ('A', 'B', 'C'):
        for m in ('open', 'closed'):
            p, surf = PB.build_head(v, m)
            if v == 'A' and m == 'open':
                head_surf = surf
            if want(p.name):
                parts[p.name] = p
    PH.init(head_surf)
    PB.HEAD_SURF = head_surf
    for h in HAIRS:
        if want('hair_' + h):
            parts['hair_' + h] = PH.build_hair(h)
    for fit, tops in (('m', TOPS_M), ('f', TOPS_F)):
        for t in tops:
            kind, inner = (t, None) if isinstance(t, str) else t
            nm = 'top_%s%s_%s' % (kind, ('_' + inner) if inner else '', fit)
            if want(nm):
                p, hd = PC.build_top(kind, fit, inner)
                parts[p.name] = p
                hides[p.name] = hd
    for b in BOTTOMS:
        if want('bottom_' + b):
            p, hd = PC.build_bottom(b)
            parts[p.name] = p
            hides[p.name] = hd
    for s in SHOES:
        if want('shoes_' + s):
            parts['shoes_' + s] = PS.build_shoes(s)
    for p in PA.build_all(PH):
        if want(p.name):
            parts[p.name] = p
    # the references carry big heads: scale everything that rides the head about the jaw hinge
    piv = L.V((0, 0.01, 1.50))
    for n, p in parts.items():
        if n.startswith(('head_', 'hair_', 'acc_glasses', 'acc_earrings', 'acc_beanie', 'acc_cap', 'acc_bucket')):
            p.verts = [piv + (v - piv) * HEAD_SCALE for v in p.verts]
    return parts, hides


def main():
    only = None
    if '--only' in argv:
        only = argv[argv.index('--only') + 1].split(',')
    parts, hides = build_all(only)
    rig = L.make_armature('Rig')
    col = bpy.context.scene.collection
    objs = {}
    for n, p in parts.items():
        objs[n] = p.build(rig, col)
    import animations
    animations.build(rig)
    if PREVIEW:
        import preview
        preview.lineup(rig, objs, hides, PREVIEW, argv)
        return
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for n, p in parts.items():
        meta[n] = {'slot': p.slot, 'materials': p.mats, 'hides': hides.get(n, []), 'tris': sum(len(f[0]) - 2 for f in p.faces)}
        if n.startswith('top_'):
            # lowest point of the body of the top (not the sleeves): bottoms are cut away above it in game
            meta[n]['hem'] = round(min(v.z for v in p.verts if abs(v.x) < 0.1 and v.z > 0.6), 4)
    with open(os.path.join(OUT, 'parts.json'), 'w') as f:
        json.dump(meta, f, indent=1, sort_keys=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'characters.glb'), export_format='GLB',
                              export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
                              export_yup=True, export_apply=False, export_materials='EXPORT',
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=True)
    # the same catalogue as GDScript, so the game needs no JSON at run time
    gd = OUT_GD if OUT_GD else None
    if gd:
        import animations
        lines = ['class_name CharacterParts', '## Generated by blender/characters/build_characters.py - do not edit.', '',
                 'const WALK_SPEED := %.3f' % animations.WALK_SPEED, 'const SEAT_H := %.3f' % animations.SEAT_H, '', 'const PARTS := {']
        for n in sorted(meta):
            m = meta[n]
            extra = (', "hem": %.4f' % m['hem']) if 'hem' in m else ''
            lines.append('\t"%s": {"slot": "%s", "hides": %s%s},' % (n, m['slot'], json.dumps(m['hides']), extra))
        lines.append('}')
        with open(gd, 'w') as f:
            f.write('\n'.join(lines) + '\n')
    print('parts', len(parts), 'tris', sum(m['tris'] for m in meta.values()))


main()
