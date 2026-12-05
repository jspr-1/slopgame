# Village Mayors (slopgame)

A co-op first-person village economy game for 1–4 players on a local network. You and your friends are the mayors of a small modern village. You walk its streets, and you run its economy: set taxes, build things, and run businesses yourself, run them as a co-op with NPCs, or hand them to NPC owners.

This is **prototype 1**. It has a small walkable village, simulated villagers, a working food supply chain with supply and demand pricing, the mayor's dashboard in the Town Hall, **zoning, roads and utilities** (water, electricity, gas, internet, phone) with utility plants you walk into and run by hand, and now a **map of the country around the village (press M)** where every import and export travels as cargo you can follow.

## What's in the prototype

**The village.** Main Street with the Town Hall, the Corner Grocery, six houses, a park with a fountain, a depot (warehouse) on East Street, and Greenfield Farm on the country road to the west. There are five empty build lots. Street lamps switch on at dusk, and house windows light up at night.

**Day and night.** One in-game day lasts 20 real minutes. Any mayor can speed it up to 2x, 5x or 10x in the dashboard (Town tab).

**Villagers.** Each villager has a home, maybe a job, money, a food pantry and a happiness level. They walk to work in the morning, go shopping when their pantry runs low, sometimes stroll to the park, and go home at night. They come and go through the front door, which swings open as they reach it, and shoppers queue inside the grocery by the till. Happy villagers attract newcomers (if there are free homes). Unhappy ones leave.

**The supply chain.**

```
Farm / Greenhouse / Bakery --truck--> Village Depot --truck--> Corner Grocery --> villagers
                                         |   ^                    ^
                    surplus exported <---+   |                    | imports when the depot is empty
                                         outside traders ---------+
```

- The **farm** grows vegetables, milk and wheat with whoever is at work, and trucks it to the depot.
- The **depot** pays more when it is short and less when it is full (scarcity pricing). At 15:00 it exports big surpluses to whichever town pays best, and gets paid when the truck arrives.
- The **grocery store** restocks from the depot first, which is cheaper. When the depot runs out it imports from another town in the region (see the map below), which costs more and takes a while to arrive.
- **Shop prices** react to supply and demand. They go up when stock is low or customers find empty shelves, and down when stock piles up. Villagers compare prices with what they think is fair and with how much money they have, so overpriced goods don't sell.
- The store's shelves and the depot's crates show the real stock levels.
- Trucks park to load and unload: in painted bays by the grocery, farm, plants, builders' yard and transport hub, or in a yellow loading zone at the kerb outside smaller buildings. Depot trucks roll out of the depot's roll-up door and back into it when they're done, the transport hub's trucks wait in its bays, and builder vans stay parked at a site until the job is done. When a bay is taken, the next truck waits its turn on the road.
- Trucks are colored by role: orange for imports, green for local deliveries, blue for exports, purple for the town's own trucks. Imports from the west (Weald Farms, Lowmeadow) come in along the farm road, the rest along the highway in the east.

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

### Zoning, roads and utilities

**The planning table** stands in the Town Hall, next to the dashboard desk. It shows the village from above, split into areas: Town Centre, West End, East End, North Fields, South Meadow, the Works Yard by the highway and the Farmland. Click an area to:
- **Zone it:** residential, commercial, industrial, agricultural or utility. The zone decides what may be built on its plots.
- **Make it strict or mixed:** strict allows only the zoned use. Mixed allows fitting extras too (a bakery on a residential street, an urban greenhouse), and NPC developers open them when there is demand.
- **Release its empty plots to NPC developers:** they build at their own cost (houses when homes run short, a bakery or greenhouse, or a missing utility plant), once the area has water and electricity hookups.
- **Hook it up to a utility network.** Hire a crew ($350, 4 work hours) or build it **by hand** for free: a work site appears by the area's zone sign. Walk there and **hold E**.

Click an orange dashed road (North Lane, South Lane, Works Lane) to build it the same way, by crew ($2,000) or by hand (slow). Each road opens new plots. Out in the street, every area has a **zone sign** with its zone and a colored dot per utility it has. Hooked-up areas also get decorative **power poles, hydrants, manhole covers, gas meters, internet cabinets and a phone booth**.

