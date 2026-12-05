"""Animations for the shared rig, authored procedurally.

Poses are written as rotations in the rest pose's armature axes (X = character's left, -Y = forward,
Z = up), each applied on top of its parent's motion, then converted to bone-local quaternions. A small
forward-kinematics model of the rig lets legs and arms be placed by two-bone IK, so feet stay planted
in the walk and hands land on the keyboard, the hip or the small of the back.

Clips (30 fps, all loop except Wave):
    Idle, IdleB      standing, breathing, a little weight shift and a look around
    Walk             1.0 m/s, feet planted (WALK_SPEED in metres per second, exported in parts.json)
    Talk             left hand on the hip, right hand gesturing, nods
    HandsBack        standing guard with hands clasped behind the back
    Sit, SitType     seated (hips over the chair seat, origin at the seat centre on the floor)
    Wave             a friendly wave with the right hand
"""
import math

import bpy
from mathutils import Matrix, Quaternion, Vector

import charlib as L
from charlib import V, smooth, lerp

FPS = 30
WALK_SPEED = 1.0
SEAT_H = 0.53          # top of the City Hall task chairs above the floor


def R(axis, deg):
    return Quaternion(V(axis), math.radians(deg))


def mirror_q(q):
    """Mirror a rest-axes rotation across the YZ plane (left <-> right)."""
    return Quaternion((q.w, q.x, -q.y, -q.z))


class Pose:
    def __init__(self):
        self.q = {}                    # bone -> rotation (rest armature axes, relative to parent motion)
        self.hips_off = V((0, 0, 0))

    def set(self, b, q):
        self.q[b] = q

    def rot(self, b, *qs):
        q = self.q.get(b, Quaternion())
        for k in qs:
            q = k @ q
        self.q[b] = q

    def both(self, b, q):
        """Set .L with q and .R with the mirror."""
        self.q[b + '.L'] = q
        self.q[b + '.R'] = mirror_q(q)

    # forward kinematics: world (armature space) delta rotation and head position of every bone
    def fk(self):
        D = {}
        H = {}
        for n in L.ORDER:
            h, t, par = L.BONES[n]
            q = self.q.get(n, Quaternion())
            if par is None:
                D[n] = q
                H[n] = h.copy()
            else:
                D[n] = D[par] @ q
                H[n] = H[par] + D[par] @ (h - L.BONES[par][0])
            if n == 'hips':
                H[n] = H[n] + self.hips_off
        return D, H


def two_bone(S, T, l1, l2, pole):
    d = T - S
    D = d.length
    D = min(max(D, abs(l1 - l2) + 1e-4), l1 + l2 - 1e-4)
    dn = d.normalized()
    a = math.acos(max(-1.0, min(1.0, (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D))))
    side = (pole - dn * pole.dot(dn)).normalized()
    E = S + (dn * math.cos(a) + side * math.sin(a)) * l1
    Tn = S + dn * D
    return E, Tn


def solve_limb(pose, b1, b2, target, pole, twist_bone=None, palm=None, palm_rest=None):
    """Point b1/b2 so b2's tail reaches target with the joint toward pole."""
    D, H = pose.fk()
    par = L.BONES[b1][2]
    Dp = D[par]
    S = H[b1]
    h1, t1, _ = L.BONES[b1]
    h2, t2, _ = L.BONES[b2]
    l1, l2 = (t1 - h1).length, (t2 - h2).length
    E, T = two_bone(S, V(target), l1, l2, V(pole))
    r1 = (Dp @ (t1 - h1)).normalized()
    want1 = (E - S).normalized()
    W1 = r1.rotation_difference(want1) @ Dp           # world delta of b1
    q1 = Dp.inverted() @ W1
    pose.set(b1, q1)
    r2 = (W1 @ (t2 - h2)).normalized()
    want2 = (T - E).normalized()
    W2 = r2.rotation_difference(want2) @ W1
    if palm is not None:
        # twist the lower bone about its own axis so the rest palm normal turns toward `palm`
        n = W2 @ V(palm_rest)
        ax = want2
        n_p = (n - ax * n.dot(ax)).normalized()
        p_p = (V(palm) - ax * V(palm).dot(ax)).normalized()
        ang = math.atan2(ax.dot(n_p.cross(p_p)), n_p.dot(p_p))
        W2 = Quaternion(ax, ang) @ W2
    q2 = W1.inverted() @ W2
    pose.set(b2, q2)
    return W2


