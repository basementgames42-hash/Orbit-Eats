# Orbit Eats – Arcade Idle Game Design

A free-to-play mobile arcade idle game funded by rewarded ads. Players run a diner that grows from one moon grill into a restaurant chain across the galaxy. It should feel instantly familiar to fans of arcade idle games like Burger Please and My Perfect Hotel, while standing out through its planets, aliens and collecting.

## Core Loop (Familiar Foundation)

1. **Collect** – Walk to a station and pick up the food it makes.
2. **Deliver** – Carry it to the alien customers, who pay in cash that piles up.
3. **Spend** – Stand on glowing unlock tiles to buy stations, tables and areas.
4. **Automate** – Hire robot staff to take over the busywork.
5. **Expand** – Max out a planet, fuel the rocket and fly to the next one.

The controls are one thumb with a floating joystick. Sessions should last 2–5 minutes, and the diner keeps earning while the player is away.

## What Makes It Stand Out

### 1. Every planet changes how you move

Each planet adds a light movement twist, so the core loop stays familiar but never stale.

- **Moon** – Normal movement. This is the tutorial planet.
- **Ice planet** – You slide a little on the floor, so carrying trays becomes a skill.
- **Gas giant station** – Low gravity: you can float over tables but move more slowly while carrying.
- **Lava world** – Some floor tiles heat up in cycles, so you plan your route around them.

### 2. Alien customers with personalities

Each species has a simple, readable trait:

- **Blorps** – Patient, small tips. They're the basic customer.
- **Zippers** – Impatient, but they tip big if you serve them quickly.
- **Gloomers** – They only order combos and pay double.
- **VIP aliens** – Rare and gold-glowing. Watching an ad triples their tip.

### 3. The Alien Codex (collection layer)

Every new species you serve is added to a codex with a fun card and some silly lore. Filling in the codex unlocks cosmetic rewards. This adds a reason to keep playing that pure idle games don't have.

### 4. Recipe discovery

Some stations can combine two foods, such as a burger with moon fries, to discover new menu items worth more money. Discoveries carry across planets.

### 5. Captain customization

Players customize their chef captain and their robot staff with outfits earned from the codex and events. This gives them a sense of identity and a free reward track.

### 6. Meteor Rush events

Short timed rushes where a crowd of customers arrives at once. During a rush, earnings and tips are boosted. Rushes create spikes of excitement in an otherwise calm game.

## Planet One: Moon Base Diner

1. **Start** – One grill making space burgers, a counter, and Blorp customers.
2. **First unlock** – A cosmic soda machine, adding a second order type.
3. **First hire** – A robot waiter that carries orders for you.
4. **Dining area** – Tables where customers sit and pay more.
5. **Crater fryer** – Moon fries, plus the first Gloomers ordering combos.
6. **First recipe discovery** – Burger plus fries makes the Moon Meal.
7. **Finale** – Fuel the rocket to launch to the ice planet.

Target length: about 30–45 minutes of active play spread over the first day.

## Planet One: Detailed Spec

All values are starting targets for playtesting. Keep them in a single config file (for example `balance/planet_moon.json`) so they can be tuned without code changes. The currency is Credits (₡).

### Art and Camera

- Low-poly chunky 3D, bright pastel palette, soft shadows.
- Fixed isometric-style camera at a 45° pitch, angled down, following the player smoothly. No player camera control.
- Moon theme: grey crater floor, glass dome overhead, Earth visible in the skybox.

### Player Character (Captain)

| Stat | Base | Max (after upgrades) |
| --- | --- | --- |
| Move speed | 4 m/s | 6 m/s |
| Carry capacity | 3 items | 10 items |
| Pickup time per item | 0.2 s | 0.1 s |

Items stack visibly on the captain's tray. The captain picks up and drops off automatically by walking onto a station's zone, with no tap needed.

### Map Layout (Moon Base, about 20 × 16 m)

- **South:** Entrance airlock where customers spawn and leave.
- **Centre-south:** Order counter with 3 queue spots.
- **West wall:** Grill (start) and Crater Fryer (unlock 5).
- **East wall:** Cosmic Soda Machine (unlock 2).
- **North half:** Dining area with up to 6 tables (2 seats each), unlocked in pairs.
- **North-east corner:** Robot charging bay (staff hire point).
- **North-west corner:** Rocket launch pad (finale).
- Locked areas are shown as dark tiles with a glowing price pad.

### Stations

| Station | Product | Base time | Sell price | Unlock cost |
| --- | --- | --- | --- | --- |
| Grill | Space Burger | 3 s | ₡5 | Free |
| Soda Machine | Cosmic Soda | 2 s | ₡3 | ₡150 |
| Crater Fryer | Moon Fries | 4 s | ₡4 | ₡1,200 |
| Combo Station | Moon Meal (burger + fries) | 2 s assembly | ₡15 | ₡4,000 |

Each station holds up to 6 finished items in a visible pile before it pauses.

### Intro Twist: Hot Food

Hot food gently teaches players that twists exist, before the harder ones arrive on later planets.

- Space Burgers and Moon Fries are hot items. They show a steam icon and a generous 30 s warmth timer once picked up.
- Served warm, they pay a 25% Toasty Bonus. Served cold, they pay full price, so there's no penalty on Planet One.
- The Heat Lamp unlocks at the counter for ₡900 and pauses the warmth timer.
- **Teaching:** The first time the player picks up a burger, the steam icon pulses and a hint says "Serve it hot for a bonus!" The twist is also saved as the first Field Manual card.

