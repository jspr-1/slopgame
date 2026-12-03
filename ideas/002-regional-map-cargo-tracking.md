# 002 · Regional map & cargo tracking

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

Press **M** anywhere to open a map of your town. Zoom out far enough and it turns into a map of the surrounding (fictional) country: other cities, mines, large farms and other production sites, each making and needing certain goods. Imports and exports travel real distances, so far-away sources take longer, and every shipment is visible moving across the map.

## Core loop

1. Notice a shortage or surplus in town (mayor's office stats or a business's stock).
2. Open the map, compare sources or buyers by price, distance and travel time.
3. Order an import or send an export, using a hired transport firm or your own transport hub.
4. Watch the cargo travel; react to arrival times and delays.
5. Adjust: switch suppliers, sign contracts, build local production, or invest in your own transport.

## Systems

### The map
- Opened with **M** from anywhere (an overlay, not a physical object).
- **City level:** streets, zones, buildings and utility coverage (reuses the idea 001 planning data).
- **Region level:** zooming out fades into a stylized map of a **fictional country**: cities and resource sites as icons, linked by roads, rail and possibly ports.
- Smooth transition between the two with the scroll wheel.

### Regional nodes (other cities and sites)
- Each node has goods it produces and goods it needs, its own prices and stock.
- Lightweight markets, not fully simulated cities.
- Examples: a mining town (ore, coal), a farming region (grain, livestock), a port city (imported goods), an industrial city (tools, materials).

### Regional dynamics
- Nodes change slowly over time: a mine's output declines, a city grows and needs more food, a harvest is good or bad.
- Tuned to be **mostly stable**: real busts or booms are **rare** events, not a regular rhythm.

### Trade: import and export
- **Import:** source price + transport cost (distance × mode) = landed price. Distance also sets delivery time in game hours.
- **Export:** sell local surplus to other nodes at their price minus transport. Gives local production (farm, utilities, workshops) an outlet beyond the town.
- Cheap-but-far vs pricey-but-close is a constant tradeoff, and slow deliveries are a reason to produce locally.

### Transport
Two options, switchable per route or per good:
- **Transport firm:** pay per shipment, no management. Easy, costs more over time.
- **Own transport hub:** build a local depot, buy trucks, hire NPC drivers. Upfront cost and running wages, cheaper per shipment, and the hub can be city-run, handed to an NPC operator, or co-run (same ownership model as other businesses).

### Live cargo tracking
- Each shipment is a moving icon (truck, train, ship) along its route.
- Hover or click: goods, quantity, value, origin and destination, ETA.
- Delays can come from events later on (weather, congestion, breakdowns of your own trucks).

## Mayor ↔ CEO role
- **Mayor:** sign long-term supply contracts with other cities, invest in transport links (better road, rail siding) to cut travel time, set export policy.
- **CEO:** your businesses choose their own suppliers and buyers; NPC-run businesses do the same based on their incentives.

## Out of scope for now
- Building or buying facilities outside your own town (your own mine or farm elsewhere in the region).

## Depends on
- Economy tick and supply and demand pricing (prototype).
- Import side of the economy and the planning table (idea 001).
- Ownership model (player-run, NPC-run, co-run) for the transport hub.
- NPC workers (drivers).

## Open questions for later
- How many regional nodes to start with, and how far apart (in game hours)?
- Transport modes in the first version: trucks only, or rail and ships too?
- Can rival AI towns compete for the same goods (ties into possible competitive mode later)?
- Do all players see the same map and share cargo, or does each mayor track their own orders?
