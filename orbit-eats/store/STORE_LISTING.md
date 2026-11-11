# Orbit Eats – store listing draft

Copy these into Google Play Console (and later App Store Connect). Character
limits are Google Play's.

## App name (30)

Orbit Eats: Space Diner

## Short description (80)

Run a cosy diner across the galaxy: serve aliens, hire robots, fuel your rocket.

## Full description (4000)

Welcome aboard, Captain! Your little moon diner is about to go galactic.

Grab burgers off the grill, stack them on your tray and serve a queue of hungry aliens. Every credit you earn unlocks something new: soda machines, fryers, tables, and a crew of helpful robots that cook, carry and serve for you. Your diner keeps earning even while you're away.

FOUR PLANETS, FOUR TWISTS
- Moon Base Diner: keep the burgers hot for a Toasty Bonus.
- Frostbite Station: slippery ice floors. Slide in style, or lay Snow Mats.
- Nimbus Station: a cloud diner on floating platforms. Walk into Jump Pads and float across the gaps.
- Magma Market: the floor heats up in waves. Time your route, lay Cooling Pipes, and grab the meteors when the volcano erupts.

COLLECT A GALAXY OF ALIENS
Fill your Codex with squishy Blorps, impatient Zippers, penguin-like Penguinoids, a top-hatted Storm Baron and more. Complete a planet's cards to unlock new outfits.

BUILD YOUR ROBOT CREW
Waiter-bots, Cook-bots, Cashier-bots, a flying Drone-bot and a heat-proof Golem-bot all work while you play, and while you're offline.

KEEP COMING BACK
- Weekly Events with a new challenge and a limited-time reward every week.
- Galactic Franchise: restart your empire for Star Tokens and permanent boosts.
- A Wardrobe full of outfits, hats and robot skins.

Play one-handed in short sessions, with no timers that stop you playing. Ads are always optional rewards, never in the middle of a rush.

## Category and tags

- Category: Games › Casual (alternative: Simulation)
- Tags: idle, tycoon, casual, cooking, arcade

## Graphics (in this folder)

- App icon: `../assets/icon/icon_512.png` (512 × 512, the size Play wants; `icon.png` is the 1024 px master)
- Feature graphic: `feature_graphic.png` (1024 × 500)
- Phone screenshots: `screenshots/01_moon.png` … `05_wardrobe.png` (1080 × 1920). Regenerate with
  `godot --path . --resolution 540x960 res://tests/store_shots.tscn -- --shots=<absolute path to store/screenshots>`

## Content rating questionnaire (expected answers)

- No violence, fear, sexuality, gambling or bad language.
- Users can't interact or share content; no location sharing.
- Contains ads (AdMob, once wired up) and in-app purchases (cosmetic only, plus Remove Forced Ads).
- Target audience: 13 and over (general audience). Not designed for children, so stay out of the Designed for Families programme unless ads are made family-safe first.

## Data safety form (expected answers, once AdMob is wired up)

- Data collected: Device or other IDs (advertising ID, by AdMob), app interactions (ads), and, if analytics are sent, app activity (anonymous gameplay events).
- Shared: with Google (AdMob) for advertising.
- Encrypted in transit: yes (AdMob). Users can request deletion: game data is local only.
- Privacy policy URL: https://a-k983.github.io/orbit-eats-play/privacy.html
