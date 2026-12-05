# Modular characters

One skeleton (`Rig`, 42 bones), many swappable parts. Every part is skinned to the same rig, so any
head, hair, top, bottom, shoes and accessories combine freely; garments hide the body pieces they cover.

Build (Blender as a Python module, bpy 5.x):

    cd blender/characters
    python build_characters.py -- ../../assets/characters --gd ../../scripts/characters/parts_catalog.gd
    python build_characters.py -- /tmp/out --preview /tmp/lineup.png      # Cycles lineup
    python make_cloth_textures.py                                          # fabric height maps

Writes `assets/characters/characters.glb` (all parts + animations Idle, IdleB, Walk, WalkFormal, Talk,
HandsBack, Sit, SitTalk, SitType, Wave) and the GDScript part catalogue.

Motion: idle, walk, talk and sit are motion capture from Quaternius' Universal Animation Library
(CC0, `third_party/quaternius_ual/`), retargeted onto our rig by `mocap.py`. Typing, waving and
hands-behind-the-back are procedural arm layers (`animations.py`) on top of a mocap body.

| file | what |
| --- | --- |
| charlib.py | maths, skeleton, `Part` mesh builder, raycast conforming |
| parts_body.py | neck, torsos, arms, hands, legs, heads A/B/C (open or closed mouth) |
| parts_hair.py | short, quiff, curly, messy, buzz, bob, long, ponytail, bun, pixie |
| parts_clothes.py | tee, longsleeve, turtleneck, sweater, shirt, polo, hoodie, blazer (+tee/shirt/tie), cardigan, camp shirt; trousers, jeans, wide, joggers, shorts, skirts |
| parts_shoes.py | sneaker, runner, oxford, loafer, boot, workboot, flat |
| parts_acc.py | glasses, earrings, watch, bow tie, lanyard, hats, folder, belt |
| mocap.py | retargets the UAL clips onto our rig |
| animations.py | builds the clips: mocap bodies, procedural arm layers (FK/IK) |

In Godot a character is a recipe (`scripts/characters/wardrobe.gd`):

    Character.make({"head": "head_B_open", "hair": "hair_bob", "top": "top_turtleneck_f",
        "bottom": "bottom_skirt_midi", "shoes": "shoes_sneaker", "acc": ["acc_earrings"],
        "col": {"skin": "#f6d2b4", "top": "#f2f2f4"}, "pat": {"bottom": ["stripes", "#ffffff", 0.09]}})

`Wardrobe.random(seed, fem, formal)` rolls a random one. Colours are per slot, fabrics come from
`assets/characters/tex/` through `shaders/character_cloth.gdshader`. The City Hall cast and routes live
in `scripts/characters/city_hall_people.gd`; seats are the `seat__<tag>__<n>__<yaw>` markers of the
City Hall model.
