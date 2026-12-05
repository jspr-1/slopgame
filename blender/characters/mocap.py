"""Motion capture for the shared rig, retargeted from Quaternius' Universal Animation Library (CC0).

The source (third_party/quaternius_ual/UAL1_Standard.glb, in-place version) is a UE-style mannequin
in a T-pose; our rig rests with the arms down. Both face -Y with Z up in Blender, so every mapped bone
gets the source bone's world-space rotation relative to its rest, corrected by the fixed rotation that
turns the source rest direction into ours:

    D_ours(t) = W_src(t) @ W_src_rest^-1 @ R^-1        R = rotation from src rest dir to our rest dir

(R is identity for the hips, spine, neck and head, which rest upright in both). The pelvis travel is
scaled by the leg-length ratio; afterwards each clip is grounded (standing) or put on the chair seat.
"""
import math
import os

import bpy
from mathutils import Quaternion, Vector

import charlib as L

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(HERE, 'third_party', 'quaternius_ual', 'UAL1_Standard.glb')

# our bone <- source bone
MAP = {'hips': 'pelvis', 'spine': 'spine_02', 'chest': 'spine_03', 'neck': 'neck_01', 'head': 'Head'}
for s, t in (('L', 'l'), ('R', 'r')):
    MAP.update({
        'shoulder.' + s: 'clavicle_' + t, 'upper_arm.' + s: 'upperarm_' + t, 'forearm.' + s: 'lowerarm_' + t,
        'hand.' + s: 'hand_' + t, 'thigh.' + s: 'thigh_' + t, 'shin.' + s: 'calf_' + t, 'foot.' + s: 'foot_' + t,
        'toe.' + s: 'ball_' + t, 'thumb1.' + s: 'thumb_01_' + t, 'thumb2.' + s: 'thumb_02_' + t,
    })
    for f in ('index', 'middle', 'ring', 'pinky'):
        MAP['f_%s1.%s' % (f, s)] = '%s_01_%s' % (f, t)
        MAP['f_%s2.%s' % (f, s)] = '%s_02_%s' % (f, t)
FINGER_K = 0.55
UPRIGHT = {'hips', 'spine', 'chest', 'neck', 'head'}

CLIPS = ['Idle_Loop', 'Idle_Talking_Loop', 'Walk_Loop', 'Walk_Formal_Loop', 'Sitting_Idle_Loop', 'Sitting_Talking_Loop']
# the in-place walks cover 1.3 m per 40-frame cycle in the root-motion version of the same file
SRC_WALK = 1.3 / (40 / 30.0)

_DATA = None


def load(path=SOURCE, fps=30):
    """Import the source once, sample the clips we use into plain data, and remove it again."""
    global _DATA
    if _DATA is not None:
        return _DATA
    before_obj = set(bpy.data.objects)
    before = {k: set(getattr(bpy.data, k)) for k in ('meshes', 'armatures', 'actions', 'materials', 'images', 'collections')}
    sc = bpy.context.scene
    sc.render.fps = fps
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before_obj]
    arm = [o for o in new_objs if o.type == 'ARMATURE'][0]
    mw = arm.matrix_world
    srcs = set(MAP.values())
    rest = {}
    for b in arm.data.bones:
        if b.name in srcs:
            m = mw @ b.matrix_local
            rest[b.name] = (m.to_quaternion(), (mw @ b.head_local), (mw @ b.tail_local))
    clips = {}
    for name in CLIPS:
        act = bpy.data.actions[name]
        arm.animation_data.action = act
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        frames = []
        for f in range(f0, f1):
            sc.frame_set(f)
            fr = {}
            for n in srcs:
                pb = arm.pose.bones[n]
                m = mw @ pb.matrix
                fr[n] = (m.to_quaternion(), m.translation.copy())
            frames.append(fr)
        clips[name] = frames
    # clean up everything the import added
    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for k, old in before.items():
        coll = getattr(bpy.data, k)
        for d in list(coll):
            if d not in old:
                coll.remove(d)
    _DATA = {'rest': rest, 'clips': clips}
    return _DATA


def _ratio(data):
    src = (data['rest']['thigh_l'][1] - data['rest']['thigh_l'][2]).length + (data['rest']['calf_l'][1] - data['rest']['calf_l'][2]).length
    h, t, _ = L.BONES['thigh.L']
    h2, t2, _ = L.BONES['shin.L']
    return ((t - h).length + (t2 - h2).length) / src


def walk_speed():
    return SRC_WALK * _ratio(load())


def _align(data):
    """R per our bone: source rest direction -> our rest direction (identity for the upright chain)."""
    out = {}
    for b, s in MAP.items():
        if b in UPRIGHT:
            out[b] = Quaternion()
            continue
        _, sh, st = data['rest'][s]
        h, t, _ = L.BONES[b]
        out[b] = (st - sh).normalized().rotation_difference((t - h).normalized())
    return out


_ALIGN = None


def mirror_q(q):
    return Quaternion((q.w, q.x, -q.y, -q.z))


def frame_count(clip):
    return len(load()['clips'][clip])


def apply(pose, clip, ph, mirror=False):
    """Fill pose (animations.Pose) with the retargeted clip at phase ph (0..1, looping)."""
    global _ALIGN
    data = load()
    if _ALIGN is None:
        _ALIGN = _align(data)
    frames = data['clips'][clip]
    n = len(frames)
    x = (ph % 1.0) * n
    i0 = int(math.floor(x)) % n
    i1 = (i0 + 1) % n
    u = x - math.floor(x)
    k = _ratio(data)
    D = {}
    for b, s in MAP.items():
        sb = s
        if mirror:
            sb = s[:-2] + ('_r' if s.endswith('_l') else '_l') if s.endswith(('_l', '_r')) else s
        q0, _ = frames[i0][sb]
        q1, _ = frames[i1][sb]
        if q0.dot(q1) < 0:
            q1 = -q1
        wq = q0.slerp(q1, u)
        rq = data['rest'][sb][0]
        d = wq @ rq.inverted()
        if mirror:
            d = mirror_q(d)
        D[b] = d @ _ALIGN[b].inverted()
    # world deltas -> rotations relative to the parent's motion
    for b in L.ORDER:
        par = L.BONES[b][2]
        if b not in D:
            D[b] = D.get(par, Quaternion()) if par else Quaternion()
            continue
        dp = D.get(par, Quaternion()) if par else Quaternion()
        q = dp.inverted() @ D[b]
        if b.startswith(('f_', 'thumb')):
            # the mannequin rests its hands in loose fists; ours read better half open
            q = Quaternion().slerp(q, FINGER_K)
        pose.set(b, q)
    p0 = frames[i0]['pelvis'][1].lerp(frames[i1]['pelvis'][1], u)
    off = (p0 - data['rest']['pelvis'][1]) * k
    if mirror:
        off.x = -off.x
    pose.hips_off = off


def clip_stats(clip, mirror=False, samples=None):
    """Lowest ankle height and mean hips position over the clip (for grounding / seating)."""
    from animations import Pose
    n = samples or frame_count(clip)
    lo = 1e9
    hs = Vector()
    for f in range(n):
        p = Pose()
        apply(p, clip, f / n, mirror)
        D, H = p.fk()
        lo = min(lo, H['foot.L'].z, H['foot.R'].z)
        hs += H['hips']
    return lo, hs / n