def leg_ik(pose, s, ankle, foot_pitch=0.0, toe_bend=0.0):
    sd = 'L' if s > 0 else 'R'
    pole = V((s * 0.04, -1.0, 0.0))
    W2 = solve_limb(pose, 'thigh.' + sd, 'shin.' + sd, ankle, pole)
    # foot: undo the leg's swing so the sole stays level, then pitch it
    want = R((1, 0, 0), foot_pitch)
    pose.set('foot.' + sd, W2.inverted() @ want)
    pose.set('toe.' + sd, R((1, 0, 0), toe_bend))


def arm_ik(pose, s, target, pole, palm, wrist=None, pole_dir=None):
    """pole: legacy point-ish hint (tuned by eye for the standing clips); pole_dir: the true direction
    the elbow should point, from the shoulder."""
    sd = 'L' if s > 0 else 'R'
    if pole_dir is not None:
        pole = V(pole_dir)
    W2 = solve_limb(pose, 'upper_arm.' + sd, 'forearm.' + sd, target, pole, palm=palm, palm_rest=(-s, 0, 0))
    if wrist is not None:
        pose.set('hand.' + sd, wrist)


def fingers(pose, s, curl, spread=0.0, thumb=0.0):
    """curl in degrees for each finger joint (palm-ward), per finger optional."""
    sd = 'L' if s > 0 else 'R'
    for i, f in enumerate(('index', 'middle', 'ring', 'pinky')):
        c = curl[i] if isinstance(curl, (list, tuple)) else curl
        ax = (0, s, 0)
        pose.set('f_%s1.%s' % (f, sd), R(ax, c) @ R((1, 0, 0), spread * (i - 1.5)))
        pose.set('f_%s2.%s' % (f, sd), R(ax, c * 1.2))
    pose.set('thumb1.' + sd, R((0, s, 0), thumb * 0.5) @ R((1, 0, 0), -thumb * 0.4))
    pose.set('thumb2.' + sd, R((0, s, 0), thumb * 0.6))


def relaxed_arms(pose, swing_l=0.0, swing_r=0.0, out=3.0, elbow=8.0):
    for s, sw in ((1, swing_l), (-1, swing_r)):
        sd = 'L' if s > 0 else 'R'
        up = R((1, 0, 0), -sw) @ R((0, 1, 0), -s * out)
        pose.set('upper_arm.' + sd, up)
        pose.set('forearm.' + sd, R((1, 0, 0), -(elbow + max(0.0, sw) * 0.6)))
        pose.set('hand.' + sd, R((0, 1, 0), s * 4.0))
        fingers(pose, s, 14.0, 2.0, 10.0)


# ------------------------------------------------------------------ action writing

def key_pose(rig, pose, frame):
    pb = rig.pose.bones
    for n in L.ORDER:
        b = rig.data.bones[n]
        C0 = b.matrix_local.to_3x3().to_quaternion()
        q = pose.q.get(n, Quaternion())
        local = C0.inverted() @ q @ C0
        p = pb[n]
        p.rotation_mode = 'QUATERNION'
        p.rotation_quaternion = local
        p.keyframe_insert('rotation_quaternion', frame=frame)
        if n == 'hips':
            p.location = C0.inverted() @ pose.hips_off
            p.keyframe_insert('location', frame=frame)


def make_action(rig, name, n_frames, fn, loop=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    last = n_frames if loop else n_frames - 1
    for f in range(0, last + 1):
        ph = (f % n_frames) / n_frames if loop else f / max(1, n_frames - 1)
        pose = Pose()
        fn(pose, ph)
        key_pose(rig, pose, f)
    act.frame_range = (0, last)
    # keep every action in the export: one NLA track each
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 0, act)
    rig.animation_data.action = None
    return act


