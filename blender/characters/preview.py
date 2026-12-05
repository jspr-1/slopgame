"""Cycles lineup of recipes for review renders."""
import math

import bpy
from mathutils import Vector

import charlib as L
import studio

SKIN = ['#f3c9a5', '#e3a982', '#c98b62', '#9c6644', '#6e4630']

RECIPES = [
    dict(head='head_A_open', hair='curly', top='top_hoodie_m', bottom='bottom_shorts', shoes='shoes_loafer', acc=['acc_watch'],
         col=dict(skin=SKIN[1], hair='#3b2a22', top='#a27a4e', bottom='#d9cbb8', shoe='#e8c13d', sole='#f4f1ea', shoe2='#e8c13d', trim='#2b2b2b', acc='#222222', metal='#c9c9c9')),
    dict(head='head_B_open', hair='ponytail', top='top_blazer_tee_f', bottom='bottom_trousers', shoes='shoes_flat', acc=['acc_glasses_square', 'acc_earrings'],
         col=dict(skin=SKIN[0], hair='#e0b96a', hair2='#d4a94e', top='#9fbad6', top2='#1d1d22', bottom='#9fbad6', shoe='#f2f2f2', sole='#e8e8e8', frame='#3a3a3a', gold='#e2b13c', trim='#1d1d22')),
    dict(head='head_A_open', hair='quiff', top='top_blazer_shirt_m', bottom='bottom_trousers', shoes='shoes_oxford', acc=['acc_bowtie', 'acc_watch'],
         col=dict(skin=SKIN[0], hair='#e8c77d', top='#2b3a5c', top2='#8fb3cf', bottom='#2b3a5c', shoe='#1c1c1c', sole='#2a2a2a', shoe2='#1c1c1c', tie='#151515', trim='#2a2a2a', trim2='#f0f0f0', acc='#1a1a1a', metal='#d8d8d8')),
    dict(head='head_B_closed', hair='bob', top='top_turtleneck_f', bottom='bottom_skirt_midi', shoes='shoes_sneaker', acc=[],
         col=dict(skin=SKIN[1], hair='#1f1d1f', top='#f2f2f4', bottom='#cfe0e3', shoe='#f2f2f2', sole='#2d2d2d', shoe2='#d8d8e0')),
    dict(head='head_C_closed', hair='short', top='top_shirt_m', bottom='bottom_jeans', shoes='shoes_sneaker', acc=['acc_lanyard', 'acc_belt'],
         col=dict(skin=SKIN[3], hair='#2a201c', top='#62b3d9', bottom='#3f5f86', shoe='#ffffff', sole='#c58b56', shoe2='#202020', trim='#f2f2f2', acc='#2f6fb0', paper='#ffffff', belt='#4a3426', metal='#d4b04a')),
    dict(head='head_B_open', hair='bun', top='top_cardigan_tee_f', bottom='bottom_skirt', shoes='shoes_boot', acc=['acc_earrings'],
         col=dict(skin=SKIN[4], hair='#e9c676', top='#e65a4b', top2='#1d1d22', bottom='#7a5a48', shoe='#222222', sole='#1a1a1a', gold='#e2b13c', trim='#f2e9d8')),
]


def hexlin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1.0,)