### Station Upgrades (3 tiers each)

| Tier | Effect | Cost multiplier (× unlock cost, Grill uses ₡100 base) |
| --- | --- | --- |
| 1 | Production time −25% | × 1 |
| 2 | Pile capacity 6 → 10 | × 2.5 |
| 3 | Sell price +50% | × 6 |

### Customers

| Species | Orders | Patience | Tip | First appears |
| --- | --- | --- | --- | --- |
| Blorp | 1 item, any single | 40 s | 0–10% | Start |
| Zipper | 1–2 items | 15 s | 50% if served in under 8 s | Soda unlock |
| Gloomer | Combos only | 30 s | Pays double | Fryer unlock |
| VIP (gold) | 2–3 items | 25 s | ×3 with rewarded ad | Dining area unlock |

- **Spawn rate:** 1 customer every 6 s at the start, falling to every 2.5 s by the end of the planet.
- **Queue:** Maximum 3 at the counter. Extra customers wait outside the airlock and leave after 20 s.
- **Seated customers** (once tables unlock) pay +20% and leave cash on the table, which the player or a robot collects.
- **Impatient customers** leave unpaid with a sad animation, with no penalty beyond lost income.

### Staff (Robots)

| Role | Job | Hire cost | Speed | Carry |
| --- | --- | --- | --- | --- |
| Cook-bot | Keeps one station running when piles are low | ₡500 | n/a | n/a |
| Waiter-bot | Carries items from stations to the counter | ₡800 | 3 m/s | 2 |
| Cashier-bot | Serves the counter, so the player doesn't have to stand there | ₡1,500 | n/a | n/a |
| Busser-bot | Collects table cash and clears tables | ₡2,500 | 3 m/s | n/a |

Each robot has 3 upgrade levels: +20% speed, +1 carry, and +20% speed again. Costs are × 1.5, × 3 and × 6 of the hire cost.

### Unlock Order and Pacing

| # | Unlock | Cost | Target time from install |
| --- | --- | --- | --- |
| 1 | Grill (free) and counter | Free | 0 min |
| 2 | Soda Machine | ₡150 | 2 min |
| 3 | First Waiter-bot | ₡800 | 5 min |
| 4 | Tables 1–2 | ₡1,000 | 8 min |
| 5 | Crater Fryer | ₡1,200 | 11 min |
| 6 | Cashier-bot | ₡1,500 | 14 min |
| 7 | Tables 3–4 | ₡2,500 | 18 min |
| 8 | Combo Station (Moon Meal discovery) | ₡4,000 | 24 min |
| 9 | Tables 5–6 and Busser-bot | ₡6,000 | 32 min |
| 10 | Rocket fuel tanks (3 × ₡5,000) | ₡15,000 | 40–45 min |

The next unlock pad is always highlighted with a bouncing arrow, so players never wonder what to do next.

### Offline Earnings

- Earn 30% of average active income per minute while away.
- Capped at 2 hours on Planet One, rising to 4 hours on later planets.
- On return, show a popup: "You earned ₡X while away!" with a \[Collect\] button and a \[Watch ad: ×3\] button.

### Tutorial (first 90 seconds)

1. A hand icon shows dragging to move. The captain walks to the grill.
2. Pick up a burger, then an arrow points to the counter.
3. Serve the first Blorp, and cash pops out with a satisfying sound.
4. Walk onto the cash pile to collect it.
5. An arrow points to the Soda Machine price pad. Stand on it to pay.
6. The tutorial ends, and the next goal hint stays visible in the top bar.

### Game Feel Checklist

- Coins fly to the HUD counter with a pitch-rising chime.
- Stacked items wobble on the tray.
- Unlocked stations drop in with a bounce and dust puff.
- Light haptic tap on every payment and unlock.
- Customers show their order in an emoji-style speech bubble above their heads.

## Twist Progression Rules

Each planet introduces exactly **one new twist** and brings back **one returning twist** from an earlier planet, never more. This makes players feel their skills growing without overwhelming casual players.

| Planet | New twist | Returning twist |
| --- | --- | --- |
| 1. Moon Base | Hot food (gentle intro, 30 s warmth timer) | None |
| 2. Frostbite Station | Ice floors | Hot food (20 s timer) |
| 3. Nimbus Station (gas giant) | Low gravity | Hot food (cools faster in thin air) |
| 4. Magma Market (lava world) | Heat-cycle floor tiles | Ice floors (a few frozen patches) |

A returning twist always plays a supporting role, never the planet's main focus.

### Twist Recap System

This helps players who return after a long break, or who start a new planet.

- **Planet intro card:** Every planet opens with a recap card showing the new twist and the returning twist. Each gets an icon, a one-line rule and a 3-second looping animation ("Ice: you slide. Stand on Snow Mats to stop.").
- **Welcome-back recap:** If a player has been away for **7 days or more**, the same recap card appears after the offline earnings popup, titled "Quick refresher, Captain!". It can be skipped with one tap.
- **Twist guide:** A "?" button on the HUD opens the current planet's twist cards at any time.
- **Contextual nudges:** The first time each session that a twist matters (for example, picking up a hot item), a small hint bubble appears for 3 s. It stops appearing after 3 successful uses per session.
- **Codex tab:** Every twist the player has seen is saved in a "Field Manual" tab in the Codex, with its card and animation.

## Planet Two: Frostbite Station (Ice Planet)