# ------------------------------------------------------------------ clips

def breathe(pose, ph, k=1.0):
    b = math.sin(ph * 2 * math.pi)
    pose.rot('chest', R((1, 0, 0), 1.2 * k * b))
    pose.rot('neck', R((1, 0, 0), -0.8 * k * b))
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        pose.rot('shoulder.' + sd, R((0, 1, 0), -s * 1.2 * k * b))


def stand_legs(pose, sway=0.0, knee=2.0):
    """Feet planted at rest width; the hips move and the legs follow by IK."""
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        ank = L.bt('shin.' + sd).copy()
        leg_ik(pose, s, ank, 0.0)


def idle(pose, ph, variant=0):
    a = 2 * math.pi * ph
    sway = math.sin(a) * 0.012
    pose.hips_off = V((sway, 0.0, -0.004 - 0.002 * math.cos(2 * a)))
    pose.set('hips', R((0, 1, 0), -math.sin(a) * 1.6) @ R((0, 0, 1), math.sin(a) * 2.0))
    pose.set('spine', R((0, 1, 0), math.sin(a) * 1.0) @ R((1, 0, 0), 1.5))
    pose.set('chest', R((0, 1, 0), math.sin(a) * 0.8) @ R((0, 0, 1), -math.sin(a) * 1.5))
    look = math.sin(a + 0.6) * (9.0 if variant == 0 else 14.0)
    pose.set('neck', R((0, 0, 1), look * 0.4) @ R((1, 0, 0), -2.0))
    pose.set('head', R((0, 0, 1), look * 0.6) @ R((1, 0, 0), 2.5 + 2.0 * math.sin(2 * a)))
    breathe(pose, ph * 2)
    relaxed_arms(pose, 2.0 + math.sin(a) * 1.5, 2.0 - math.sin(a) * 1.5, out=4.0, elbow=10.0)
    stand_legs(pose)


def walk(pose, ph):
    """Left heel strikes at ph = 0, right at 0.5. The hips travel forward at WALK_SPEED (in place)."""
    T = WALK_N / FPS
    stride = WALK_SPEED * T
    stance = 0.6
    a = 2 * math.pi * ph
    pose.hips_off = V((math.sin(a) * 0.012, 0.0, -0.02 + 0.013 * math.cos(2 * a - 2 * 2 * math.pi * 0.3)))
    pose.set('hips', R((0, 0, 1), -math.cos(a) * 5.0) @ R((0, 1, 0), math.sin(a) * 2.5) @ R((1, 0, 0), -2.0))
    pose.set('spine', R((0, 0, 1), math.cos(a) * 3.0) @ R((1, 0, 0), 2.0))
    pose.set('chest', R((0, 0, 1), math.cos(a) * 4.5) @ R((0, 1, 0), -math.sin(a) * 1.5))
    pose.set('neck', R((0, 0, 1), -math.cos(a) * 2.5) @ R((1, 0, 0), -1.0))
    pose.set('head', R((0, 0, 1), -math.cos(a) * 2.0) @ R((1, 0, 0), 1.0 + 1.5 * math.cos(2 * a)))
    # arms swing against the legs
    sw = math.cos(a) * 16.0
    relaxed_arms(pose, -sw, sw, out=5.0, elbow=14.0)
    for s, off in ((1, 0.0), (-1, 0.5)):
        sd = 'L' if s > 0 else 'R'
        p = (ph - off) % 1.0
        rest_ank = L.bt('shin.' + sd)
        hx = rest_ank.x
        half = stride * stance / 2
        if p < stance:
            u = p / stance
            y = lerp(-half, half, u)                  # planted: slides back under the moving body
            lift = 0.0
            pitch = lerp(-12.0, 0.0, smooth(0.0, 0.18, u)) + lerp(0.0, 26.0, smooth(0.62, 1.0, u))
            heel = 0.075 * math.sin(math.radians(max(0.0, pitch))) * 1.4
            toe = -pitch * smooth(0.62, 1.0, u) if pitch > 0 else 0.0
            z = rest_ank.z + heel + 0.012 * smooth(0.0, 0.12, 0.12 - u) * 0
        else:
            u = (p - stance) / (1 - stance)
            e = 0.5 - 0.5 * math.cos(math.pi * u)
            y = lerp(half, -half, e)
            lift = 0.085 * math.sin(math.pi * min(1.0, u * 1.15)) ** 1.2
            pitch = lerp(26.0, -12.0, smooth(0.0, 0.9, u))
            toe = lerp(-20.0, 0.0, smooth(0.0, 0.5, u))
            z = rest_ank.z + lift + 0.02 * (1 - smooth(0.0, 0.3, u))
        # the hips are offset in y by nothing (in place); the ankle target is relative to the rest pose
        ank = V((hx + s * 0.004, rest_ank.y + y, z))
        leg_ik(pose, s, ank, -pitch * 0.0 + pitch, toe)