**Utilities** are coverage per area, not pipes. Each hour every network shares out what local plants supply, then imports fill the rest (if imports are on). At the start the town imports water, electricity and phone. Gas and internet aren't hooked up anywhere.
- Homes and businesses pay utility bills. The **operators set the price** from their costs unless a mayor fixes it (dashboard, **Utilities** tab). Imports cost the town the difference between the import price and the bill, and the import price moves with the outside market.
- The region sometimes has an **outage**: imports are cut for a few hours, and only local plants keep the lights on.
- **Outages escalate:** a short one makes people unhappy, gas or internet outages hurt happiness a bit, and after 18 hours without water (or 30 without electricity) unhappy residents **move out**.
- Businesses depend on utilities: the farm needs water, the shop needs electricity (and loses card payments without internet), the bakery needs electricity and bakes faster with gas, the greenhouse needs water.
- Power stations and gas works are cheap to run but **pollute**: homes within about 45 m are less happy.

### Utility plants: run them by hand

Build plants on the **large lots** U1 to U5 in the Works Yard (U5 needs Works Lane): Water Works, Power Station, Gas Works, Internet Hub, Phone Exchange. Walk inside. The machines spin faster under load, and the lamp over the door turns amber when something needs attention and flashes red when the plant is broken.

| On the plant floor | What you do |
|---|---|
| **District board** (left wall): valves, breakers or patch cables, one per area | Press **E** on one to connect that area to this plant. A new plant starts with everything disconnected. |
| **Main valve / throttle / lever** (center console) | **Hold E** to open, **hold Q** to close. More output, but above 80% the parts wear out fast. The gauge shows the load. |
| **Worn parts** on the machines (labels show their condition) | Take a **spare part** from the shelf (E), carry it to the worn part and press E to fit it. A broken plant runs again at once. |
| **Hopper** and **sack pile** (power, water, gas) | Pick up a sack from the pile by the door (E), carry it to the hopper and tip it in (E). The plant stops when the hopper is empty. |
| **Manager's office** (glass booth by the door) | The plant's dashboard: output, efficiency, buy spare parts, order fuel or chemicals (a truck brings them), maintenance budget, upgrades, selling surplus to the region, the price. |

Press **G** to put back what you carry. Staff help slowly: they top up the hopper when it runs low and fit a spare after a few hours of breakdown. A plant handed to an **NPC operator** runs itself (it connects every hooked-up area and orders its own supplies). A **co-op** orders its own supplies but leaves the controls to you.

### The map and regional trade (M)

Press **M** anywhere to open the map, and M or Esc to close it. It opens on the village seen from above, with the trucks driving through it and you and the other mayors as dots. **Scroll (or pinch / two-finger scroll on a trackpad) to zoom out**: the village shrinks into a fictional country around it. Drag to move around. The **Village** and **Country** buttons fly straight to either view.

**The country.** Six places, each making and needing different goods:

| Place | Time by truck | Sells (you can import) | Buys (you can export) |
|---|---|---|---|
| Hollin, market town | 1h 25 | almost everything, a bit pricey | most food, wheat, household goods (low) |
| Lowmeadow, dairy valley | 1h 55 | cheap milk, biomass | wheat, bread, household goods |
| Weald Farms | 2h 25 | cheap wheat, vegetables, biomass | household goods, milk |
| Karsten Mine | 4h 00 | cheap fuel pellets | food (pays well), household goods |
| Brackwater, port city | 4h 25 | cheap household goods, chlorine | food and wheat (pays well) |
| Ironford, industrial city | 4h 35 | household goods, chlorine, fuel pellets | wheat, milk, bread, vegetables |

Times are in game hours (one game hour is 50 real seconds at 1x speed).