Planet Two keeps the Planet One loop adds one new twist, slippery ice floors, and brings back hot food from Planet One with a shorter timer. Prices and costs scale by about ×4, and the planet should take about 60–75 minutes of active play. Config: `balance/planet_ice.json`.

### Art and Mood

- A pale blue and white palette with pink aurora skies, a snowy diner inside a dome, and icicles on the roof edges.
- Snowfall particles plus warm orange light from the kitchen, so the kitchen reads as the cosy area.
- Music: a slower, twinkly lo-fi loop with chimes.

### Movement Twist: Ice Floors

- About 40% of the floor is ice tiles, shown with a glossy blue shine.
- On ice, the captain keeps momentum: acceleration drops to 30% and they slide about 1.5 m after the thumb is released.
- Carry penalty: when carrying more than 6 items on ice, there's a 5% chance per second of dropping the top item, which shatters with a cute animation.
- **Snow Mats** are unlockable carpets that turn ice tiles back to normal floor. They cost ₡2,000 each, with 4 placement spots. This is both a skill twist and a satisfying purchase.
- Robots aren't affected by ice, which makes them feel extra valuable here.

### Returning Twist: Hot Food

- Hot items (Snow Ramen, Lava Cocoa) show a steam icon and a 20 s warmth timer once picked up.
- Served warm, they pay full price plus a 25% Toasty Bonus. Served cold, they pay 50%.
- **Heat Lamps** (₡3,500) placed at the counter pause the warmth timer for items waiting there.

### Stations

| Station | Product | Base time | Sell price | Hot? | Unlock cost |
| --- | --- | --- | --- | --- | --- |
| Ramen Pot | Snow Ramen | 4 s | ₡20 | Yes | Free |
| Frost Freezer | Frost Pop | 2 s | ₡12 | No | ₡600 |
| Cocoa Kettle | Lava Cocoa | 3 s | ₡16 | Yes | ₡4,500 |
| Taco Grill | Snow Taco | 5 s | ₡24 | No | ₡9,000 |
| Combo Station | Blizzard Bowl (ramen + cocoa) | 2 s | ₡70 | Yes | ₡20,000 |

Station upgrade tiers use the same multipliers as Planet One.

### New Customers

| Species | Orders | Patience | Special | First appears |
| --- | --- | --- | --- | --- |
| Blorp (returning) | 1 item | 40 s | Basic | Start |
| Shiverling | Hot items only | 35 s | Tips 50% if served warm | Start |
| Penguinoid | 2–3 items | 30 s | Arrives in groups of 3, and all must be served | Cocoa unlock |
| Yeti Chef (VIP) | 3 items including a combo | 30 s | ×3 tip with ad, plus a guaranteed Codex card | Taco unlock |

- **Spawn rate:** Every 5 s at the start, falling to every 2 s by the end.
- **Blizzard event:** Every 8–10 minutes, a 45-second blizzard brings in a rush of customers with double tips, and the ice gets 20% more slippery.

### New Staff

| Role | Job | Hire cost |
| --- | --- | --- |
| Cook-bot, Waiter-bot, Cashier-bot, Busser-bot | Same as Planet One | ×4 Planet One cost |
| Plow-bot (new) | Clears shattered dropped items and keeps one ice lane gritted, so it acts as normal floor | ₡7,500 |

### Unlock Order and Pacing

| # | Unlock | Cost | Target time on planet |
| --- | --- | --- | --- |
| 1 | Ramen Pot and counter | Free | 0 min |
| 2 | Frost Freezer | ₡600 | 3 min |
| 3 | Waiter-bot | ₡3,200 | 7 min |
| 4 | Cocoa Kettle | ₡4,500 | 11 min |
| 5 | Snow Mat 1 | ₡2,000 | 13 min |
| 6 | Tables 1–2 and Heat Lamp | ₡6,000 | 18 min |
| 7 | Plow-bot | ₡7,500 | 24 min |
| 8 | Taco Grill | ₡9,000 | 30 min |
| 9 | Cashier-bot, Snow Mats 2–3, Tables 3–4 | ₡18,000 | 40 min |
| 10 | Combo Station (Blizzard Bowl discovery) | ₡20,000 | 50 min |
| 11 | Tables 5–6, Busser-bot, Snow Mat 4 | ₡30,000 | 60 min |
| 12 | Rocket fuel (3 × ₡25,000) | ₡75,000 | 70–75 min |

### New Codex Entries

- 3 species cards: Shiverling, Penguinoid and Yeti Chef.
- Completing all Planet Two cards unlocks the **Parka Captain** outfit and a frosty robot skin.

### Teaching the Twists

1. Intro card: "Frostbite Station: floors are slippery!" The first 10 s is a short practice slide towards the Ramen Pot.
2. When the player first picks up a hot item, a quick reminder appears: "Brr! Food cools faster here."
3. When the player first drops an item, a hint points to the Snow Mat pad.

## Planet Three: Nimbus Station (Gas Giant)

A floating cloud diner. **New twist:** low gravity. **Returning twist:** hot food, which cools 30% faster here. Prices and costs scale by about ×4 over Planet Two, and the planet should take about 75–90 minutes of active play. Config: `balance/planet_gas.json`.

### Art and Mood

- A diner platform floating in purple and orange clouds, with a huge striped planet in the sky.
- Platforms are linked by short gaps, and drifting jellyfish-like creatures float in the background.
- Music: a dreamy, airy synth loop.

### New Twist: Low Gravity

