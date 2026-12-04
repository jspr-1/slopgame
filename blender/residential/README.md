# Residential kit (Blender → Godot)

Style authority: Village Mayors Design Library / Buildings / Residential.

| File | What |
|---|---|
| `textures.py` | 1 m tileable albedo + normal textures → `assets/buildings/residential/textures/` |
| `lib.py` | geometry helpers (walls with openings, reveals, windows, doors, props) |
| `kit.py` | every module: shells with sockets, roofs/ends, swap parts, props; `SOCKETS`, `FAMILIES` |
| `build.py` | builds the kit, checks every part against its socket, exports `res_*.glb` + `kit.json`, saves `residential_kit.blend` |

```
python textures.py          # bpy 5.x python (pip bpy) or: blender -b -P textures.py
python build.py             # fails on any socket/envelope problem (use --force to export anyway)
```

Conventions: 1 unit = 1 m, floors 3.0 m, bays 4 m, UVs in metres. Socket origin = bottom
centre of the opening on the facade plane, +Z out to the street. Material slots are names
(`wall`, `roof`, `trim`, `glass`, …); Godot picks the finish per building.

Godot side: `scripts/world/residential/` (ResKit loads, ResPlan picks family / layout /
parts / finish from parcel + seed, ResBuild merges one mesh per material with LODs,
ResVillage puts it on the village plots). Test neighbourhood: `scenes/residential_test.tscn`.