**Reading the map at a glance.**
- Under each place, a row of **in** icons (what you can import from there) and **out** icons (what you can export to it). The ring around each icon is a traffic light: **green** = the best deal in the country for that good (counting transport), **amber** = close, **red** = clearly worse elsewhere.
- An orange **!** on a place means a regional event: a shortage or a glut there.
- Every shipment is a little truck on the road: **orange** import, **blue** export, **purple** your own truck, with the goods it carries next to it. Its border is a traffic light too: **green** on time, **amber** delayed (roadworks, traffic, a storm), **red** broken down (only your own trucks).
- **Hover** a place or a truck for the details (prices, travel time, cargo, value, who it's for, arrival time). **Click** a place to trade with it, click a truck to pin its details.
- The panel on the right shows all cargo on the road with arrival times, the depot's stock as colored bars (red low, amber getting low, green fine, blue surplus), your transport, and any daily orders.
- The top-left of the screen always shows how much cargo is on the road and how much is delayed.

**Trading.** Click a place on the map. For each good it sells you see its price, a trend arrow (since yesterday), the price "delivered" to the village, and how much it has left today. **Buy 10 / Buy 30** orders it for the Village Depot (paid from the depot's cash, so invest in the depot if it runs low). For each good it buys: **Sell 10 / Sell 30** sends it from the depot's stock, paid when it arrives. **Every day: 20** makes a standing order (a supply contract) that repeats every morning at 8:00 at the market price; stop it from the same button or the overview. The depot must be town-run or a co-op to trade from the map: a private owner trades by itself.

**Who else trades.** NPC managers use the same markets: the grocery store and the bakery import what the depot can't supply, utility plants order their fuel and chemicals (fuel pellets, chlorine, biomass), and the depot exports its surplus. They pick a cheap source but avoid very slow ones. All of it shows up as trucks on the map.

**Prices** mostly stay put. They wobble a little every hour, drift slowly over days, and go up a bit when you buy a lot from one place (or down when you sell a lot to it). About once a week somewhere in the country there's a **boom or a bust** for a few days: a glut of wheat at Weald Farms, a flooded shaft at Karsten Mine, a port city short of milk. It shows up in the news and as a **!** on the map.

**Transport.** By default a **hired transport firm** carries everything: no management, paid per shipment (a base fee plus a bit per hour on the road). Or build a **Transport Hub** ($4,000, Build tab or a lot sign; allowed in the Works Yard, industrial areas, and mixed commercial or agricultural areas). It comes with 2 trucks and 2 driver jobs. While a truck and a driver are free, shipments use your own trucks: much cheaper per trip, but a truck drives out and back (so an import takes twice the one-way time), trucks need drivers and upkeep, and now and then one breaks down on the road. The hub is a business like the others: run it yourself (set its charge per hour, buy more trucks), make it a co-op, or hand it to an NPC owner. On the map's overview you can switch each good between "own trucks" (when one is free) and "firm only".

### Town Hall, advisors and the paper
- **Laptop** in the Mayor's office: sector status, money flows, tax sliders, businesses, utilities, build.
- **Advisors** (Marta: economy, Otto: utilities, Lena: citizens) each have an office. Walk in, press E: a short report with one-click fixes.
- **Paper** (N, or the box outside): published every evening at 19:00. Small daily news, reports on what you did, sometimes a decision.
- **Goals board**: reach the goals to grow Hamlet, Village, Market Town, Town. Each stage brings a grant and more newcomers. The Transport Hub unlocks at Village.
- **Businesses** run on a strategy (Cheap / Balanced / Premium) instead of typed prices. Hire a manager (each has a trait); talk them into a wage with the offer slider.
- **Hands-on**: stamp forms, cut the ribbon on new buildings, carry crates from the depot to the shelves, hold E at help spots.
- **The street shows it**: shop queues, shopping bags, mood bubbles, worn or lively shopfronts, signs with profit per day.

### People, families and careers
- **Hundreds of villagers**, each a person: name, age, family, home, income class, education, traits, job and career rank. Children go to school, grow up, move out, retire on a pension.
- Only people near a mayor walk around in 3D; everyone else is simulated as data, so a big town stays smooth.
- **Look at anyone and press E**: their profile card (portrait, family, job, mood, traits, how they will vote). Hire or fire at town-run businesses from the card.
- **Business owners and lobby leaders** wear a suit and carry a briefcase. Talk to them for favours; they remember how you treat them.
- Build **apartments** (30 people) and a **school** (better educated, better paid adults).

### The construction company
- Every building, road and hookup is built by the village builders (yard on East Street). Orders queue up; trucks bring crews and building materials, and sites go through foundation, frame, walls, roof, finish.
- Upgrade the builders (van, excavator, crane, specialists), add road and utility teams, set their priority (first come, town first, developers first).
- Help on site: hold E on the red X (or the hole to dig).

### Politics: lobbies, voters and elections
- **Elections every 7 days at 18:00** against an NPC opponent who goes after your weakest voter groups. The last 2 days are campaign season: posters go up all over town.
- **Voter groups** are the real villagers sorted by income and education (3x3). Each group cares about different things: food prices, jobs, taxes, school and internet, clean air, growth, homes.
- **Lobbies** (Farmers, Shops, Industry, Utilities) react to your decisions. Happy lobbies donate to the campaign. Angry ones cut investment or strike. Fed-up voters protest at the Town Hall.
- **The campaign office** (front left in the Town Hall, press E at the desk): the poll, the voter grid, lobby moods, deals on offer, the staff's two or three ideas, and campaign actions (rally, ads, flyers for one group, promises). Knock on doors marked with a rosette.
- Promises are checked on election day: kept ones build trust, broken ones cost it. Some lobby deals are shady and the paper may find out.
- Co-op mayors can run on **one ticket** or **separately**. Lose and you are out of office: you can still help by hand, but you can't govern. If nobody wins, the game is over.

### Some things to try
- The village starts out importing all of its bread, which is expensive. Build a bakery and watch bread prices drop.
- Raise the income tax and watch happiness fall.
- Take over the grocery store, set your own prices, and see what customers will and won't buy.
- When all the houses are full, people stop moving in, so build houses.
- If the farm (an NPC-run business) loses money, it cuts jobs. Invest in it or turn it into a co-op.
- Build a Power Station on U1, go inside, flip the breakers for every area, then switch off electricity imports. Keep it fed and repaired.
- Turn off water imports with no Water Works and watch the town's mood fall, then people leave.
- Hook West End up to internet by hand: open the planning table, choose "By hand", then hold E at the work site by the West End sign.
- Build North Lane, zone North Fields residential, hook up water and electricity, and release the plots to developers.
- Press M, zoom out, and hover the trucks. Then click Weald Farms and buy 30 wheat for the depot: watch it come in along the farm road.
- Find a good that's cheap in one place and expensive in another. Is the long trip worth it?
- Set up a daily milk order from Lowmeadow so the store never runs dry.
- Build a Transport Hub on U2 and compare what a trip costs with your own trucks versus a firm.
- Walk up to someone, press E, and see whether they will vote for you. Then find what their group cares about in the campaign office.
- Take a deal from the Shops lobby and watch the other lobbies grumble.
- Promise lower food prices to the poorest group, then build a bakery before election day.

## Setup (first time)

1. **Install Godot 4.7 or newer, standard version, not .NET.** Download it from <https://godotengine.org/download>.
   - **Mac (M-series):** download the macOS build, unzip it, and move `Godot.app` to Applications. The first time you open it, right-click it and choose **Open** (it's not notarized).
   - **Windows:** download the Windows 64-bit zip, unzip it, and run `Godot_v4.x-stable_win64.exe`.
2. **Get the code once with git** (no more ZIPs). On a Mac, open Terminal and run:
   ```
   xcode-select --install          # only if git isn't installed yet; a dialog walks you through it
   cd ~/Documents
   git clone https://github.com/jspr-1/slopgame.git
   ```
   GitHub Desktop works too: **File → Clone repository**, then pick `jspr-1/slopgame`.
3. **Play:** double-click `play.command` in the `slopgame` folder. It downloads the newest version and starts the game. (The first time, macOS may ask whether to open it: choose Open.)
4. To work in the editor instead: open Godot, click **Import** in the Project Manager, select the `slopgame` folder, click **Import & Edit**, then press **F5**.

## Getting updates (fast)

You only clone once. After that, every update is a small download of just what changed:
- **Easiest:** double-click `play.command`. It updates and starts the game in one go.
- **Terminal:** `cd ~/Documents/slopgame && git pull`
- **GitHub Desktop:** click **Fetch origin**, then **Pull origin**.
- If Godot is already open, it reloads changed scripts by itself. Press F5 again.

**Trying a pull request before it is merged:** each PR lives on a branch. In Terminal:
```
cd ~/Documents/slopgame
./play.command claude/project-thread-2k3t8e     # the branch name is shown on the PR
```
That switches to the branch, pulls it and starts the game. Run `./play.command main` to go back. (GitHub Desktop: pick the branch from the **Current branch** menu, then Pull.)

If Godot changed a file on your side, `play.command` parks your change with `git stash` before updating, so the update never fails (get it back with `git stash pop`).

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
godot --path . -- --host --script=showcase      # start with four plants already built, for a quick look
godot --path . -- --host --speed=10              # start at 10x speed
godot --path . -- --host --gfx=medium            # graphics: high (desktop GPU), medium (laptops, Macs), low
godot --path . -- --host --audit-props=5         # debug: after 5 s, list any props standing inside each other
```
Automated checks (no window needed): `godot --headless --path . -- --host --speed=10 --autotest=100 --script=plants` builds plants, hookups and a road, repairs a broken plant by hand and prints the state. `--script=outage` switches off water imports to test people moving out. `--script=council` hires a manager, sets a tax, carries a crate, builds and opens a bakery. `--script=trade` builds a transport hub and places a few regional orders. `--script=build` orders a house and helps the builders. `--script=crowd` fills the town with ~350 people. `--script=politics` campaigns, takes a deal, sets off a strike and a protest, and runs an election. `--script=season` starts the campaign season right away. `--script=cargo` builds the cargo company on U4 and a bakery, walks into the manager's office at every level and opens the desk, upgrades the same hub through all five levels, buys the full fleet, sends a van to the bakery and a box truck to the grocery and drives the semi out and back into a campus dock, checking for clipping; it prints `CARGO PASS/FAIL` lines and exits non-zero on a failure (set `CARGO_SHOTS=/some/folder` for screenshots; needs a window, e.g. `xvfb-run`). `--script=entrances` sends trucks to the grocery, farm and depot and walks a few people out of their houses to the shop (pair it with `--hour=10 --pose=...` to watch). Add `--map=1` to open the map zoomed out (or `--map=town`, `--map=1:hollin` with Hollin selected).

## Controls
| Key | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Space | Jump |
| Mouse | Look |
| E | Use / interact (Town Hall desk and planning table, store counter, depot door, farm barn, lot and zone signs, plant machines). Hold it on valves and work sites |
| Q | Close a valve or lower a lever (hold) |
| G | Put back what you carry (a spare part or a sack) |
| Esc | Close the dashboard / free the mouse (click to capture it again) |
| F1 | Show or hide help |
| F2 | Lower the 3D render scale (100% → 77% → 59%) if a laptop struggles |
| N | Open or close today's paper |
| M | Open or close the map (from anywhere). On the map: scroll / pinch to zoom, drag to move, + and − keys to zoom |

## Project layout
```
project.godot            engine settings (Forward+, physics interpolation for smooth movement)
scenes/main.tscn         entry scene
scripts/net.gd           autoload: hosting, joining, key bindings
scripts/main.gd          game flow, network messages, interaction
scripts/sim/simulation.gd   the whole economy and villager simulation (host only)
scripts/sim/infra.gd     shared definitions: utilities, zones, plants, prices
scripts/sim/infra_sim.gd zoning, roads, work orders, utility networks, plants, outages (host only)
scripts/sim/region.gd    the country: places, roads, goods, travel times (shared)
scripts/sim/region_sim.gd regional markets, orders, shipments, transport hub, booms and busts (host only)
scripts/sim/council.gd   strategies, managers, advisors, stages, newspaper events (shared)
scripts/sim/council_sim.gd managers, paper, goals, advisors, hands-on jobs (host only)
scripts/sim/people.gd    names, traits, classes, faces (shared)
scripts/sim/people_sim.gd households, careers, school, two-tier crowd, profiles (host only)
scripts/sim/builder.gd   construction company: tiers, teams, stages (shared)
scripts/sim/builder_sim.gd builder orders, crews, materials, projects (host only)
scripts/sim/politics.gd  lobbies, issues, campaign actions, promises (shared)
scripts/sim/politics_sim.gd approval, lobbies, deals, strikes, protests, elections (host only)
scripts/world/build_view.gd builders' yard, crews and help spots
scripts/world/politics_view.gd poll board, posters, doors to knock on
scripts/world/life_view.gd shop signs, queues, decor, ribbons, goals board, chatter
scripts/world/layout.gd  map layout and road graph (shared)
scripts/world/entrances.gd doors people walk through, truck bays and garage doors per building (shared)
scripts/world/entrance_view.gd doors that open, roll-up doors, painted bays and loading zones
scripts/world/world.gd   builds the village from primitive shapes, day/night, villagers, trucks, other mayors
scripts/world/build.gd   helpers for simple shapes (now with rounded edges)
scripts/world/kit.gd     procedural model kit: bevelled boxes, lathed shapes, tubes, windows, merged per material
scripts/world/models.gd  every building, prop, vehicle, tree and villager, generated with the kit
scripts/world/gfx.gd     graphics quality presets (auto, or --gfx=low|medium|high)
scripts/world/props.gd   footprints of everything on the ground; props step aside instead of clipping
shaders/grass.gdshader   texture-free grass with gentle colour variation
scripts/world/infra_view.gd  zone signs, utility poles and boxes, planned roads, work sites, planning table model
scripts/world/plant_view.gd  utility plant buildings, their machines and the hands-on controls
scripts/player/player.gd first-person controller
scripts/ui/region_map.gd the map (M): village view, country view, cargo, trading panel
scripts/ui/town_map.gd   draws the village from above (map and planning table)
scripts/ui/icons.gd      goods, places and trucks drawn from shapes
scripts/ui/sym.gd        icon set for the simplified UI
scripts/ui/minigame.gd   stamp, ribbon and hiring talk
scripts/ui/profile_card.gd a villager's profile (E on a person)
scripts/ui/campaign_panel.gd the campaign office
scripts/ui/*             HUD, laptop, paper, advisors, planning table, charts, start menu, theme
play.command             double-click on a Mac: update and play
```
Everything is made in code. There are no textures or imported assets: models are generated from bevelled shapes with colours stored in the vertices, so they stay crisp up close, and each building is merged into a few meshes so it stays cheap to draw. The look follows soft clay-style city renders: pastel walls, a few strong accents, fine geometric detail (window frames, sills, AC units, railings, downpipes, planters), soft shadows and ambient occlusion, and windows and signs that glow at night.

## Not in prototype 1
No saving, no sound, and no menus beyond host and join. Roads can only be built where the plan has them (three planned roads), and they don't affect traffic yet. Regional transport is trucks only (no rail or ships yet), you can't build or buy anything outside the village, and mayors can't invest in regional roads yet. The numbers in the simulation are first guesses and need balancing as we play.

## Cargo company (Blender kit)

The cargo company's five hub levels and four vehicles are built from Python in Blender:
`blender/cargo/*.py` (run `cd blender/cargo && python3 build.py` with Blender's `bpy` module, or
`blender -b -P build.py`). It saves one editable `.blend` per asset in `blender/cargo/sources/`, exports
`assets/buildings/cargo/hub_l1..5.glb` and `assets/vehicles/cargo/*.glb`, and writes the marker and dock
data to `scripts/world/cargo_data.gd`. Godot scenes: `scenes/cargo/hub_l1..5.tscn`, `van`, `box_truck`,
`curtain_truck`, `semi_tractor`, `semi_trailer`, `semi.tscn`. Preview tool: `scenes/cargo/cargo_preview.tscn`.
