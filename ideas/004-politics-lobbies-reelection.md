# 004 · Politics, lobbies & reelection

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

The mayors answer to political actors: **sector lobbies** and **citizen groups by income and education**. Each has an attitude toward you that shifts with your decisions, the economy and outside events. Every 7 in-game days there's an election. A campaign office in the Town Hall helps you read voters and plan short-term wins and long-term strategy.

## Core loop

1. Govern and run businesses; actors react.
2. Check moods (campaign office, advisor reports, newspaper, villagers on the street).
3. Adjust policy, make deals, keep or make promises.
4. Campaign season: spend the campaign budget, hold events, target wavering groups.
5. Election day: win and continue, or lose office.

## Systems

### Political actors
- **Lobbies** per economic sector (e.g. farming, retail, industry, utilities, transport). Influence through money, support and their businesses.
- **Citizen groups** by income class × education level. Influence through votes (group size × mood).
- Each actor has a few preferences (taxes, food prices, jobs, internet, clean air, services…) and a **mood** score.

### What moves mood
- **Decisions:** taxes, zoning, subsidies, which businesses you open, deals you make.
- **Outcomes:** prices, jobs, outages (001), happiness, delivery delays (002).
- **Events:** newspaper stories and random events (003), regional booms or busts (002).
- Recent things weigh more; memory fades slowly.

### Elections
- **Every 7 in-game days** for now (~2.3 hours of play at 20 min/day).
- A short campaign season before election day.
- Results shown per group with faces or bars (minimal-text rule from 003).
- **Co-op:** mayors can **run together** as one ticket **or separately**. Running separately sets up the later competitive mode.
- **An NPC opponent** runs against you with their own platform and campaign.

### Losing
- Losing office is **game over**, unless:
  - another player in the session still holds office, or
  - you hold office elsewhere (another city or federal level: a later feature).

### Campaign office (Town Hall)
- A new room next to the advisor council (003), staffed by your campaign team.
- Staff give 2 to 3 suggestions: quick wins (festival, ribbon cutting, a fixed pothole) and long-term moves (school, new jobs).
- Shows which groups are wavering and what they care about.
- Campaign budget to spend on rallies, flyers, ads, door-knocking (mini-game style per 003).

### Promises
- Make campaign promises to specific groups.
- Keeping them builds trust; breaking one costs more than never promising.

### Lobby deals (some shady)
- Lobbies offer donations or support in exchange for favours (tax break, zoning change, contract).
- Favours to one actor can anger others.
- **Occasionally shady:** under-the-table deals that the newspaper can uncover as a scandal. Rare, not a constant theme.

### Actions between elections
Unhappy actors act without waiting for election day:
- **Protests** in town (visible in the world, per 003).
- **Strikes** at businesses or facilities.
- **Lobbies pulling out:** a sector's businesses reduce investment or leave town.

## Mayor ↔ CEO role
- Your own businesses are political too: favouring them over NPC businesses can anger lobbies; strong, popular businesses earn goodwill.

## Depends on
- 003: Town Hall offices, advisor council, newspaper, minimal-text UI, mini-games.
- 001: taxes, zoning, utilities and outages.
- 002: regional events.
- Villager happiness and NPC groups with income and education attributes.

## Later
- Holding office in other cities or at federal level (keeps you in the game after a local loss).
- Competitive mode built on mayors running separately.

## Open questions for later
- How many lobbies and income/education groups to start with?
- How is the NPC opponent's platform chosen (counter to your weakest groups)?
- Can scandals be covered up, and at what risk?