- The map is split into 3 floating platforms with gaps between them.
- To cross a gap, walk into a glowing **Jump Pad**. The captain floats across in an arc lasting about 1.2 s.
- While floating, items on the tray drift upward and wobble. Landing with more than 8 items has a 10% chance of one item floating away, which can be caught within 2 s.
- **Gravity Boots** (captain upgrade, ₡40,000) cut float time by 40% and stop items floating away.
- **Sky Bridges** (₡15,000 each, 2 spots) are permanent walkways that replace jump pads.
- Robots use the bridges, and fly across gaps if there's no bridge yet.

### Returning Twist: Hot Food (lighter)

- Works as on Planet Two, but the warmth timer is 14 s instead of 20 s.
- Heat Lamps return at ₡14,000.
- Only 2 of the 5 menu items are hot.

### Stations

| Station | Product | Base time | Sell price | Hot? | Unlock cost |
| --- | --- | --- | --- | --- | --- |
| Cloud Oven | Puff Pizza | 4 s | ₡80 | Yes | Free |
| Vapour Tap | Fizzy Fog | 2 s | ₡50 | No | ₡2,500 |
| Star Fryer | Comet Wings | 4 s | ₡90 | Yes | ₡18,000 |
| Cotton Spinner | Nebula Floss | 3 s | ₡70 | No | ₡35,000 |
| Combo Station | Storm Platter (pizza + wings) | 2 s | ₡280 | Yes | ₡80,000 |

### New Customers

| Species | Orders | Patience | Special | First appears |
| --- | --- | --- | --- | --- |
| Floatling | 1–2 items | 35 s | Drifts between platforms, so it may order from any counter | Start |
| Shiverling (returning) | Hot items only | 30 s | Tips 50% if served warm | Start |
| Puffer | 2 items | 25 s | Inflates while waiting, and tips more the faster it's served | Wings unlock |
| Storm Baron (VIP) | Combo plus 2 items | 30 s | ×3 tip with ad, plus a guaranteed Codex card | Floss unlock |

- Each platform has its own small counter, giving 3 counters in total.
- **Spawn rate:** Every 4.5 s at the start, falling to every 1.8 s.
- **Lightning Rush event:** Every 8–10 minutes, a 45-second storm brings in a rush of customers with double tips, and jump pads launch 20% farther.

### New Staff

| Role | Job | Hire cost |
| --- | --- | --- |
| All earlier bots | Same jobs (Plow-bot stays on Frostbite Station) | ×4 Planet Two cost |
| Drone-bot (new) | Flies items between platforms with no jump needed, carrying 3 | ₡30,000 |

### Unlock Order and Pacing

| # | Unlock | Cost | Target time on planet |
| --- | --- | --- | --- |
| 1 | Cloud Oven and main counter | Free | 0 min |
| 2 | Vapour Tap | ₡2,500 | 3 min |
| 3 | Waiter-bot | ₡12,800 | 8 min |
| 4 | Platform 2: Star Fryer and counter | ₡18,000 | 13 min |
| 5 | Heat Lamp | ₡14,000 | 17 min |
| 6 | Drone-bot | ₡30,000 | 24 min |
| 7 | Platform 3: Cotton Spinner and counter | ₡35,000 | 32 min |
| 8 | Gravity Boots | ₡40,000 | 40 min |
| 9 | Sky Bridges 1–2 and Cashier-bot | ₡54,000 | 52 min |
| 10 | Combo Station (Storm Platter discovery) | ₡80,000 | 62 min |
| 11 | Tables 1–6 and Busser-bot | ₡110,000 | 75 min |
| 12 | Rocket fuel (3 × ₡100,000) | ₡300,000 | 85–90 min |

### New Codex Entries

- 3 species cards: Floatling, Puffer and Storm Baron.
- Completing them unlocks the **Astronaut Captain** outfit and a cloud-white robot skin.
- Field Manual adds the Low Gravity card.

### Teaching the Twists

1. A recap card shows Low Gravity (new) and Hot Food (returning, now cooling faster).
2. The first jump pad is right next to the spawn point, with an arrow and a hint: "Walk into the pad to float across!"
3. When the first item floats away, the game slows down for a moment and shows a hint: "Grab it before it drifts off!"
4. When the player first picks up a hot item, a quick reminder appears: "Thin air: food cools fast here!"

## Planet Four: Magma Market (Lava World) – Launch Finale

A diner built on cooling lava rock beside a volcano. **New twist:** heat-cycle floor tiles. **Returning twist:** ice floors, as a few frozen patches from cooling vents. Prices and costs scale by about ×4 over Planet Three, and the planet should take about 90–110 minutes of active play. Config: `balance/planet_lava.json`.

### Art and Mood

- Dark basalt floors with glowing orange cracks, a smoking volcano in the background, and ember particles in the air.
- Frozen vent patches give icy blue contrast against the orange.
- Music: a punchy, drum-heavy lo-fi loop that speeds up slightly during eruptions.

### New Twist: Heat-Cycle Tiles

- About 30% of floor tiles are **magma tiles** that cycle through three states: Cool (6 s, dark), Warming (2 s, pulsing orange as a warning) and Hot (3 s, glowing).
- Stepping on a Hot tile bounces the captain back 1 m and drops 1 item. There's no damage or health, to keep it casual.
- Tiles are grouped into lanes that cycle in a wave pattern, so players learn to time their routes.
- **Cooling Pipes** (₡120,000 each, 4 spots) permanently cool a lane.
- **Heat Shield Boots** (captain upgrade, ₡250,000) let the captain cross Hot tiles without bouncing back, but still at 50% speed.
- Robots wait for tiles to cool. This makes Cooling Pipes the key purchase for automation.

