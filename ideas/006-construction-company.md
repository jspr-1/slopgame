# 006 · Construction company

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

All building in town goes through one construction company. You commission a project, the crew physically drives its vehicles to the site and builds it in visible stages. The company starts with simple machinery and is upgraded several times over the game: better equipment means faster builds and more projects in parallel. Players can pitch in with small mini-games like hammering on spots marked with an X or digging a hole.

## Core loop

1. Pick a plot and what to build on the planning table (001).
2. Get a quote (cost, duration) and stamp the contract (003 hands-on actions).
3. Project joins the company's queue; a crew is assigned when capacity frees up.
4. Trucks drive to the site; the building rises stage by stage.
5. Optionally help with mini-games to speed up the current stage.
6. Ribbon cutting (003) when it's done. Reinvest profits in upgrades.

## Systems

### Ownership
- **City-owned from the start.** The mayor runs it directly as CEO.
- **Can be outsourced** to an NPC CEO (same ownership model as other businesses), at the cost of less control over priorities, pricing and upgrades.

### The only builder
- **One construction company** in town for now. No rival firms.
- **Everyone uses it:** NPC developers building on released plots (001) must also commission it, so its capacity is a real bottleneck and a lever for the mayor.

### Scope: everything
- Buildings of all kinds.
- **Roads, utility lines and connections** (replaces the "send employees" option from 001).
- **Repairs**, including broken-down facilities (001 wear and breakdowns).

### Capacity: equipment + crew
- Equipment tiers, e.g. hand tools and wheelbarrow → van → excavator and truck → crane → specialist machines.
- Crew members are real villagers (005), hired from the population.
- Equipment and crew size determine **build speed** and **how many projects run in parallel**.
- Specialist teams (road crew, utilities crew) unlock or speed up specific project types.

### Visible construction
- Vehicles drive from the depot to the site using the road network (001).
- Buildings rise in stages: foundation → frame → walls → roof → finishing, with scaffolding and working crew.

### Assist mini-games
- Optional ways to speed up the current stage: hammer the X spots, dig the marked hole, carry beams, pour concrete.
- Skipping is fine, the crew finishes on its own.
- **Co-op:** players can help on different sites or the same one.

### Reliability
- **Always on time once materials are available.** No random accidents or overruns.
- The only source of delay is **materials**: they come from the warehouse and imports (002), so shortages or slow cargo hold up the build.

### Upgrades
- Buy machines, hire and train crew, add specialist teams.
- Paid from the company's earnings or the city budget.

## Economy
- Earns from contracts (city and NPC developers); pays wages, equipment and materials.
- Material demand from construction becomes a real driver for the warehouse and imports.
- With a single builder, its prices and queue order are political (004): favouring your own projects over NPC developers could anger lobbies.

## Depends on
- Planning table, roads and zoning (001).
- Warehouse and imports (prototype, 002).
- NPC villagers as crew (005).
- Ownership model and hands-on interactions (003).

## Open questions for later
- How is queue priority decided between city and NPC projects?
- Exact equipment tiers and what each unlocks.
- Can a second company be founded later (competition)?
