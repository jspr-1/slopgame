# 001 · Infrastructure, zoning & utilities

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

Mayors lay out roads, zone land and supply the village with utilities: water and sewage, electricity, gas, internet and phone. Each utility is produced in a local facility or imported from outside for a fee. Zoned land is either built on by the players or released to NPC developers. Every facility can be entered: a stylized interior shows the machines at work, and the manager's office lets you run and improve it.

## Core loop

1. Read demand in the mayor's office stats (housing shortage, shops wanted, utility load).
2. Zone land and plan roads on the planning table.
3. Bring utilities to the zone (import or build a facility).
4. A building goes up: built by a player, or by an NPC developer if the plot is released.
5. It pays taxes or profit; facilities earn fees or cost money.
6. Reinvest, upgrade, expand.

## Systems

### Planning table and zoning
- Roads and zones are placed on a **table in the mayor's office** (top-down 2D map).
- Out in the world, a zoned area shows a **sign** with its zone type, so players walking the streets see the plan.
- Zone types (first pass): residential, commercial, industrial, agricultural, utility.
- **Strictness toggle per zone:**
  - *Strict:* only the zoned use is allowed (e.g. a pure residential street).
  - *Mixed:* the zoned use dominates, but NPCs may organically open fitting businesses (a corner shop, a café) when there's demand.

### Utility networks
- Utilities are **coverage zones**, not simulated pipes. A zone either has a service or it doesn't, plus how much supply reaches it.
- Visuals appear automatically per service when a zone is covered: electricity poles, water hydrants and manhole covers, gas meters, phone and internet boxes. Decorative only.
- Each building has demand per utility. When supply < demand the building is **underserved**.
- Utilities matter per building type, either as a requirement or a productivity boost (e.g. a farm needs water, a shop without internet loses card payments, a workshop runs faster with gas).

### Produce vs import
- **Import:** no build cost and no staff, but pay per unit at a price that moves with the outside market. Easy start, expensive at scale.
- **Local facility:** upfront build cost, needs staff, inputs and land (gas plant needs gas, solar field needs space, water works needs a source). Cheaper per unit over time, can sell surplus to neighbouring regions.
- Plugs into the existing supply and demand system: utilities are goods with prices.

### Outages and consequences
Consequences depend on the service and how long it's out:
- Short outage: buildings slow down, residents get unhappy.
- Long outage of essentials (water first): unhappiness grows until **residents move out** and businesses lose staff and customers.
- Non-essentials (internet, phone) mostly hit productivity and happiness.

### Wear and breakdowns
- Facilities **slowly lose efficiency** as they age and are used.
- Past a threshold they **break down** and stop producing until repaired.
- Maintenance budget and upgrades in the manager's office slow the decay.

### Pollution and happiness
- Facilities have a local footprint: a gas or coal plant is cheap but lowers happiness and land value nearby; solar, wind or a modern water works are cleaner but cost more.
- Gives zoning a real puzzle: where to put the ugly but cheap stuff.

### Building the work
Roads and utility hookups can be built two ways:
- **By hand:** a player walks out and builds in first person. Slow, free.
- **By crew:** post a job from the planning table, NPC workers do it over time. Fast, costs wages.

### Facility interiors
- Every utility facility is **enterable**, with a stylized interior: turbines, tanks, pumps, server racks. Machines visibly reflect load (spinning faster, lights, steam).
- A **manager's office** inside each facility with a 2D panel: output, load, staffing, wages, maintenance, efficiency, upgrades, pricing.

## Mayor ↔ CEO role

Facilities use the same ownership model as any business:
- **City-run:** players set prices, wages and maintenance directly.
- **Handed to an NPC operator:** the operator runs it under a contract and pays the city fees.
- **Co-run:** shared control and shared profit.

**Pricing:** the mayor can fix the price residents pay for a utility. If the mayor doesn't, the NPC operator sets it from their own incentives (cost, demand, competition, profit goal).

## Depends on from the prototype
- Economy tick and supply and demand pricing (grocery store).
- Building and ownership model (player-run vs NPC-run businesses).
- NPC workers and residents with a happiness value.
- Mayor's office UI (the planning table extends it).

## Open questions for later
- Exact list of building types and which utilities each needs vs is boosted by.
- How NPC developers decide what to build on a released plot.
- Can neighbouring regions also buy your surplus, or only sell to you?
- How roads affect anything beyond looks (traffic, delivery speed, land value)?
- Multiplayer: can two mayors place on the planning table at once?