### Returning Twist: Ice Patches (lighter)

- Only 4 small ice patches, near cooling vents, rather than whole floors.
- They slide the same way as on Frostbite Station, but are short enough to cross easily.
- Snow Mats return at ₡60,000.

### Stations

| Station | Product | Base time | Sell price | Unlock cost |
| --- | --- | --- | --- | --- |
| Lava Grill | Ember Steak | 4 s | ₡320 | Free |
| Obsidian Press | Magma Juice | 2 s | ₡200 | ₡10,000 |
| Fire Oven | Volcano Pie | 5 s | ₡380 | ₡75,000 |
| Smokehouse | Ash Ribs | 5 s | ₡420 | ₡150,000 |
| Combo Station | Eruption Feast (steak + pie) | 2 s | ₡1,200 | ₡350,000 |

### New Customers

| Species | Orders | Patience | Special | First appears |
| --- | --- | --- | --- | --- |
| Emberkin | 1–2 items | 35 s | Basic local customer | Start |
| Rockjaw | 3 items | 45 s | Slow and patient, but must be seated | Pie unlock |
| Flarefly | 1 item | 12 s | Very fast, and tips 100% if served in under 6 s | Ribs unlock |
| Volcano Lord (VIP) | Combo plus 2 items | 30 s | ×3 tip with ad, plus a guaranteed Codex card | Combo unlock |

- **Spawn rate:** Every 4 s at the start, falling to every 1.5 s.
- **Eruption event:** Every 8–10 minutes, a 45-second eruption speeds up all tile cycles by 30%, brings in a rush of customers with double tips, and drops bonus Credit meteors that the player can grab.

### New Staff

| Role | Job | Hire cost |
| --- | --- | --- |
| All earlier bots (except Plow-bot and Drone-bot, which stay on their home planets) | Same jobs | ×4 Planet Three cost |
| Golem-bot (new) | A heavy carrier that ignores heat tiles and carries 6, but moves at 2 m/s | ₡200,000 |

### Unlock Order and Pacing

| # | Unlock | Cost | Target time on planet |
| --- | --- | --- | --- |
| 1 | Lava Grill and counter | Free | 0 min |
| 2 | Obsidian Press | ₡10,000 | 3 min |
| 3 | Waiter-bot | ₡51,200 | 9 min |
| 4 | Cooling Pipe 1 | ₡120,000 | 15 min |
| 5 | Fire Oven and Tables 1–2 | ₡75,000 | 20 min |
| 6 | Snow Mats (2) | ₡120,000 | 27 min |
| 7 | Smokehouse | ₡150,000 | 35 min |
| 8 | Golem-bot | ₡200,000 | 45 min |
| 9 | Heat Shield Boots | ₡250,000 | 55 min |
| 10 | Cooling Pipes 2–3 and Cashier-bot | ₡340,000 | 68 min |
| 11 | Combo Station (Eruption Feast discovery) | ₡350,000 | 80 min |
| 12 | Tables 3–6, Busser-bot, Cooling Pipe 4 | ₡500,000 | 95 min |
| 13 | Galactic HQ beacon (endgame unlock) | ₡1,000,000 | 105–110 min |

### New Codex Entries

- 3 species cards: Rockjaw, Flarefly and Volcano Lord.
- Completing them unlocks the **Fire Chef** outfit and a molten robot skin.
- Field Manual adds the Heat Tiles card.

### Teaching the Twists

1. A recap card shows Heat Tiles (new) and Ice Patches (returning).
2. The first magma lane sits between the grill and counter. The first time it starts warming, the game slows briefly and shows: "Wait for it to cool, or run fast!"
3. When the player is first bounced back, a hint points to the Cooling Pipe pad.

## Endgame and Live Updates

Once players finish Planet Four, they need a reason to keep coming back until the next planet ships.

### Galactic Franchise (prestige loop)

- The Galactic HQ beacon unlocks **Franchise Mode**. The player can reset all four planets to earn **Star Tokens**, based on their total lifetime Credits.
- Star Tokens buy permanent boosts that carry across resets, such as +10% income, faster robots, longer offline caps and starting with robots already hired.
- Each replay is faster and feels powerful, which is a proven way to keep idle players.
- Codex, cosmetics and Field Manual progress are never reset.

### Weekly Events

- Rotating weekly challenges with a modifier ("Double VIPs", "Eruptions every 3 min") and limited-time cosmetics as rewards. Travel is one-way, so each event runs on whatever planet the player is on, with its goal adapted to that planet.

### Planet Roadmap

- Launch with 4 planets, then add 1 new planet about every month through live updates, aiming for about 8.
- Each new planet follows the same template: one new twist, one returning twist, new aliens, one new robot and the recap cards.
- New planets unlock immediately for players who have reached Planet Four, and trigger a push notification to bring lapsed players back.

## Monetization (Ads, Player-Friendly)

Rewarded ads (always optional):

- Double earnings for 2 minutes
- Triple your offline earnings when you return
- Triple tips from VIP aliens
- Instant speed boost for staff
- A free extra roll on the daily Mystery Crate

Interstitial ads (used sparingly):

- Only after planet transitions or long sessions, never in the middle of a rush.

Optional purchases: a one-time "Remove Forced Ads" pack and a cosmetic starter bundle.

## Retention Hooks