def talk(pose, ph):
    a = 2 * math.pi * ph
    idle(pose, ph * 0.5)
    pose.set('head', R((0, 0, 1), -6.0 + 4 * math.sin(a)) @ R((1, 0, 0), 3.0 + 4.0 * max(0.0, math.sin(3 * a))))
    # left hand on the hip, elbow out
    D, H = pose.fk()
    hip = H['hips'] + D['hips'] @ V((0.135, 0.0, 0.07))
    arm_ik(pose, 1, hip, H['upper_arm.L'] + V((0.6, 0.15, -0.45)), (-0.3, 0.2, -1.0), R((0, 1, 0), 25.0) @ R((1, 0, 0), -10))
    fingers(pose, 1, 20.0, 0.0, 30.0)
    # right hand: palm-up gestures in front of the chest
    g = math.sin(a * 2) * 0.03
    tgt = H['chest'] + D['chest'] @ V((-0.19 + g, -0.24, -0.07 + 0.04 * math.sin(a * 3 + 1)))
    arm_ik(pose, -1, tgt, H['upper_arm.R'] + V((-0.25, 0.3, -0.8)), (0.3, 0.0, 1.0), R((1, 0, 0), -15 + 8 * math.sin(a * 2)))
    fingers(pose, -1, 10.0, 3.0, 15.0)


def hands_back(pose, ph):
    idle(pose, ph)
    D, H = pose.fk()
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        tgt = H['hips'] + D['hips'] @ V((s * 0.035, 0.13, 0.05))
        arm_ik(pose, s, tgt, H['upper_arm.' + sd] + V((s * 0.5, 0.4, -0.3)), (s * 0.3, -1.0, 0.0), R((1, 0, 0), 10))
        fingers(pose, s, 40.0, 0.0, 30.0)


def wave(pose, ph):
    idle(pose, 0.0)
    a = 2 * math.pi * ph
    up = smooth(0.0, 0.18, ph) * smooth(1.0, 0.82, ph)
    D, H = pose.fk()
    sh = H['upper_arm.R']
    tgt = sh + V((-0.3, 0.0, 0.32)) * up + V((-0.03, -0.05, -0.55)) * (1 - up)
    arm_ik(pose, -1, tgt, sh + V((-0.7, 0.15, -0.35)), (0.0, -1.0, 0.0) if up > 0.3 else (1.0, 0.0, 0.0))
    pose.set('hand.R', R((0, 1, 0), 22.0 * math.sin(a * 4) * up))
    fingers(pose, -1, 4.0, 4.0, 5.0)
    pose.set('head', R((0, 0, 1), -8.0 * up) @ R((0, 1, 0), 5.0 * up))


