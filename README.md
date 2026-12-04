# Village Mayors (slopgame)

A co-op first-person village economy game for 1–4 players on a local network. You and your friends are the mayors of a small modern village. You walk its streets, and you run its economy: set taxes, build things, and run businesses yourself, run them as a co-op with NPCs, or hand them to NPC owners.

This is **prototype 1**. It has a small walkable village, simulated villagers, a working food supply chain with supply and demand pricing, and the mayor's dashboard in the Town Hall.

## What's in the prototype

**The village.** Main Street with the Town Hall, the Corner Grocery, six houses, a park with a fountain, a depot (warehouse) on East Street, and Greenfield Farm on the country road to the west. There are five empty build lots. Street lamps switch on at dusk, and house windows light up at night.

**Day and night.** One in-game day lasts 20 real minutes. Any mayor can speed it up to 2x, 5x or 10x in the dashboard (Town tab).

**Villagers.** Each villager has a home, maybe a job, money, a food pantry and a happiness level. They walk to work in the morning, go shopping when their pantry runs low, sometimes stroll to the park, and go home at night. Happy villagers attract newcomers (if there are free homes). Unhappy ones leave.

**The supply chain.**

```
Farm / Greenhouse / Bakery --truck--> Village Depot --truck--> Corner Grocery --> villagers
                                         |   ^                    ^
                    surplus exported <---+   |                    | imports when the depot is empty
                                         outside traders ---------+
```

- The **farm** grows vegetables, milk and wheat with whoever is at work, and trucks it to the depot.
- The **depot** pays more when it is short and less when it is full (scarcity pricing). It exports big surpluses at 15:00.
- The **grocery store** restocks from the depot first, which is cheaper. When the depot runs out it imports from outside traders, which costs more. Household goods are always imported.
- **Shop prices** react to supply and demand. They go up when stock is low or customers find empty shelves, and down when stock piles up. Villagers compare prices with what they think is fair and with how much money they have, so overpriced goods don't sell.
- The store's shelves and the depot's crates show the real stock levels.
- Trucks are colored by role: orange for imports, green for local deliveries, blue for exports.

**Mayor and CEO.** Every business can switch at any time between:

| Mode | Who decides | Where profit goes |
|---|---|---|
| Run it yourself (town-run) | You: prices, stock targets, staff, wages | 100% to the treasury, and you cover losses |
| Co-op with NPCs | NPCs set prices, you set targets, staff and wages | Split 50/50 with the town |
| Private NPC owner | The NPC owner, who also hires and fires on their own | The owner pays business tax |

You can also invest treasury money in any business, or move cash from a town-run or co-op business back to the treasury.

**The Town Hall dashboard** (the desk inside the Town Hall) has these tabs:
- **Overview:** population, treasury, happiness, jobs, savings, how many people are fed, charts, the town budget (today and yesterday), and village news
- **Market:** every good's shop price compared with its fair price, stock, sales, demand, stockouts, depot prices, and import and export prices, plus price and stock charts
- **Businesses:** every business, with all of the mayor and CEO controls
- **Build:** order a house ($1,500, homes 4 more people), a bakery ($3,000, turns local wheat into bread), or a greenhouse ($2,200, grows more vegetables). Construction takes 4 in-game hours.
- **Town:** income, sales and business tax, Town Hall staff, and game speed

You can also manage a single business on the spot: at the store's counter, at the depot's door, at the farm's barn, or at a bakery or greenhouse you built. The sign on an empty lot opens the build menu for that lot.

**Multiplayer.** One player hosts and up to 3 friends join by IP. The host runs the whole simulation. The other players get snapshots of it, and any mayor's actions are sent to the host. All mayors share one treasury.

### Some things to try
- The village starts out importing all of its bread, which is expensive. Build a bakery and watch bread prices drop.
- Raise the income tax and watch happiness fall.
- Take over the grocery store, set your own prices, and see what customers will and won't buy.
- When all the houses are full, people stop moving in, so build houses.
- If the farm (an NPC-run business) loses money, it cuts jobs. Invest in it or turn it into a co-op.

## Setup (first time)

1. **Install Godot 4.7 or newer, standard version, not .NET.** Download it from <https://godotengine.org/download>.
   - **Mac (M-series):** download the macOS build, unzip it, and move `Godot.app` to Applications. The first time you open it, right-click it and choose **Open** (it's not notarized).
   - **Windows:** download the Windows 64-bit zip, unzip it, and run `Godot_v4.x-stable_win64.exe`.
2. **Get the code:** `git clone https://github.com/jspr-1/slopgame.git`. Or use GitHub Desktop, or download the ZIP from GitHub.
3. Open Godot. In the Project Manager click **Import**, select the `slopgame` folder (the one that has `project.godot` in it), then click **Import & Edit**. The first import takes a few seconds.
4. Press **F5** (or the ▶ Play button at the top right) to run the game.

### Playing together on your LAN
1. **Host:** run the game, type a name, and click **Host a new village**. The controls panel (top right) shows your LAN IP, for example `192.168.1.23`.
2. **Friend:** run the game on another computer on the same network, type the host's IP, and click **Join**.
3. If the friend can't connect, allow Godot through the host's firewall. **UDP port 24680** must be reachable. On Windows, click **Allow** when the firewall prompt appears. On macOS, allow incoming connections if asked.

### Testing multiplayer on one computer
In Godot, open **Debug → Customize Run Instances…**, check **Enable Multiple Instances**, and set the count to 2. Press F5 and two windows open. Host in one window and join `127.0.0.1` in the other.

### Command-line shortcuts (optional)
Run from the project folder (on Mac, `godot` is `/Applications/Godot.app/Contents/MacOS/Godot`):
```
godot --path . -- --host --name=Jasper
godot --path . -- --join=192.168.1.23 --name=Friend
```

## Controls
| Key | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Space | Jump |
| Mouse | Look |
| E | Use / interact (Town Hall desk, store counter, depot door, farm barn, lot signs) |
| Esc | Close the dashboard / free the mouse (click to capture it again) |
| F1 | Show or hide help |
| F2 | Lower the 3D render scale (100% → 77% → 59%) if a laptop struggles |

## Project layout
```
project.godot            engine settings (Forward+, physics interpolation for smooth movement)
scenes/main.tscn         entry scene
scripts/net.gd           autoload: hosting, joining, key bindings
scripts/main.gd          game flow, network messages, interaction
scripts/sim/simulation.gd   the whole economy and villager simulation (host only)
scripts/world/layout.gd  map layout and road graph (shared)
scripts/world/world.gd   builds the village from primitive shapes, day/night, villagers, trucks, other mayors
scripts/world/build.gd   helpers for the soft clay-like look
scripts/player/player.gd first-person controller
scripts/ui/*             HUD, dashboard, charts, start menu, theme
```
Everything is made in code from primitive shapes. There are no imported assets yet, so the look can be swapped later for CC0 models such as Kenney or Quaternius.

## Not in prototype 1
No saving, no sound, and no menus beyond host and join. The numbers in the simulation are first guesses and need balancing as we play.