def mat(name, col, rough=0.62, extra=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = col
    b.inputs['Roughness'].default_value = rough
    if extra:
        extra(b)
    return m


def lineup(rig, objs, hides, out, argv):
    sc = bpy.context.scene
    for ob in objs.values():
        ob.hide_render = True
        ob.hide_viewport = True
    rig.hide_render = True
    studio.setup((2400, 1400) if len(RECIPES) > 3 else (1400, 1200), 48)
    pose = argv[argv.index('--pose') + 1] if '--pose' in argv else None
    n = len(RECIPES)
    gap = 0.62
    for i, r in enumerate(RECIPES):
        x = (i - (n - 1) / 2) * gap
        arm = rig.copy()
        arm.data = rig.data
        sc.collection.objects.link(arm)
        arm.location = (x, 0, 0)
        arm.rotation_euler = (0, 0, math.radians(float(argv[argv.index('--yaw') + 1]) if '--yaw' in argv else r.get('yaw', 0)))
        arm.hide_render = False
        if arm.animation_data:
            for tr in list(arm.animation_data.nla_tracks):
                arm.animation_data.nla_tracks.remove(tr)
        poses = argv[argv.index('--poses') + 1].split(',') if '--poses' in argv else None
        pz = poses[i % len(poses)] if poses else pose
        if pz:
            nm, _, fr = pz.partition('@')
            arm.animation_data_create()
            act = bpy.data.actions[nm]
            arm.animation_data.action = act
            if act.slots:
                arm.animation_data.action_slot = act.slots[0]
            fr = int(fr or 0)
            # bake the pose: evaluate at that frame by offsetting the action via NLA-free time shift
            arm['frame'] = fr
        names = ['body_neck', 'body_hands', r['head'], 'hair_' + r['hair'] if r['hair'] else None, r['top'], r['bottom'], r['shoes']] + r.get('acc', [])
        names = [nm for nm in names if nm]
        hidden = set()
        for nm in names:
            hidden.update(hides.get(nm, []))
        for b in ('body_arms', 'body_legs'):
            if b not in hidden:
                names.append(b)
        cols = r['col']
        mats = {}
        for key in ['skin', 'hair', 'hair2', 'top', 'top2', 'bottom', 'shoe', 'sole', 'shoe2', 'trim', 'trim2', 'tie', 'acc', 'acc2', 'metal', 'gold', 'frame', 'paper', 'belt']:
            c = cols.get(key, {'hair2': cols.get('hair', '#333333'), 'trim2': '#eeeeee', 'acc2': cols.get('acc', '#333333'), 'gold': '#e2b13c', 'metal': '#cccccc',
                               'frame': '#333333', 'paper': '#ffffff', 'belt': '#3b2a20', 'tie': '#202020'}.get(key, '#888888'))
            rough = {'skin': 0.55, 'hair': 0.5, 'hair2': 0.5, 'metal': 0.25, 'gold': 0.25, 'shoe': 0.45}.get(key, 0.78)
            mats[key] = mat('%s_%d' % (key, i), hexlin(c), rough,
                            (lambda b: (b.inputs['Metallic'].__setattr__('default_value', 1.0))) if key in ('metal', 'gold') else None)
        mats['brow'] = mat('brow_%d' % i, hexlin(cols.get('brow', cols.get('hair', '#222222'))), 0.6)
        if cols.get('hair', '#000000').lower() > '#a0':
            mats['brow'] = mat('browd_%d' % i, tuple(c * 0.6 for c in hexlin(cols['hair'])[:3]) + (1,), 0.6)
        mats['eye'] = mat('eye_%d' % i, (0.004, 0.004, 0.005, 1), 0.12)
        mats['eye_hl'] = mat('ehl_%d' % i, (1, 1, 1, 1), 0.3, lambda b: b.inputs['Emission Strength'].__setattr__('default_value', 0.0))
        mats['mouth'] = mat('mouth_%d' % i, hexlin('#5a2020'), 0.5)
        mats['teeth'] = mat('teeth_%d' % i, hexlin('#ffffff'), 0.3)
        mats['tongue'] = mat('tongue_%d' % i, hexlin('#d9726a'), 0.5)
        mats['lens'] = mat('lens_%d' % i, (0.9, 0.95, 1.0, 1), 0.05, lambda b: b.inputs['Alpha'].__setattr__('default_value', 0.18))
        for nm in names:
            src = objs.get(nm)
            if src is None:
                print('missing part', nm)
                continue
            ob = src.copy()
            sc.collection.objects.link(ob)
            ob.hide_render = False
            ob.hide_viewport = False
            ob.parent = arm
            ob.modifiers['Armature'].object = arm
            for si, slot in enumerate(ob.material_slots):
                key = slot.material.name.split('.')[0] if slot.material else None
                slot.link = 'OBJECT'
                if key in mats:
                    slot.material = mats[key]
    wide = n > 3
    if '--close' in argv:
        studio.camera((0, -3.2, 1.55), (0, 0, 1.45), lens=60)
    else:
        studio.camera((0, -7.6 if wide else -4.4, 1.25), (0, 0, 0.95), lens=55 if wide else 50)
    if '--frame' in argv:
        sc.frame_set(int(argv[argv.index('--frame') + 1]))
    # per-character frames: apply pose as static keys at frame 0
    for ob in sc.objects:
        if ob.type == 'ARMATURE' and 'frame' in ob.keys() and ob.animation_data and ob.animation_data.action:
            sc.frame_set(int(ob['frame']))
            mats = {pb.name: pb.matrix_basis.copy() for pb in ob.pose.bones}
            ob.animation_data.action = None
            for pb in ob.pose.bones:
                pb.matrix_basis = mats[pb.name]
    sc.frame_set(0)
    studio.render(out)
