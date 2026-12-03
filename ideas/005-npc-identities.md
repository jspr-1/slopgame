# 005 · NPC identities & daily lives

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

Every villager is a persistent person: name, job, workplace, home, family, income class and education level. Their identity changes as the town changes. Press **E** on anyone to see their profile. They follow real daily routines, hold their jobs for as long as it makes sense, and NPC CEOs and managers are physically present in town and can be interacted with. The town is meant to scale to **hundreds of people or more**, because rich economic and political dynamics need a real population.

## Systems

### Profile card (E)
- Portrait, name, age, family, job and workplace, home, income class, education level, mood, a couple of traits.
- Mostly icons and short labels (minimal-text rule from 003).
- Income class and education level are the groupings used by politics (004).

### Population scale: two levels of detail
Goal: hundreds or more, if computationally feasible.
- **Full detail (near the player or important):** walking body, routine, pathfinding, interactable.
- **Lightweight (far away or unimportant):** simulated as data only (job, income, spending, mood, votes), updated on the economy tick, no body or pathfinding.
- NPCs switch between levels as players move around, so the street always looks alive but the cost stays bounded.
- If needed, groups can be represented by **representatives** you can meet in detail, while the rest exist only as data.

### Daily routines and jobs
- Home → work → shopping and leisure → home, following the 20-minute day.
- Every NPC has an assigned workplace and keeps that job until there's a reason to change (promotion, firing, business closing, better offer).
- Their spending is the real demand for shops and services.
- Businesses hire from the actual population: no available workers means no staff, which ties growth to housing.

### Families and households
- Households with partners and children. Children grow up, attend school if one exists, and enter the job market.
- Household income and needs (housing size, schools, food) drive demand and political leanings.

### Changing over time
- Promotions, job loss, raises, education upgrades, moving house.
- Changes shift income class and education level, and with them political leaning (004).

### Arrivals and departures
- **People leave for valid reasons:** too little housing, no economic mobility, no educational options, long outages (001), deep unhappiness (004).
- New arrivals come when the town is attractive (jobs, housing, services), possibly visible as arrivals from the region map (002).

### Relationships with key actors
- Relationships only with **relevant actors**: store owners, NPC CEOs and managers, lobby leaders, union leaders, advisors.
- They remember how you treat them (favours, broken promises, firings), which affects deals, negotiations and politics.
- Ordinary villagers have no personal relationship, only mood.

### Hiring and firing
- **As CEO of a state-owned business:** you can hire and fire individuals directly.
- **Otherwise:** only that business's manager can (you can influence the manager).

### NPC CEOs and managers
- Physically present: they work in their office (manager's offices from 001) and walk the town.
- Talk to them, negotiate (mini-games per 003), or hire one with a personality (003).

## Ties to other ideas
- 001: outages and housing push people to leave; facility staff are real NPCs.
- 002: arrivals and departures via the region.
- 003: profile card style, NPC managers with personalities, mood bubbles.
- 004: voter groups are these people; lobby and union leaders are key actors.

## Depends on
- Economy tick and businesses (prototype).
- A level-of-detail system for NPCs (needs early performance testing).
- Housing (001 zoning).

## Open questions for later
- Target population numbers per performance tier (Mac M4 vs the 1080 PC).
- How names, faces and traits are generated.
- Do unions exist as their own actor in 004, or as part of voter groups?
