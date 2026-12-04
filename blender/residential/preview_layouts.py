import kit


def ng():
    L = []
    def row(x0, n, z, parts):
        W = 4
        xs = [x0 + W / 2 + i * W for i in range(n)]
        for i, x in enumerate(xs):
            L.append(("ng_shell", x, 0, z))
            L.append(("ng_roof", x, 0, z))
            L.append((parts[i % len(parts)], x - 0.8, 0.3, z))
        L.append(("ng_end_L", x0, 0, z)); L.append(("ng_eave_L", x0, 0, z))
        L.append(("ng_end_R", x0 + n * W, 0, z)); L.append(("ng_eave_R", x0 + n * W, 0, z))
    row(-14, 3, 0, ["ng_entry_canopy", "ng_entry_gable", "ng_entry_recess"])
    row(2, 2, 0, ["ng_entry_gable"])
    # upper: wide + wing
    L.append(("ng_shell_wide", 17, 0, 0)); L.append(("ng_roof_wide", 17, 0, 0)); L.append(("ng_entry_gable", 15.7, 0.3, 0))
    L.append(("ng_end_L", 14, 0, 0)); L.append(("ng_eave_L", 14, 0, 0)); L.append(("ng_end_R", 20, 0, 0))
    L.append(("ng_wing", 22, 0, 0)); L.append(("ng_wing_roof", 22, 0, 0)); L.append(("ng_wing_end_R", 24, 0, 0)); L.append(("ng_wing_eave_R", 24, 0, 0))
    return L, (8, 9, 22), (5, 2.5, -3)

LAYOUTS = {"ng": ng}


def gc():
    import math
    L = []
    D, nb, nw, fl = 6.5, 2, 2, 2
    X = (2 * D + nb * 4) / 2
    zc = 0.0   # court facade of the back range
    tiers = {2: ("gc_gallery_g", "gc_gallery_u"), 3: ("gc_loggia", "gc_balcony_u")}
    def floors(name_g, name_u, x, z, rot, pg, pu, n):
        L.append((name_g, x, 0, z, rot)); 
        if pg: L.append((pg, x, 0.3, z, rot))
        for k in range(1, n):
            L.append((name_u, x, 0.3 + 3 * k, z, rot))
            if pu: L.append((pu, x, 0.3 + 3 * k, z, rot))
        L.append((name_g.replace("_shell_g", "_roof") if "link" in name_g else "gc_roof", x, 0.3 + 3 * n, z, rot))
    pg, pu = "gc_patio_g", "gc_juliet_u"
    for i in range(nb):
        floors("gc_shell_g", "gc_shell_u", -X + D + 2 + 4 * i, zc, 0, pg, pu, fl)
    for side in (-1, 1):
        xin = side * (X - D)
        rot = math.pi / 2 if side < 0 else -math.pi / 2
        # corner
        crot = 0 if side < 0 else -math.pi / 2
        L.append(("gc_corner_g", xin, 0, zc, crot))
        for k in range(1, fl): L.append(("gc_corner_u", xin, 0.3 + 3 * k, zc, crot))
        L.append(("gc_corner_roof", xin, 0.3 + 3 * fl, zc, crot))
        floors("gc_link_shell_g", "gc_link_shell_u", xin, zc + 1, rot, None, None, fl)
        for j in range(nw):
            floors("gc_shell_g", "gc_shell_u", xin, zc + 2 + 2 + 4 * j, rot, pg, pu, fl)
        L.append(("gc_gable_%s%d" % ("L" if side < 0 else "R", fl), xin + side * D / 2, 0, zc + 2 + 4 * nw, 0))
    return L, (16, 9, 24), (0, 3, 0)

LAYOUTS["gc"] = gc