- **Offline earnings** – A reason to come back after a few hours.
- **Daily login rewards** – Escalating 7-day cycle.
- **Daily quests** – Short tasks such as "Serve 20 Zippers".
- **Codex completion** – Long-term collecting goal.
- **New planets** – A big "what's next" pull.
- **Weekly Meteor Rush events** – Limited-time cosmetics.

## Game Flow and Screens

The full player journey from launch to gameplay, plus every screen the game needs.

### Launch Flow

1. **Splash screen** (2 s): Studio logo.
2. **Privacy and consent:** On first launch only, show the GDPR consent prompt (EU) and the iOS App Tracking Transparency prompt. Both are required for ad networks.
3. **Loading screen:** Planet art, a progress bar, and a rotating tip ("VIP aliens tip triple!"). Load the save data here.
4. **Title screen:** On first launch only. Shows the game logo over the moon diner, plus \[Tap to Start\]. Returning players skip straight to the game.
5. **Offline earnings popup:** For returning players, if they've been away for more than 2 minutes.
6. **Daily login reward popup:** Once per day.
7. **Gameplay.**

The target from tapping the icon to playing is under 8 seconds for returning players.

### Gameplay HUD

- **Top left:** Credits counter with a coin icon.
- **Top centre:** Current goal hint ("Unlock the Soda Machine ₡150") with a progress bar.
- **Top right:** Settings gear.
- **Right side:** Boost button (rewarded ad: ×2 earnings for 2 min) with a countdown when active.
- **Bottom bar:** Upgrades, Quests and Shop buttons. Upgrades shows a gold count of what can be bought right now (and bounces when something new is affordable); the others show a dot when something is new.
- **Floating joystick:** Appears wherever the thumb touches the lower 60% of the screen.

### Menus and Screens

| Screen | Purpose | Key contents |
| --- | --- | --- |
| Upgrades | Everything to buy | New unlocks for the diner, station levels (×1 / ×10 / Max), Galactic Franchise, Captain Gear, captain and robot upgrades |
| Codex | Alien collection | Grid of species cards (locked ones are silhouettes) and progress rewards |
| Quests | Daily tasks | 3 daily quests, the 7-day login track and the reset timer |
| Shop | Purchases | Remove Ads, starter bundle and cosmetics |
| Wardrobe | Customization | Captain outfits and robot skins |
| Settings | Options | Music, SFX, haptics, notifications, language, restore purchases, privacy policy, credits |
| Pause | Quick menu | Resume, Settings, and a "Your diner keeps earning while you're away" note |

### Planet Transition

1. Fuel the rocket, which triggers a cutscene of the captain and robots boarding.
2. The rocket launch animation plays, followed by a short galaxy map flyover.
3. An interstitial ad slot appears here (skipped if Remove Ads was purchased).
4. The new planet's intro card appears, with its name and movement twist ("Ice Planet: watch your step!").
5. A one-step mini tutorial teaches the new twist.

Travel is one-way: there is no flying back to earlier planets. Franchise Mode (opened from Upgrades) restarts the loop from the Moon.

Previous planets keep earning offline at 50% of their final rate. This rewards progress and pulls players forward.

## Core Systems

### Save System

- Autosave every 10 s and on app pause or close.
- Local JSON save in Godot's user data folder, with a backup copy so a corrupted file can be recovered.
- Saved data: Credits, unlocks, upgrade levels, staff, Codex, quests, cosmetics, timestamps, ad cooldowns and settings.
- Optional later: cloud save through Google Play Games / Game Center.

### Ads Integration

- **SDK:** AdMob through a Godot plugin, with mediation added later.
- **Rewarded ads:** Always player-initiated. If no ad is loaded, hide the button instead of showing an error.
- **Interstitials:** Only at planet transitions, at most one every 3 minutes, and never within the first 5 minutes of a new install.
- **Remove Ads purchase:** Removes interstitials only. Rewarded ads stay optional.

### In-App Purchases

- Use Google Play Billing and StoreKit through Godot plugins.
- Products: Remove Ads (non-consumable), Starter Bundle (one-time) and cosmetic packs.
- Include a Restore Purchases button (required by Apple).

### Audio

- **Music:** A chill lo-fi space loop for each planet, ducked during popups.
- **SFX:** Coin chime with rising pitch on streaks, item pickup pops, unlock fanfare, customer happy and sad blips, and robot beeps.
- Separate volume sliders for music and SFX.

### Notifications

- "Your diner is full of cash!" when offline earnings hit the cap.
- "Your daily reward is ready."
- Send at most 2 per day, and let players turn them off in Settings.

### Analytics (for tuning retention)

- **Tool:** GameAnalytics or Firebase, free tier.
- **Events to track:** tutorial step completed, each unlock with the time since install, ad watched and its placement, session length, planet reached, and day 1 / day 7 return.
- Use these numbers to rebalance the pacing table.

### Accessibility and Polish

- Option to reduce screen shake and flashing.
- Colour-blind-safe order icons, using shapes as well as colours.
- Portrait orientation only, playable one-handed.
- Target 60 fps on mid-range Android phones, with a 30 fps battery saver option.

### Store Launch Checklist

- App icon, 5 or more screenshots, a 15–30 s trailer and a short description.
- A hosted privacy policy page (required for ads).
- Age rating questionnaire, with an Everyone target.
- Run a soft launch in a small market first, and check day 1 retention before the global launch.

## Asset Production (Blender)

All 3D assets are custom-built in Blender through the Blender connection, so every model shares one consistent look. Start every Blender session by pasting the style guide below before any asset prompt.

