# 003 · Simple UI, deep economy

**Status:** Sketched · **Sketched on:** 2026-12-03

## Pitch

Keep the simulation deep but make it readable at a glance. The world itself shows how the economy is doing, a few simplified numbers back it up, and you steer through strategies, characters and hands-on actions instead of spreadsheets. **This is a design rule for the whole game, not one feature.**

## Rule zero: radically minimal text

Applies to every panel, menu and screen from now on (trading, facilities, mayor's office, everything):
- As little text as possible. Icons, colours and short labels over sentences.
- No explanatory blurbs in panels.
- The full economic model still runs underneath. Only the presentation is simplified.

## Systems

### 1. The world is the UI
- Shelves visibly empty when stock is low, queues at busy shops, villagers carrying shopping bags, trucks piling up at a congested warehouse.
- Villagers show mood bubbles and say short lines out loud ("bread is so expensive lately").
- Buildings look worn when underfunded and lively when thriving.
- **Plus a few simplified numbers:** not hidden entirely, just reduced to the essentials (e.g. stock %, profit/day, happiness).

### 2. Intent instead of micromanagement
- **Businesses:** pick a strategy instead of typing prices: *cheap and busy*, *balanced*, *premium*. The manager derives the numbers.
- **Taxes:** stay **continuous numbers** the mayor sets directly (not a strategy slider).
- **NPC managers with personalities** (careful, greedy, ambitious, …). Hire one, let them run a business or facility in their style, step in when you want.

### 3. Advisor council
- A small council (e.g. economy, infrastructure, citizens), each a character responsible for their sector.
- **Each advisor has an office in the Town Hall.** Walk in, get a short report on their sector with 2 to 3 key issues and suggested actions.
- **Mayor's office laptop:** status of every sector in simplified form (traffic light + a few numbers per sector).

### 4. Daily newspaper
- Delivered each in-game evening.
- **Responsive:** reports on what the players actually did (new shop opened, tax raised, outage fixed).
- **Random events, mostly undramatic:** village fair, a new family, a good harvest. Drama (bad harvest, factory fire) is occasional.
- Events can carry a decision hook ("import or subsidize?").

### 5. Hands-on mini-game interactions
- Actions are physical, not just a button press: stamp a contract on your desk, cut a ribbon at an opening, carry a crate into an empty shop, chat with an NPC to negotiate.
- **Every store and facility gets a few small mini-game style interactions** (e.g. set a price on a shelf label, restock a shelf, inspect a machine).

### 6. Village goals plus money flows
- The village voices goals ("we want a bakery", "faster internet please"). Meeting them unlocks the next stage of growth.
- **Alongside that, money in and out stays visible:** taxes, business income, import costs, wages, subsidies. Simple flow view, not a ledger.

## Ties to other ideas
- 001: facility manager's offices follow the same minimal-text, strategy-first style; ribbon cutting for new facilities.
- 002: trade menus on the map follow the minimal-text rule; newspaper reports on cargo delays and deals.

## Depends on
- Economy tick, businesses and ownership model (prototype).
- NPC villagers with happiness and simple dialogue lines.
- Town Hall interior with room for advisor offices.

## Open questions for later
- Which few numbers per business and sector make the cut?
- How many advisors, and do they disagree with each other?
- Do NPC managers' personalities change over time or with how you treat them?