def bm():
    L = []
    def terrace(x0, n, parts_g, parts_u, roofs, flat=False):
        for i in range(n):
            x = x0 + 2 + 4 * i
            L.append(("bm_shell_g", x, 0, 0)); L.append((parts_g[i % len(parts_g)], x, 0.9, 0))
            L.append(("bm_shell_u", x, 3.6, 0)); L.append((parts_u[i % len(parts_u)], x, 3.9, 0))
            L.append((roofs[i % len(roofs)], x, 6.6, 0))
        e = "bm_end_flat_" if flat else "bm_end_"
        L.append((e + "L", x0, 0, 0)); L.append((e + "R", x0 + 4 * n, 0, 0))
    terrace(-20, 3, ["bm_sash", "bm_door_shared", "bm_sash_box"], ["bm_sash", "bm_sash_box"], ["bm_roof", "bm_roof_dormer"])
    terrace(-6, 3, ["bm_door"], ["bm_oriel"], ["bm_roof_dormer"])
    L.append(("bm_party_stack", 0, 6.6, 0))
    terrace(8, 3, ["bm_sash", "bm_door_grand", "bm_shop"], ["bm_sash", "bm_oriel"], ["bm_roof_flat"], True)
    return L, (2, 6, 26), (0, 4.5, 0)

LAYOUTS["bm"] = bm


def vf():
    L = []
    for i, p in enumerate(["vf_door", "vf_windows", "vf_glazed"]):
        x = -10 + 2 + 4 * i
        L += [("vf_shell", x, 0, 0), (p, x, 0.3, 0), ("vf_roof" if i != 1 else "vf_roof_chimney", x, 3.0, 0)]
    L += [("vf_end_L", -10, 0, 0), ("vf_end_R", 2, 0, 0)]
    for i, p in enumerate(["vf_barn_doors", "vf_barn_glazed", "vf_barn_hayloft"]):
        L += [("vf_barn", 6 + i * 7.5, 0, 0), (p, 6 + i * 7.5, 0.15, 0)]
    return L, (6, 7, 24), (5, 2, 0)


def dt():
    L = []
    def block(x0, n, floors, parts, ph=False):
        for i in range(n):
            x = x0 + 2 + 4 * i
            for f in range(floors):
                if ph and f >= floors - 2:
                    continue
                L.append(("dt_shell_g" if f == 0 else "dt_shell_u12", x, 3 * f, 0))
                L.append((parts[f][i % len(parts[f])] if f < len(parts) else parts[-1][i % len(parts[-1])], x, 3 * f + 0.15, 0))
            top = floors if not ph else floors - 2
            if ph:
                L.append(("dt_terrace", x, 3 * top, 0))
                L.append(("dt_shell_u10", x, 3 * top, -2)); L.append(("dt_balcony", x, 3 * top + 0.15, -2))
                L.append(("dt_terrace", x, 3 * top + 3, -2))
                L.append(("dt_penthouse", x, 3 * top + 3, -4)); L.append(("dt_penthouse_roof", x, 3 * top + 6, -4))
            else:
                L.append(("dt_roof12", x, 3 * floors, 0))
        X1 = x0 + 4 * n
        for f in range(floors if not ph else floors - 2):
            L.extend([("dt_end12_L", x0, 3 * f, 0), ("dt_end12_R", X1, 3 * f, 0)])
        if ph:
            t = floors - 2
            L.extend([("dt_terrace_end_L", x0, 3 * t, 0), ("dt_terrace_end_R", X1, 3 * t, 0)])
            L.extend([("dt_end10_L", x0, 3 * t, -2), ("dt_end10_R", X1, 3 * t, -2)])
            L.extend([("dt_terrace_end_L", x0, 3 * t + 3, -2), ("dt_terrace_end_R", X1, 3 * t + 3, -2)])
            L.extend([("dt_penthouse_end_L", x0, 3 * t + 3, -4), ("dt_penthouse_end_R", X1, 3 * t + 3, -4)])
            L.extend([("dt_penthouse_roofend_L", x0, 3 * t + 6, -4), ("dt_penthouse_roofend_R", X1, 3 * t + 6, -4)])
        else:
            L.extend([("dt_roofend12_L", x0, 3 * floors, 0), ("dt_roofend12_R", X1, 3 * floors, 0)])
    block(-30, 4, 4, [["dt_punched", "dt_entry", "dt_punched", "dt_punched"], ["dt_punched"]])
    block(-12, 4, 5, [["dt_cafe", "dt_cafe", "dt_entry", "dt_punched"], ["dt_balcony", "dt_punched"]])
    block(6, 4, 6, [["dt_lobby", "dt_entry", "dt_lobby", "dt_lobby"], ["dt_fins", "dt_balcony"]], ph=True)
    return L, (2, 14, 42), (-2, 7, 0)

LAYOUTS["vf"] = vf
LAYOUTS["dt"] = dt