### Style Guide (paste first in every session)

> Style: chunky, cute low-poly, like a toy diorama. Rounded, slightly oversized proportions. Flat colours with no detailed textures: use one shared 256×256 palette texture and UV each face onto a colour swatch. Soft bevels on major edges (1–2 segments). No thin parts that disappear on a phone screen. Scale: 1 Blender unit = 1 metre. The captain is 1.2 m tall. Origin at the base centre, facing −Y. Apply all transforms. Poly budget: props up to 800 tris, characters up to 2,500 tris, stations up to 1,500 tris. Name objects in snake\_case. Export as .glb into `assets/models/<planet>/`.

### Shared Palette

| Use | Colours |
| --- | --- |
| Universal (all planets) | Diner red #E84855, cream #FFF4E0, chrome grey #B8C4CC, robot teal #2EC4B6, coin gold #FFC93C |
| Moon | Crater grey #8D99AE, dome blue #A8DADC, Earth blue #457B9D |
| Ice | Snow white #F1FAFF, ice blue #8ECAE6, aurora pink #FFAFCC |
| Gas giant | Cloud lilac #CDB4DB, sunset orange #FFB563, storm purple #6A4C93 |
| Lava | Basalt #2B2D42, magma orange #FF6B35, ember yellow #FFD166 |

### Asset Prompts: Shared Characters

1. **Captain:** "Create a chunky low-poly space chef captain, 1.2 m tall, with a big round head, a small rounded helmet visor pushed up, a white chef hat over the helmet, a red and cream diner jumpsuit, and stubby arms holding a flat tray in front at waist height. Add a simple armature with idle, walk, carry-walk and cheer actions."
2. **Robot base:** "Create a cute teal service robot, 0.9 m tall, with a capsule body, one big round screen face, and a hover base instead of legs. Make 4 attachment variants: chef hat (Cook-bot), tray arm (Waiter-bot), bow tie (Cashier-bot) and a little broom (Busser-bot). Add idle hover bob and move-tilt actions."
3. **Stackable items:** "Create small food items about 0.25 m wide that stack neatly on a tray: a space burger with a glowing green patty, a cosmic soda cup with a planet-ring straw, and a box of moon fries shaped like crescents."
4. **Coins and pads:** "Create a chunky gold credit coin with a star cutout, a stack-of-cash pile, and a round glowing unlock pad (2 m) with a raised rim and a slot for floating price text."

### Asset Prompts: Planet Sets

**Moon Base**

- "Create a modular moon diner kit: 2 m floor tiles in crater grey with small dents, a curved glass dome wall segment, a retro diner counter with chrome trim, a booth table for 2, and an airlock entrance door with a round window."
- "Create a space grill station 1.5 m wide with a flat griddle, two exhaust pipes and a small antenna. Then make a soda machine with three planet-shaped tap handles."
- "Create the Blorp alien, a squishy green blob 0.8 m tall with one big eye and tiny arms. Then make the Zipper, a thin lightning-yellow alien with antennae and sneakers, and the Gloomer, a droopy purple alien with a long face and a scarf."
- "Create a small cartoon rocket, 4 m tall, on a launch pad, with three fuel tank slots on the side that can show as empty or full."

**Frostbite Station**

- "Create modular ice floor tiles (glossy blue, with a slight crack pattern from geometry) and matching snow floor tiles. Add a woven snow mat that fits one 2 m tile, and icicle trim pieces for walls."
- "Create a ramen pot station with a big steaming pot, a cocoa kettle shaped like a little volcano, and a freezer chest with frost on the lid."
- "Create the Shiverling, a small fluffy alien wrapped in a blanket with chattering teeth. Then make the Penguinoid, a round penguin-like alien with goggles, and the Yeti Chef VIP, a big white furry alien with a gold chef hat."

**Nimbus Station**

- "Create floating platform sections made of puffy cloud bases with diner flooring on top, a glowing round jump pad with arrow markings, and a simple sky bridge with railings."
- "Create a cloud oven, a vapour tap with a swirling glass tank, and a cotton candy spinner."
- "Create the Floatling, a jellyfish-like alien with a glass dome head. Then make the Puffer, a round alien that can be scaled up as it inflates, and the Storm Baron VIP, a top-hatted cloud creature with a lightning-bolt cane."
- "Create the Drone-bot, the robot base with a propeller on top instead of the hover base."

**Magma Market**

- "Create basalt floor tiles and magma tiles. Each magma tile has glowing crack geometry on a separate material slot so its emission can be animated. Add a cooling pipe that lies across a lane of tiles, and a cooling vent with frost around it."
- "Create a lava grill on a rock base, a fire oven with a glowing mouth, and a smokehouse shed with a chimney."
- "Create the Emberkin, a small rock alien with glowing cracks. Then make the Rockjaw, a big slow boulder alien, the Flarefly, a tiny flame-winged alien, and the Volcano Lord VIP, a crowned magma giant."
- "Create the Golem-bot, a chunky robot made of stone blocks with the teal screen face."

### Cosmetics

- "Create captain outfit variants that swap onto the same rig: Parka Captain (puffy snow coat), Astronaut Captain (full white suit) and Fire Chef (charred apron with flame trim)."
- "Create robot skin variants by recolouring the palette: frosty, cloud-white and molten."

### Pipeline Notes

- Build in this order: the Captain, a Robot, the items and the Moon set first (needed for milestone 7), then the other planets as their milestones come up.
- After each asset, take a screenshot in Blender at the game's camera angle (45° from above), to check it's readable at phone size.
- Godot import: .glb files with the shared palette material, and emission for magma, steam and glowing pads handled by Godot shaders.

