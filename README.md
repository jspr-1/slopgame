# Slopgame: City Hall

The project's base for now: the walkable cartoon **City Hall** (the Civic Loggia, five build tiers) with
three houses across the road, staffed by ten characters from Quaternius' Ultimate Animated Character
Pack (CC0) who sit at desks, stand at posts, chat in the lobby and walk the halls.

Open the folder in Godot 4.7 and press Play: the game starts in `scenes/city_hall.tscn`.
Keys: WASD + mouse to walk and look, P or 1-5 to change the build tier, N for night, Esc frees the mouse.

| path | what |
| --- | --- |
| `scripts/city_hall/` | the scene: model, doors, lights, tiers, HUD |
| `scripts/characters/` | `KitBody` (a pack character with its animations), `Npc` (sit / stand / walk a route), `CityHallPeople` (the cast and routes) |
| `scripts/player/` | first-person player |
| `assets/city_hall/`, `blender/city_hall/` | the building and its Blender build script |
| `assets/characters_kit/` | the character pack (`.glb`, CC0, see `License.txt`) |
| `archive/` | everything else, kept but ignored by Godot (`.gdignore`): the village economy game (`archive/village/`, with its own README) and our own modular character kit with mocap (`archive/modular_characters/`) |

To bring something back from the archive, move its folder back to where it came from (the paths inside
`archive/village/` mirror the old project root) and restore the `Net` autoload and main scene in
`project.godot` for the village game.