def sit_base(pose, ph):
    a = 2 * math.pi * ph
    hip_z = SEAT_H + 0.075
    pose.hips_off = V((0, 0.02, hip_z - L.bh('hips').z - 0.012))
    pose.set('hips', R((1, 0, 0), 6.0))
    pose.set('spine', R((1, 0, 0), -2.0))
    pose.set('chest', R((1, 0, 0), -4.0 + 0.8 * math.sin(a)))
    pose.set('neck', R((1, 0, 0), 2.0))
    pose.set('head', R((1, 0, 0), 4.0) @ R((0, 0, 1), 4.0 * math.sin(a * 0.5)))
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        rest = L.bt('shin.' + sd)
        ank = V((rest.x + s * 0.02, -0.4, rest.z + 0.008))
        leg_ik(pose, s, ank, 0.0)


def sit(pose, ph):
    sit_base(pose, ph)
    D, H = pose.fk()
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        # hands resting on the thighs
        tgt = V((s * 0.11, -0.3, SEAT_H + 0.14))
        arm_ik(pose, s, tgt, None, (-s * 0.2, 0.0, -1.0), R((1, 0, 0), -5), pole_dir=(s * 0.35, 0.5, -0.8))
        fingers(pose, s, 18.0, 2.0, 15.0)
    breathe(pose, ph * 2)


def sit_type(pose, ph):
    sit_base(pose, ph)
    a = 2 * math.pi * ph
    pose.rot('chest', R((1, 0, 0), -5.0))
    pose.set('head', R((1, 0, 0), 12.0 + 2 * math.sin(a * 2)) @ R((0, 0, 1), 3.0 * math.sin(a)))
    D, H = pose.fk()
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        tap = 0.008 * max(0.0, math.sin(a * 7 + s * 1.7))
        tgt = V((s * 0.1, -0.37, 0.80 + 0.03 + tap))
        arm_ik(pose, s, tgt, None, (0, 0, -1.0), R((1, 0, 0), 12), pole_dir=(s * 0.4, 0.45, -0.8))
        for i, f in enumerate(('index', 'middle', 'ring', 'pinky')):
            c = 22 + 14 * max(0.0, math.sin(a * 7 + i * 1.9 + s))
            pose.set('f_%s1.%s' % (f, sd), R((0, s, 0), c))
            pose.set('f_%s2.%s' % (f, sd), R((0, s, 0), c * 0.9))
        pose.set('thumb1.' + sd, R((0, s, 0), 10))


WALK_N = 34


# ------------------------------------------------------------------ motion capture (Quaternius UAL, CC0)

_MO = {}


def mo(pose, clip, ph, mirror=False, seat=False):
    """A retargeted mocap clip, grounded (feet on the floor) or seated (hips over the chair seat)."""
    import mocap as M
    key = (clip, mirror, seat)
    if key not in _MO:
        lo, hm = M.clip_stats(clip, mirror)
        if seat:
            _MO[key] = V((-hm.x, 0.02 - hm.y, SEAT_H + 0.075 - 0.012 - hm.z))
        else:
            _MO[key] = V((0.0, 0.0, L.bh('foot.L').z - lo))
    M.apply(pose, clip, ph, mirror)
    pose.hips_off = pose.hips_off + _MO[key]
    # the capture slouches a little for these big-headed proportions: lift the chest and head
    if seat:
        pose.rot('spine', R((1, 0, 0), -5.0))
        pose.rot('chest', R((1, 0, 0), -6.0))
        pose.rot('neck', R((1, 0, 0), -3.0))
        pose.rot('head', R((1, 0, 0), 3.0))
    else:
        pose.rot('spine', R((1, 0, 0), -4.0))
        pose.rot('chest', R((1, 0, 0), -5.0))
        pose.rot('neck', R((1, 0, 0), -3.0))
    if seat:
        # feet flat on the floor where the capture put them
        D, H = pose.fk()
        for s in (1, -1):
            sd = 'L' if s > 0 else 'R'
            ank = H['foot.' + sd].copy()
            ank.z = L.bh('foot.' + sd).z
            leg_ik(pose, s, ank, 0.0)