## Tech Spec (for Claude Code)

Build in **Godot 4.x with GDScript**, using a 3D scene, a portrait 1080 × 1920 base resolution and the Mobile renderer. Keep everything data-driven: no balance number should be hard-coded in scripts.

### Project Structure

```
space-diner/
  autoload/        # global singletons
  balance/         # JSON configs per planet + global.json
  scenes/
    boot/          # splash, consent, loading, title
    planets/       # moon.tscn, ice.tscn, gas.tscn, lava.tscn
    actors/        # captain, customer, robots
    stations/      # station.tscn + variants
    tiles/         # ice_tile, magma_tile, jump_pad, unlock_pad
    ui/            # hud, popups, menus
  scripts/         # matches scenes/ folders
  assets/          # models, textures, audio, fonts
  addons/          # AdMob, billing, analytics plugins
```

### Autoloads (Global Singletons)

| Autoload | Responsibility |
| --- | --- |
| EventBus | Global signals (credits\_changed, unlock\_purchased, customer\_served, twist\_triggered) |
| GameState | All runtime state: credits, unlocks, upgrades, staff, current planet, Codex |
| BalanceDB | Loads and serves the JSON configs from balance/ |
| SaveManager | Autosave, load, backup file, offline time calculation |
| Economy | Earnings, offline income, boost multipliers, Star Tokens |
| AdsManager | Rewarded and interstitial ads, cooldowns, Remove Ads flag, plus a mock mode for testing |
| IAPManager | Purchases and restore |
| AudioManager | Music per planet, SFX pooling, volume settings |
| Analytics | Event logging wrapper |
| TwistManager | Active twists per planet, recap cards, hint counts, Field Manual |

### Core Components (reusable scenes)

- **Station:** Takes a product ID from config, a production timer, an output pile with capacity, an upgrade tier and a pickup zone (Area3D). One script with variants set by config.
- **Counter:** A queue of customer slots and a serve zone.
- **UnlockPad:** A price, a target node to reveal, and a drain-credits-while-standing animation.
- **Customer:** A state machine (Spawn → Queue → Order → Wait → Pay or Leave → Despawn) with species data from config.
- **Robot:** A base class with a job state machine, using NavigationAgent3D. Subclasses: Cook, Waiter, Cashier, Busser, Plow, Drone, Golem.
- **Captain:** A CharacterBody3D with joystick input, a carry stack and a movement modifier hook used by the twists.
- **Twist modules:** Separate scripts that modify movement or items: HotFood, IceFloor, LowGravity, MagmaTile. Each planet's config lists which twists are active.

### Config Format (example)

```json
{
  "planet_id": "moon",
  "twists": { "new": "hot_food", "returning": null },
  "spawn_interval": { "start": 6.0, "end": 2.5 },
  "stations": [
    { "id": "grill", "product": "space_burger", "time": 3.0,
      "price": 5, "hot": true, "unlock_cost": 0, "capacity": 6 }
  ],
  "customers": [
    { "id": "blorp", "patience": 40, "tip": [0, 0.1], "unlock_after": null }
  ],
  "unlock_order": ["grill", "soda", "waiter_bot", "tables_1"]
}
```

### Build Milestones

Build in this order, so there's a playable game as early as possible.

1. **Greybox loop:** Captain movement, one station, a counter, customers and credits, using the Blender-built captain, burger and grill, with simple coloured shapes for everything else. Plain grey boxes are an acceptable fallback.
2. **Unlock pads and pacing:** All of Planet One's unlocks and the JSON config loading.
3. **Robots:** Waiter, Cook, Cashier and Busser using navigation.
4. **Save and offline earnings:** Close the app, reopen it and collect.
5. **HUD and menus:** Goal hint, upgrades, Codex and settings.
6. **Hot food twist and the TwistManager recap system.**
7. **Art pass for Planet One:** Low-poly assets, juice and game feel, audio.
8. **Ads and analytics:** Mock ads first, then AdMob.
9. **Boot flow:** Splash, consent, loading, title and tutorial.
10. **Planets Two to Four,** one at a time, each with its twist module.
11. **Franchise Mode, IAP and store launch prep.**

After milestone 1, test on a real phone every milestone.

### Conventions

- Use typed GDScript everywhere, and signals through EventBus rather than direct node references between systems.
- Use object pooling for customers, items and coin particles.
- Include a debug menu, removed from release builds: add credits, skip time, jump to a planet, and trigger events and twists.

## Next Steps

1. **Finish Magic War first.** This doc waits until then.
2. **Review the doc with your partner** to catch gaps and line it up with his two games.
3. **Settle the open questions** below, especially the title.
4. **Build the starter assets in Blender:** captain, space burger and grill (about 1–2 evenings), using the style guide and prompts above.
5. **Ask Claude Code for milestone 1 only:** the playable loop with the starter assets and coloured placeholder shapes. A grey-box-only version is fine if you want results faster. Real assets are preferred because they keep motivation high during testing.
6. **Play-test on a real phone.** If carrying and serving feels satisfying, move on to milestone 2. If not, tune movement and game feel before building anything else.

## Open Questions

- Final game title: Orbit Eats (working title, check app store availability)
- Art style (cute chunky 3D vs. 2.5D)
- Number of planets at launch: decided, 4 (then about 1 per month up to 8)
- Engine choice (Godot, to match Magic War)
