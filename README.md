# Slopgame: City Hall

The project's base for now: the walkable cartoon **City Hall** (the Civic Loggia, five build tiers) with
three houses across the road, staffed by ten characters from Quaternius' Ultimate Animated Character
Pack (CC0) who sit at desks, stand at posts, chat in the lobby and walk the halls.

Open the folder in Godot 4.7 and press Play: the game starts in **Level 1** (`scenes/level1.tscn`).
The old walk-around showcase is still there in `scenes/city_hall.tscn` (P or 1-5 change the tier, N night).

## Level 1: the mayor's first term

You are the new mayor. The term is 28 days; the vote is on day 28 at 12:00. The first week is scripted
(appointments only: what comes of them is up to the simulation), then a generator books meetings from the
state of the town.

* Each day starts at 08:30 in the mayor's office (upstairs, north-east) with the **Town Courier** and the
  assistant's **briefing** (budget, jobs, prices, services, approval, days to the vote, open promises).
* At the **desk** (E): decree cards (tax and subsidy per sector, permit speed, service spending) with a
  14-day preview, the paper, the briefing, the **diary** and the **phone** (book one visit a day).
* **Appointments**: visitors sit in the office, the Finance Commissioner is at his desk downstairs, the
  retail chair takes lunch at the café table on the plaza. The top of the screen shows who, when and which
  way. Late costs a little trust, missing costs more.
* **Offer board**: put tax cuts, subsidies, faster permits, service spending or a promise on the table;
  ask for a jobs pledge, a public statement of support or restraint. The other side answers yes, counters
  with the one thing that would close the gap (it pulses), or says no. Three rounds. The notes window shows
  the same 14-day preview the other side uses.
* **The town shows it**: delivery trucks on the road (industry), litter and a sweeper (services), a
  building plot across the road that grows into a house (construction), two market kiosks that shut when
  shops struggle (retail), supporters or protesters in front of the hall (approval).
* Go home through the hall entrance (E at the steps), or the day ends at 17:30.

Keys: WASD + mouse, E interact, T fast-forward to the next appointment, M diary, F3 debug (true state,
skip days), Esc frees the mouse. The game autosaves each morning (Continue on the title screen).

Under the hood (`scripts/sim/`, plain logic, no engine objects): three profit-maximising sectors
(`Economy`), six voter blocs (`Politics`), a trust ledger with a 14-day half-life (`Ledger`), the offer-board
evaluator (`Meetings`), the day's appointments (`Scheduler`), the paper, briefing and world buckets
(`Feedback`), and `Sim`, which holds the one state dictionary, the decision log and the seeded generator.
All content is data in `data/level1/` (sectors, blocs, actors, offers, the week's events, headlines,
dialogue, hints and the anchor positions). Run the checks with
`godot --headless --path . -s res://tests/sim_tests.gd`.

| path | what |
| --- | --- |
| `scripts/sim/`, `data/level1/`, `tests/` | Level 1 simulation, its content, headless checks |
| `scripts/level1/`, `scripts/ui/` | the Level 1 scene (anchors, visitors, world props) and its icon UI |
| `scripts/city_hall/` | the scene: model, doors, lights, tiers, HUD |
| `scripts/characters/` | `KitBody` (a pack character with its animations), `Npc` (sit / stand / walk a route), `CityHallPeople` (the cast and routes) |
| `scripts/player/` | first-person player |
| `assets/city_hall/`, `blender/city_hall/` | the building and its Blender build script |
| `assets/characters_kit/` | the character pack (`.glb`, CC0, see `License.txt`) |
| `archive/` | everything else, kept but ignored by Godot (`.gdignore`): the village economy game (`archive/village/`, with its own README) and our own modular character kit with mocap (`archive/modular_characters/`) |

To bring something back from the archive, move its folder back to where it came from (the paths inside
`archive/village/` mirror the old project root) and restore the `Net` autoload and main scene in
`project.godot` for the village game.