def mo_hands_back(pose, ph):
    mo(pose, 'Idle_Loop', ph)
    D, H = pose.fk()
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        tgt = H['hips'] + D['hips'] @ V((s * 0.035, 0.13, 0.05))
        arm_ik(pose, s, tgt, H['upper_arm.' + sd] + V((s * 0.5, 0.4, -0.3)), (s * 0.3, -1.0, 0.0), R((1, 0, 0), 10))
        fingers(pose, s, 40.0, 0.0, 30.0)


def mo_sit_type(pose, ph):
    mo(pose, 'Sitting_Idle_Loop', ph, seat=True)
    a = 2 * math.pi * ph
    pose.rot('head', R((1, 0, 0), 10.0))
    D, H = pose.fk()
    for s in (1, -1):
        sd = 'L' if s > 0 else 'R'
        tap = 0.008 * max(0.0, math.sin(a * 7 + s * 1.7))
        tgt = V((s * 0.1, -0.37, 0.80 + 0.03 + tap))
        arm_ik(pose, s, tgt, None, (0, 0, -1.0), R((1, 0, 0), 12), pole_dir=(s * 0.4, 0.45, -0.8))
        for i, f in enumerate(('index', 'middle', 'ring', 'pinky')):
            c = 22 + 14 * max(0.0, math.sin(a * 7 + i * 1.9 + s))
            pose.set('f_%s1.%s' % (f, sd), R((0, s, 0), c))
            pose.set('f_%s2.%s' % (f, sd), R((0, s, 0), c * 0.9))
        pose.set('thumb1.' + sd, R((0, s, 0), 10))


def mo_wave(pose, ph):
    mo(pose, 'Idle_Loop', 0.2)
    a = 2 * math.pi * ph
    up = smooth(0.0, 0.18, ph) * smooth(1.0, 0.82, ph)
    D, H = pose.fk()
    sh = H['upper_arm.R']
    rest = H['hand.R']
    tgt = (sh + V((-0.4, -0.06, 0.26))) * up + rest * (1 - up)
    if up > 0.02:
        arm_ik(pose, -1, tgt, sh + V((-0.7, 0.15, -0.35)), (0.0, -1.0, 0.0) if up > 0.3 else (1.0, 0.0, 0.0))
        pose.set('hand.R', R((0, 1, 0), 22.0 * math.sin(a * 4) * up))
        fingers(pose, -1, 4.0, 4.0, 5.0)
    pose.rot('head', R((0, 0, 1), -8.0 * up))


def build(rig):
    global WALK_SPEED
    import mocap as M
    sc = bpy.context.scene
    M.load()
    sc.render.fps = FPS
    WALK_SPEED = M.walk_speed()
    bpy.context.view_layer.objects.active = rig
    n = M.frame_count
    make_action(rig, 'Idle', n('Idle_Loop'), lambda p, ph: mo(p, 'Idle_Loop', ph))
    make_action(rig, 'IdleB', n('Idle_Loop'), lambda p, ph: mo(p, 'Idle_Loop', ph, mirror=True))
    make_action(rig, 'Walk', n('Walk_Loop'), lambda p, ph: mo(p, 'Walk_Loop', ph))
    make_action(rig, 'WalkFormal', n('Walk_Formal_Loop'), lambda p, ph: mo(p, 'Walk_Formal_Loop', ph))
    make_action(rig, 'Talk', n('Idle_Talking_Loop'), lambda p, ph: mo(p, 'Idle_Talking_Loop', ph))
    make_action(rig, 'HandsBack', n('Idle_Loop'), mo_hands_back)
    make_action(rig, 'Sit', n('Sitting_Idle_Loop'), lambda p, ph: mo(p, 'Sitting_Idle_Loop', ph, seat=True))
    make_action(rig, 'SitTalk', n('Sitting_Talking_Loop'), lambda p, ph: mo(p, 'Sitting_Talking_Loop', ph, seat=True))
    make_action(rig, 'SitType', 90, mo_sit_type)
    make_action(rig, 'Wave', 60, mo_wave, loop=False)
