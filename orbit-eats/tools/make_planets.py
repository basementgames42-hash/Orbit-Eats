"""Generates planets 5-14 (config + scene) from the compact specs below.

    python tools/make_planets.py

For each spec it writes balance/planet_<id>.json and scenes/planets/<id>.tscn
(built from Magma Market's layout: five stations, six tables, the counter),
adds the planet to global.json "planets", chains each planet's
"next_planet" to the following one, and adds the twist's Field Manual card
to global.json "twists" > "defs". Re-running it overwrites those files, so
tune the specs here rather than the generated JSON.

Each planet's twist is a ZoneFloor lane twist (see zone_floor.gd and
zone_twist.gd): lanes cycle calm -> warning -> active, and an active lane
slows, pushes, boosts, stuns, sticks or bounces the captain. Covers (the
lane "pipe" unlocks) settle a lane for good. Models come from "looks"
specs (toy_builder.gd) unless a Blender .glb with the same name exists.

Planets 5-8 (coral, dune, volt, fungi) are now hand-built: their scenes have
their own layouts and PlanetTheme scripts (scripts/planets/themes/) and their
configs their own twists (tides, sandstorm, power_outage, foraging). Their
specs stay below so the planet chain and prices line up, but this script no
longer writes their files or Field Manual cards (see HANDMADE).
"""
import collections
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BAL = os.path.join(ROOT, "balance")
SCN = os.path.join(ROOT, "scenes", "planets")
OD = collections.OrderedDict
HANDMADE = {"coral", "dune", "volt", "fungi", "gear", "candy", "bayou", "prism", "nebula", "horizon"}

# Magma Market's lane layout (known to keep stations and the counter clear),
# and its mirror image.
LANES_A = [
    {"cells": [[2, y] for y in range(8)], "phase": 0.0},
    {"cells": [[7, y] for y in range(8)], "phase": 5.5},
    {"cells": [[x, 3] for x in range(3, 7)], "phase": 2.5},
    {"cells": [[8, 5], [9, 5]], "phase": 8.0},
]
LANES_B = [
    {"cells": [[7, y] for y in range(8)], "phase": 0.0},
    {"cells": [[2, y] for y in range(8)], "phase": 5.5},
    {"cells": [[x, 3] for x in range(3, 7)], "phase": 2.5},
    {"cells": [[1, 5], [0, 5]], "phase": 8.0},
]

PLANETS = [
    {
        "id": "coral", "name": "Coral Cove", "music": "ice", "lanes": "A",
        "intro": "Coral Cove: the tide rolls in! Flooded tide pools slow you to a wade. Boardwalks keep a lane dry.",
        "twist": {"id": "tides", "name": "Tides", "effect": "slow", "slow": 0.42,
                  "rule": "Tide pools flood in cycles: you wade slowly. Boardwalks keep a lane dry.",
                  "hint": "Cross before the tide comes in!", "shout": "Splash!", "cover": "Boardwalk",
                  "look": {"style": "ripples", "calm": "#9ED8E6", "active": "#1F7FB8", "accent": "#E8FBFF", "cover": "#B07D4F"},
                  "times": [6.0, 2.0, 3.5]},
        "floor": {"a": "#EAD9B5", "b": "#DFCB9F", "grout": "#BFA67A", "grout_strength": 0.35, "sparkle": 0.3},
        "sky": ["#0B1F33", "#14425C", "#2EC4B6", "#7FD6E6"],
        "planet": {"mode": 2, "a": "#3FA7D6", "b": "#59C3C3", "c": "#FFFFFF", "rim": "#9EF0FF"},
        "map": ["#3FA7D6", "#59C3C3", "#FFD6A5"],
        "env": {"bg": [0.04, 0.12, 0.18], "ambient": [0.75, 0.95, 1.0], "outside": [0.85, 0.78, 0.6], "wall": [0.6, 0.9, 1.0]},
        "sign": "#2EC4B6",
        "decor": [{"kind": "coral", "color": "#FF7F7F", "accent": "#FFB4A2"}, {"kind": "kelp", "color": "#2A9D8F"},
                  {"kind": "bubble", "color": "#BDE0FE"}, {"kind": "coral", "color": "#C77DFF", "accent": "#FFC6FF"}, {"kind": "rock", "color": "#8D99AE"}],
        "products": [("kelp_burger", "Kelp Burger", "bun", "#F4A261", "#2A9D8F", "#FFF4E0"),
                     ("bubble_tea", "Bubble Tea", "cup", "#FFD6A5", "#3D405B", "#F1FAEE"),
                     ("pearl_sushi", "Pearl Sushi", "roll", "#1B4332", "#FF7F7F", "#FFFFFF"),
                     ("coral_chips", "Coral Chips", "box", "#2EC4B6", "#FF9F80", "#FFF4E0"),
                     ("reef_platter", "Reef Platter", "plate", "#F4A261", "#FF7F7F", "#2A9D8F")],
        "stations": [("kelp_grill", "Kelp Grill", "grill", "#8ECAE6", "#2A9D8F"),
                     ("tea_tank", "Bubble Tea Tank", "tank", "#B8C4CC", "#FFD6A5"),
                     ("sushi_bar", "Sushi Bar", "belt", "#EAD9B5", "#FF7F7F"),
                     ("chip_fryer", "Chip Fryer", "pot", "#8ECAE6", "#FF9F80"),
                     ("reef_combo", "Reef Combo Bar", "mixer", "#F1FAEE", "#2EC4B6")],
        "species": [("glubb", "Glubb", "fish", "#FF9F1C", "#FFF4E0", 2, "fins"),
                    ("shellby", "Shellby", "crab", "#E63946", "#F4A261", 2, "shell"),
                    ("drifty", "Drifty", "jelly", "#C77DFF", "#FFFFFF", 2, ""),
                    ("kraken_king", "Kraken King", "squat", "#5E60CE", "#BDE0FE", 1, "crown")],
        "lore": ["Glubbs gulp their food and then their napkins. Keep a stack handy.",
                 "Shellby carries its house everywhere, so it's always home for lunch.",
                 "Drifties go wherever the current takes them, which is usually the dessert menu.",
                 "The Kraken King rules eight seas, one for each arm. Tips in pearls."],
    },
    {
        "id": "dune", "name": "Dune Diner", "music": "lava", "lanes": "B",
        "intro": "Dune Diner: sandstorms blow down the lanes and push you sideways. Windbreaks stop a lane for good.",
        "twist": {"id": "sandstorm", "name": "Sandstorms", "effect": "push", "push_speed": 3.2,
                  "rule": "Gusts blow down the sandy lanes and push you along. Windbreaks block a lane.",
                  "hint": "Lean into the wind!", "shout": "Whoosh!", "cover": "Windbreak",
                  "look": {"style": "streaks", "calm": "#E9C46A", "active": "#C9822B", "accent": "#FFF3D6", "cover": "#8D6E63", "flow": [1, 0]},
                  "times": [6.0, 2.0, 3.0], "dirs": [[0, 1], [0, -1], [1, 0], [-1, 0]]},
        "floor": {"a": "#F2D7A6", "b": "#E8C88E", "grout": "#C9A66B", "grout_strength": 0.3, "dents": 0.08},
        "sky": ["#2B1B12", "#6B3A1F", "#FF9F1C", "#FFD166"],
        "planet": {"mode": 1, "a": "#E9C46A", "b": "#C9822B", "c": "#FFF3D6", "rim": "#FFD6A5"},
        "map": ["#E9C46A", "#C9822B", "#FF9F1C"],
        "env": {"bg": [0.16, 0.09, 0.05], "ambient": [1.0, 0.9, 0.75], "outside": [0.88, 0.7, 0.45], "wall": [1.0, 0.85, 0.6]},
        "sign": "#FF9F1C",
        "decor": [{"kind": "dune", "color": "#E9C46A"}, {"kind": "cactus", "color": "#5C9E5C", "accent": "#FF7EB6"},
                  {"kind": "rock", "color": "#B5835A"}, {"kind": "spire", "color": "#C9822B", "accent": "#FFD166"}],
        "products": [("cactus_taco", "Cactus Taco", "slice", "#F4D58D", "#5C9E5C", "#E63946"),
                     ("mirage_lemonade", "Mirage Lemonade", "cup", "#FFE066", "#FF7EB6", "#F1FAEE"),
                     ("sand_kebab", "Sand Kebab", "skewer", "#B5835A", "#E63946", "#F1FAEE"),
                     ("dune_donut", "Dune Donut", "donut", "#E9C46A", "#FF7EB6", "#FFF4E0"),
                     ("oasis_feast", "Oasis Feast", "plate", "#F4D58D", "#B5835A", "#5C9E5C")],
        "stations": [("taco_griddle", "Taco Griddle", "grill", "#C9A66B", "#E63946"),
                     ("lemon_press", "Lemon Press", "press", "#E8C88E", "#FFE066"),
                     ("kebab_spit", "Kebab Spit", "coil", "#8D6E63", "#FF9F1C"),
                     ("donut_oven", "Donut Oven", "oven", "#E8C88E", "#FF7EB6"),
                     ("oasis_combo", "Oasis Combo Bar", "mixer", "#F1FAEE", "#5C9E5C")],
        "species": [("sandling", "Sandling", "blob", "#E9C46A", "#FFF3D6", 2, "ears"),
                    ("cactoid", "Cactoid", "tall", "#5C9E5C", "#FF7EB6", 2, "spikes"),
                    ("scuttler", "Scuttler", "crab", "#B5835A", "#E9C46A", 3, ""),
                    ("sultan_sphinx", "Sultan Sphinx", "squat", "#FFD166", "#C9822B", 2, "crown")],
        "lore": ["Sandlings are mostly sand and slightly lunch. Never sneeze near one.",
                 "Cactoids give the best hugs in the galaxy, if you can survive them.",
                 "Scuttlers keep one eye on the menu and two on your fries.",
                 "The Sultan Sphinx asks a riddle before every order. The answer is always 'extra sauce'."],
    },
    {
        "id": "volt", "name": "Volt Vista", "music": "gas", "lanes": "A",
        "intro": "Volt Vista: lightning crackles down the lanes! A zap stops you cold and knocks an item off. Grounding Rods tame a lane.",
        "twist": {"id": "lightning", "name": "Lightning Lanes", "effect": "stun", "stun_seconds": 0.8,
                  "rule": "Charged lanes zap you: a short stop and one dropped item. Grounding Rods tame a lane.",
                  "hint": "Wait for the sparks to fade!", "shout": "Zap!", "cover": "Grounding Rod",
                  "look": {"style": "sparks", "calm": "#3C2A6B", "active": "#7B2CBF", "accent": "#FFF35C", "cover": "#5C677D"},
                  "times": [6.5, 2.0, 2.5]},
        "floor": {"a": "#3A3F58", "b": "#32364D", "grout": "#7B2CBF", "grout_strength": 0.45, "sparkle": 0.6},
        "sky": ["#0E0A24", "#2B1650", "#7B2CBF", "#FFF35C"],
        "planet": {"mode": 3, "a": "#5A189A", "b": "#9D4EDD", "c": "#FFF35C", "rim": "#E0AAFF"},
        "map": ["#5A189A", "#9D4EDD", "#FFF35C"],
        "env": {"bg": [0.05, 0.03, 0.12], "ambient": [0.85, 0.8, 1.0], "outside": [0.2, 0.18, 0.28], "wall": [0.8, 0.7, 1.0]},
        "sign": "#FFF35C",
        "decor": [{"kind": "pylon", "color": "#9D4EDD", "accent": "#FFF35C"}, {"kind": "rock", "color": "#3A3F58"},
                  {"kind": "spire", "color": "#5A189A", "accent": "#FFF35C"}, {"kind": "crystal", "color": "#E0AAFF", "accent": "#FFF35C"}],
        "products": [("bolt_burger", "Bolt Burger", "bun", "#C77DFF", "#FFF35C", "#3A3F58"),
                     ("charge_cola", "Charge Cola", "cup", "#3A3F58", "#FFF35C", "#E0AAFF"),
                     ("plasma_pie", "Plasma Pie", "slice", "#9D4EDD", "#FFF35C", "#FFFFFF"),
                     ("static_fries", "Static Fries", "box", "#7B2CBF", "#FFF35C", "#FFF4E0"),
                     ("storm_meal", "Storm Meal", "plate", "#C77DFF", "#9D4EDD", "#FFF35C")],
        "stations": [("arc_grill", "Arc Grill", "coil", "#5C677D", "#FFF35C"),
                     ("cola_tank", "Charge Cola Tank", "tank", "#3A3F58", "#9D4EDD"),
                     ("plasma_oven", "Plasma Oven", "oven", "#5C677D", "#C77DFF"),
                     ("spark_fryer", "Spark Fryer", "pot", "#3A3F58", "#FFF35C"),
                     ("storm_combo", "Storm Combo Bar", "mixer", "#E0AAFF", "#7B2CBF")],
        "species": [("sparkle", "Sparkle", "orb", "#FFF35C", "#FFFFFF", 1, "halo"),
                    ("ohmlet", "Ohmlet", "squat", "#9D4EDD", "#E0AAFF", 2, "antenna"),
                    ("zapper", "Zapper", "tall", "#7B2CBF", "#FFF35C", 3, "antenna"),
                    ("storm_baron", "Storm Baron", "cone", "#3A3F58", "#FFF35C", 2, "crown")],
        "lore": ["Sparkles hum when they're hungry, which is always.",
                 "Ohmlets resist everything except a second dessert.",
                 "Zappers run on 9 volts and spite. Serve them fast.",
                 "The Storm Baron owns every cloud on Volt Vista and tips in pure lightning."],
    },
    {
        "id": "fungi", "name": "Fungi Grove", "music": "moon", "lanes": "B",
        "intro": "Fungi Grove: bouncy caps pop up in the lanes and bounce you back. Moss Mats flatten a lane.",
        "twist": {"id": "bounce_caps", "name": "Bounce Caps", "effect": "bounce",
                  "rule": "Popped-up caps bounce you back and knock an item off. Moss Mats flatten a lane.",
                  "hint": "Wait for the caps to sink!", "shout": "Boing!", "cover": "Moss Mat",
                  "look": {"style": "bubbles", "calm": "#7BAE7F", "active": "#E36397", "accent": "#FFE5EC", "cover": "#4F7942"},
                  "times": [6.0, 2.0, 3.0]},
        "floor": {"a": "#7BAE7F", "b": "#6E9F72", "grout": "#4F7942", "grout_strength": 0.4, "dents": 0.1},
        "sky": ["#101F14", "#2D4A2F", "#E36397", "#B5E48C"],
        "planet": {"mode": 1, "a": "#6E9F72", "b": "#E36397", "c": "#FFE5EC", "rim": "#B5E48C"},
        "map": ["#6E9F72", "#E36397", "#FFE5EC"],
        "env": {"bg": [0.06, 0.12, 0.07], "ambient": [0.9, 1.0, 0.85], "outside": [0.35, 0.5, 0.33], "wall": [0.8, 1.0, 0.8]},
        "sign": "#E36397",
        "decor": [{"kind": "mushroom", "color": "#E36397", "accent": "#FFE5EC"}, {"kind": "tree", "color": "#52B788", "accent": "#B5E48C"},
                  {"kind": "mushroom", "color": "#F4A261", "accent": "#FFF4E0"}, {"kind": "rock", "color": "#6C757D"}],
        "products": [("shroom_burger", "Shroom Burger", "bun", "#D4A373", "#6C584C", "#B5E48C"),
                     ("spore_soda", "Spore Soda", "cup", "#E36397", "#B5E48C", "#FFE5EC"),
                     ("truffle_bowl", "Truffle Bowl", "bowl", "#6C584C", "#D4A373", "#FFE5EC"),
                     ("moss_rolls", "Moss Rolls", "roll", "#52B788", "#E36397", "#FFF4E0"),
                     ("grove_feast", "Grove Feast", "plate", "#D4A373", "#6C584C", "#52B788")],
        "stations": [("log_grill", "Log Grill", "grill", "#6C584C", "#E36397"),
                     ("spore_tap", "Spore Tap", "tap", "#7BAE7F", "#E36397"),
                     ("truffle_pot", "Truffle Pot", "pot", "#6C584C", "#D4A373"),
                     ("moss_roller", "Moss Roller", "belt", "#7BAE7F", "#52B788"),
                     ("grove_combo", "Grove Combo Bar", "mixer", "#FFE5EC", "#52B788")],
        "species": [("puffcap", "Puffcap", "cone", "#E36397", "#FFE5EC", 2, "leaf"),
                    ("mossle", "Mossle", "blob", "#52B788", "#B5E48C", 2, "ears"),
                    ("sporeling", "Sporeling", "orb", "#F4A261", "#FFF4E0", 1, "antenna"),
                    ("myco_monarch", "Myco Monarch", "squat", "#6C584C", "#E36397", 2, "crown")],
        "lore": ["Puffcaps sneeze glitter when they laugh. Bring a broom.",
                 "Mossles grow a little every time you compliment them.",
                 "Sporelings float in, eat, and float out without paying attention to gravity.",
                 "The Myco Monarch is 4,000 years old and still orders the kids' menu."],
    },
    {
        "id": "gear", "name": "Gearworks", "music": "gas", "lanes": "A",
        "intro": "Gearworks: conveyor belts run through the factory floor and carry you along. Belt Brakes stop a lane.",
        "twist": {"id": "conveyors", "name": "Conveyor Belts", "effect": "push", "push_speed": 3.6,
                  "rule": "Running belts carry you along. Use them, or fit Belt Brakes to stop a lane.",
                  "hint": "Ride the belt the right way!", "shout": "Whirr!", "cover": "Belt Brake",
                  "look": {"style": "chevrons", "calm": "#5C677D", "active": "#3A3F58", "accent": "#FFB703", "cover": "#B8C4CC", "flow": [0, 1]},
                  "times": [5.0, 1.5, 4.5], "dirs": [[0, -1], [0, 1], [-1, 0], [1, 0]]},
        "floor": {"a": "#8D99AE", "b": "#7E8A9F", "grout": "#5C677D", "grout_strength": 0.5},
        "sky": ["#121418", "#2B2F38", "#FFB703", "#8D99AE"],
        "planet": {"mode": 4, "a": "#5C677D", "b": "#FFB703", "c": "#B8C4CC", "rim": "#FFD166"},
        "map": ["#5C677D", "#FFB703", "#B8C4CC"],
        "env": {"bg": [0.07, 0.08, 0.1], "ambient": [1.0, 0.95, 0.85], "outside": [0.3, 0.32, 0.36], "wall": [0.85, 0.9, 1.0]},
        "sign": "#FFB703",
        "decor": [{"kind": "gear", "color": "#8D99AE", "accent": "#FFB703"}, {"kind": "pylon", "color": "#5C677D", "accent": "#FFB703"},
                  {"kind": "rock", "color": "#4A4E69"}, {"kind": "gear", "color": "#FFB703", "accent": "#5C677D"}],
        "products": [("bolt_nugget", "Bolt Nuggets", "box", "#5C677D", "#FFB703", "#FFF4E0"),
                     ("oil_shake", "Oil Shake", "cup", "#2B2D42", "#FFB703", "#B8C4CC"),
                     ("cog_cake", "Cog Cake", "donut", "#B8C4CC", "#FFB703", "#FFF4E0"),
                     ("piston_pie", "Piston Pie", "slice", "#D4A373", "#E63946", "#B8C4CC"),
                     ("factory_feast", "Factory Feast", "plate", "#5C677D", "#B8C4CC", "#FFB703")],
        "stations": [("nugget_press", "Nugget Press", "press", "#8D99AE", "#FFB703"),
                     ("shake_mixer", "Shake Mixer", "mixer", "#5C677D", "#2B2D42"),
                     ("cog_oven", "Cog Oven", "oven", "#8D99AE", "#FFB703"),
                     ("pie_line", "Pie Line", "belt", "#8D99AE", "#E63946"),
                     ("gear_combo", "Gear Combo Bar", "coil", "#B8C4CC", "#FFB703")],
        "species": [("bolty", "Bolty", "squat", "#B8C4CC", "#FFB703", 2, "antenna"),
                    ("sprocket", "Sprocket", "orb", "#FFB703", "#5C677D", 1, "halo"),
                    ("piston_pete", "Piston Pete", "tall", "#5C677D", "#B8C4CC", 2, "horns"),
                    ("overseer", "The Overseer", "cone", "#2B2D42", "#FFB703", 3, "crown")],
        "lore": ["Boltys are screwed together a bit loose and laugh at everything.",
                 "Sprockets spin when they're happy. Stand back.",
                 "Piston Pete has never missed a lunch break in 300 shifts.",
                 "The Overseer watches all three conveyor lines with all three eyes."],
    },
    {
        "id": "candy", "name": "Sugar Moon", "music": "moon", "lanes": "B",
        "intro": "Sugar Moon: caramel floods the lanes and sticks to your boots. Gumdrop Paths keep a lane clear.",
        "twist": {"id": "caramel", "name": "Caramel Floods", "effect": "slow", "slow": 0.38,
                  "rule": "Warm caramel floods the lanes and slows you right down. Gumdrop Paths keep a lane clear.",
                  "hint": "Don't get stuck in the caramel!", "shout": "Squelch!", "cover": "Gumdrop Path",
                  "look": {"style": "bubbles", "calm": "#F6BD60", "active": "#B5651D", "accent": "#FFE8C2", "cover": "#FF8FAB"},
                  "times": [6.0, 2.0, 3.5]},
        "floor": {"a": "#FFE5EC", "b": "#FFD6E0", "grout": "#FF8FAB", "grout_strength": 0.4, "sparkle": 0.5},
        "sky": ["#2A0F2E", "#5C2160", "#FF8FAB", "#A0E7E5"],
        "planet": {"mode": 2, "a": "#FFC8DD", "b": "#A0E7E5", "c": "#FFFFFF", "rim": "#FF8FAB"},
        "map": ["#FFC8DD", "#A0E7E5", "#FFFFFF"],
        "env": {"bg": [0.16, 0.06, 0.18], "ambient": [1.0, 0.9, 0.95], "outside": [1.0, 0.82, 0.88], "wall": [1.0, 0.8, 0.9]},
        "sign": "#FF8FAB",
        "decor": [{"kind": "candy", "color": "#FF8FAB", "accent": "#FFFFFF"}, {"kind": "candy", "color": "#A0E7E5", "accent": "#FFF3B0"},
                  {"kind": "mushroom", "color": "#FFC8DD", "accent": "#FFFFFF"}, {"kind": "tree", "color": "#FFAFCC", "accent": "#FFF3B0"}],
        "products": [("gummy_burger", "Gummy Burger", "bun", "#FFAFCC", "#A0E7E5", "#FFF3B0"),
                     ("fizz_float", "Fizz Float", "cup", "#A0E7E5", "#FF8FAB", "#FFFFFF"),
                     ("taffy_twist", "Taffy Twist", "skewer", "#FF8FAB", "#FFF3B0", "#FFFFFF"),
                     ("sprinkle_cone", "Sprinkle Cone", "cone", "#F6BD60", "#FFC8DD", "#A0E7E5"),
                     ("sugar_feast", "Sugar Feast", "plate", "#FFAFCC", "#F6BD60", "#A0E7E5")],
        "stations": [("gummy_grill", "Gummy Grill", "grill", "#FFC8DD", "#FF8FAB"),
                     ("float_fountain", "Float Fountain", "tap", "#A0E7E5", "#FF8FAB"),
                     ("taffy_puller", "Taffy Puller", "coil", "#FFF3B0", "#FF8FAB"),
                     ("cone_dome", "Cone Dome", "dome", "#FFE5EC", "#F6BD60"),
                     ("sugar_combo", "Sugar Combo Bar", "mixer", "#FFFFFF", "#FF8FAB")],
        "species": [("gumdrop", "Gumdrop", "cone", "#FF8FAB", "#FFF3B0", 2, ""),
                    ("lollo", "Lollo", "orb", "#A0E7E5", "#FFFFFF", 2, "antenna"),
                    ("marshmallow", "Marshmallow", "squat", "#FFFFFF", "#FFC8DD", 2, "ears"),
                    ("candy_queen", "Candy Queen", "tall", "#FFAFCC", "#F6BD60", 2, "crown")],
        "lore": ["Gumdrops bounce when they walk and squeak when they sit.",
                 "Lollos lick everything. Wipe the menu after.",
                 "Marshmallows are soft-spoken and softer-everything-else.",
                 "The Candy Queen's crown is made of rock candy, and so is her temper."],
    },
    {
        "id": "bayou", "name": "Gloop Bayou", "music": "ice", "lanes": "A",
        "intro": "Gloop Bayou: sticky goo bubbles up in the lanes and glues your feet for a moment. Lily Pads cover a lane.",
        "twist": {"id": "goo", "name": "Sticky Goo", "effect": "stick", "stun_seconds": 0.6,
                  "rule": "Bubbling goo glues your feet for a moment. Lily Pads cover a lane.",
                  "hint": "Hop over when the goo settles!", "shout": "Gloop!", "cover": "Lily Pad",
                  "look": {"style": "bubbles", "calm": "#6A994E", "active": "#386641", "accent": "#C7F464", "cover": "#A7C957"},
                  "times": [6.0, 2.0, 3.0]},
        "floor": {"a": "#5E7D57", "b": "#55704F", "grout": "#3C5233", "grout_strength": 0.45, "dents": 0.12},
        "sky": ["#0D1A12", "#23402C", "#C7F464", "#6A994E"],
        "planet": {"mode": 3, "a": "#386641", "b": "#6A994E", "c": "#C7F464", "rim": "#A7C957"},
        "map": ["#386641", "#6A994E", "#C7F464"],
        "env": {"bg": [0.04, 0.09, 0.06], "ambient": [0.85, 1.0, 0.8], "outside": [0.25, 0.35, 0.22], "wall": [0.75, 1.0, 0.7]},
        "sign": "#C7F464",
        "decor": [{"kind": "tree", "color": "#386641", "accent": "#6A994E"}, {"kind": "kelp", "color": "#6A994E"},
                  {"kind": "bubble", "color": "#C7F464"}, {"kind": "mushroom", "color": "#A7C957", "accent": "#F2E8CF"}],
        "products": [("swamp_burger", "Swamp Burger", "bun", "#BC6C25", "#6A994E", "#F2E8CF"),
                     ("gloop_juice", "Gloop Juice", "cup", "#A7C957", "#386641", "#F2E8CF"),
                     ("gumbo_bowl", "Gumbo Bowl", "bowl", "#BC6C25", "#A7C957", "#F2E8CF"),
                     ("frog_fritters", "Frog Fritters", "box", "#6A994E", "#DDA15E", "#F2E8CF"),
                     ("bayou_boil", "Bayou Boil", "plate", "#BC6C25", "#DDA15E", "#6A994E")],
        "stations": [("swamp_grill", "Swamp Grill", "grill", "#6C584C", "#A7C957"),
                     ("gloop_press", "Gloop Press", "press", "#5E7D57", "#C7F464"),
                     ("gumbo_pot", "Gumbo Pot", "pot", "#6C584C", "#BC6C25"),
                     ("fritter_fryer", "Fritter Fryer", "pot", "#5E7D57", "#DDA15E"),
                     ("bayou_combo", "Bayou Combo Bar", "mixer", "#F2E8CF", "#386641")],
        "species": [("croakle", "Croakle", "blob", "#6A994E", "#F2E8CF", 2, "ears"),
                    ("gloopy", "Gloopy", "jelly", "#A7C957", "#FFFFFF", 1, ""),
                    ("mudskip", "Mudskip", "fish", "#BC6C25", "#F2E8CF", 2, "fins"),
                    ("bog_boss", "Bog Boss", "squat", "#386641", "#C7F464", 3, "crown")],
        "lore": ["Croakles sing for their supper. Off-key, but enthusiastically.",
                 "Gloopies leave a little trail wherever they go. Sorry, cleaner-bots.",
                 "Mudskips skip lunch, then come back for two.",
                 "The Bog Boss has never once been on time and has never once apologised."],
    },
    {
        "id": "prism", "name": "Prism Peak", "music": "ice", "lanes": "B",
        "intro": "Prism Peak: crystal speedways light up and zoom you along. Fast, but easy to overshoot! Crystal Rails smooth a lane.",
        "twist": {"id": "speedways", "name": "Crystal Speedways", "effect": "boost", "boost": 1.9,
                  "rule": "Lit-up speedways zoom you along at nearly double speed. Mind the counter!",
                  "hint": "Ride the light, then brake!", "shout": "Zoom!", "cover": "Crystal Rail",
                  "look": {"style": "glitter", "calm": "#BDE0FE", "active": "#A2D2FF", "accent": "#FFFFFF", "cover": "#CDB4DB"},
                  "times": [5.0, 1.5, 5.0]},
        "floor": {"a": "#E8E8F4", "b": "#DCDCEF", "grout": "#A2D2FF", "grout_strength": 0.4, "sparkle": 1.0},
        "sky": ["#10122B", "#2C2F5E", "#A2D2FF", "#FFC8DD"],
        "planet": {"mode": 2, "a": "#CDB4DB", "b": "#A2D2FF", "c": "#FFFFFF", "rim": "#FFC8DD"},
        "map": ["#CDB4DB", "#A2D2FF", "#FFFFFF"],
        "env": {"bg": [0.06, 0.07, 0.16], "ambient": [0.9, 0.92, 1.0], "outside": [0.75, 0.78, 0.9], "wall": [0.8, 0.9, 1.0]},
        "sign": "#A2D2FF",
        "decor": [{"kind": "crystal", "color": "#A2D2FF", "accent": "#FFC8DD"}, {"kind": "crystal", "color": "#CDB4DB", "accent": "#FFFFFF"},
                  {"kind": "spire", "color": "#BDE0FE", "accent": "#FFFFFF"}, {"kind": "ring", "color": "#FFC8DD", "accent": "#FFFFFF"}],
        "products": [("prism_burger", "Prism Burger", "bun", "#CDB4DB", "#A2D2FF", "#FFFFFF"),
                     ("crystal_soda", "Crystal Soda", "cup", "#BDE0FE", "#FFC8DD", "#FFFFFF"),
                     ("geode_pie", "Geode Pie", "slice", "#6D597A", "#A2D2FF", "#FFFFFF"),
                     ("gem_drops", "Gem Drops", "orb", "#FFC8DD", "#A2D2FF", "#FFFFFF"),
                     ("prism_platter", "Prism Platter", "plate", "#CDB4DB", "#FFC8DD", "#A2D2FF")],
        "stations": [("prism_grill", "Prism Grill", "crystal", "#E8E8F4", "#A2D2FF"),
                     ("soda_spring", "Crystal Spring", "tank", "#DCDCEF", "#BDE0FE"),
                     ("geode_oven", "Geode Oven", "oven", "#CDB4DB", "#6D597A"),
                     ("gem_dome", "Gem Dome", "dome", "#E8E8F4", "#FFC8DD"),
                     ("prism_combo", "Prism Combo Bar", "crystal", "#FFFFFF", "#CDB4DB")],
        "species": [("shardling", "Shardling", "cone", "#A2D2FF", "#FFFFFF", 2, "spikes"),
                    ("glimmer", "Glimmer", "orb", "#FFC8DD", "#FFFFFF", 1, "halo"),
                    ("quartzo", "Quartzo", "squat", "#CDB4DB", "#E8E8F4", 2, "horns"),
                    ("prism_empress", "Prism Empress", "tall", "#BDE0FE", "#FFC8DD", 2, "crown")],
        "lore": ["Shardlings are sharp dressers and sharper elbows.",
                 "Glimmers sparkle brighter after a good meal. Feed them well.",
                 "Quartzos are slow, solid and always order the same thing.",
                 "The Prism Empress splits every bill seven ways, one per colour."],
    },
    {
        "id": "nebula", "name": "Nebula Night", "music": "gas", "lanes": "A",
        "intro": "Nebula Night: swirling star currents drift through the diner and carry you off course. Anchor Plates still a lane.",
        "twist": {"id": "star_currents", "name": "Star Currents", "effect": "push", "push_speed": 2.8,
                  "rule": "Glowing star currents drift you along. Anchor Plates still a lane.",
                  "hint": "Go with the flow, or wait it out!", "shout": "Wheee!", "cover": "Anchor Plate",
                  "look": {"style": "glitter", "calm": "#3C1F5C", "active": "#7B2CBF", "accent": "#FFC8DD", "cover": "#5C677D", "flow": [1, 1]},
                  "times": [6.0, 2.0, 3.5], "dirs": [[1, 0], [-1, 0], [0, 1], [0, -1]]},
        "floor": {"a": "#2B2D52", "b": "#26284A", "grout": "#7B2CBF", "grout_strength": 0.4, "sparkle": 1.0},
        "sky": ["#05040F", "#1B1240", "#FF8FC0", "#7B2CBF"],
        "planet": {"mode": 3, "a": "#3C1F5C", "b": "#FF8FC0", "c": "#7FD6E6", "rim": "#FFC8DD"},
        "map": ["#3C1F5C", "#FF8FC0", "#7FD6E6"],
        "env": {"bg": [0.02, 0.01, 0.07], "ambient": [0.8, 0.8, 1.0], "outside": [0.16, 0.14, 0.3], "wall": [0.85, 0.75, 1.0]},
        "sign": "#FF8FC0",
        "decor": [{"kind": "ring", "color": "#7B2CBF", "accent": "#FFC8DD"}, {"kind": "spire", "color": "#3C1F5C", "accent": "#7FD6E6"},
                  {"kind": "bubble", "color": "#FF8FC0"}, {"kind": "crystal", "color": "#7FD6E6", "accent": "#FFC8DD"}],
        "products": [("nova_burger", "Nova Burger", "bun", "#7B2CBF", "#FF8FC0", "#FFF3B0"),
                     ("stardust_shake", "Stardust Shake", "cup", "#3C1F5C", "#7FD6E6", "#FFFFFF"),
                     ("comet_kebab", "Comet Kebab", "skewer", "#FF8FC0", "#7FD6E6", "#FFFFFF"),
                     ("galaxy_donut", "Galaxy Donut", "donut", "#3C1F5C", "#FF8FC0", "#FFFFFF"),
                     ("cosmos_feast", "Cosmos Feast", "plate", "#7B2CBF", "#7FD6E6", "#FF8FC0")],
        "stations": [("nova_grill", "Nova Grill", "grill", "#3C1F5C", "#FF8FC0"),
                     ("stardust_tap", "Stardust Tap", "tap", "#2B2D52", "#7FD6E6"),
                     ("comet_spit", "Comet Spit", "coil", "#3C1F5C", "#FF8FC0"),
                     ("galaxy_oven", "Galaxy Oven", "oven", "#2B2D52", "#7B2CBF"),
                     ("cosmos_combo", "Cosmos Combo Bar", "crystal", "#FFC8DD", "#7B2CBF")],
        "species": [("twinkle", "Twinkle", "orb", "#FFF3B0", "#FFFFFF", 1, "halo"),
                    ("nebulon", "Nebulon", "jelly", "#7B2CBF", "#FF8FC0", 2, ""),
                    ("voidle", "Voidle", "blob", "#1B1240", "#7FD6E6", 3, "antenna"),
                    ("star_sovereign", "Star Sovereign", "cone", "#FF8FC0", "#FFF3B0", 2, "crown")],
        "lore": ["Twinkles are baby stars. They eat light and sometimes fries.",
                 "Nebulons drift in sideways and leave in a different colour.",
                 "Voidles absorb everything, including the joke you just told.",
                 "The Star Sovereign has seen galaxies born and still can't pick a drink."],
    },
    {
        "id": "horizon", "name": "Event Horizon", "music": "lava", "lanes": "B",
        "intro": "Event Horizon: the last diner before the black hole. Time slips freeze you for a moment and shake an item loose. Stabilisers fix a lane.",
        "twist": {"id": "time_slips", "name": "Time Slips", "effect": "stun", "stun_seconds": 0.7,
                  "rule": "Time slips freeze you for a moment and shake an item loose. Stabilisers fix a lane.",
                  "hint": "Step in after the ripple passes!", "shout": "Whoa!", "cover": "Stabiliser",
                  "look": {"style": "ripples", "calm": "#1B1B2F", "active": "#5E548E", "accent": "#FFB4A2", "cover": "#9F86C0"},
                  "times": [6.0, 2.0, 2.5]},
        "floor": {"a": "#2E2B3F", "b": "#29263A", "grout": "#5E548E", "grout_strength": 0.45, "sparkle": 0.4},
        "sky": ["#030208", "#1A1230", "#FFB4A2", "#5E548E"],
        "planet": {"mode": 4, "a": "#0B0B12", "b": "#FFB4A2", "c": "#FFD6A5", "rim": "#FFB4A2"},
        "map": ["#16131F", "#FFB4A2", "#FFD6A5"],
        "env": {"bg": [0.01, 0.01, 0.03], "ambient": [0.95, 0.85, 0.9], "outside": [0.12, 0.1, 0.16], "wall": [1.0, 0.8, 0.75]},
        "sign": "#FFB4A2",
        "decor": [{"kind": "ring", "color": "#FFB4A2", "accent": "#0B0B12"}, {"kind": "spire", "color": "#5E548E", "accent": "#FFB4A2"},
                  {"kind": "rock", "color": "#2E2B3F"}, {"kind": "crystal", "color": "#9F86C0", "accent": "#FFD6A5"}],
        "products": [("singularity_burger", "Singularity Burger", "bun", "#2E2B3F", "#FFB4A2", "#FFD6A5"),
                     ("warp_cola", "Warp Cola", "cup", "#5E548E", "#FFB4A2", "#FFFFFF"),
                     ("quasar_pie", "Quasar Pie", "slice", "#FFD6A5", "#5E548E", "#FFFFFF"),
                     ("dark_matter_fries", "Dark Matter Fries", "box", "#16131F", "#FFB4A2", "#FFD6A5"),
                     ("horizon_feast", "Horizon Feast", "plate", "#2E2B3F", "#FFD6A5", "#FFB4A2")],
        "stations": [("gravity_grill", "Gravity Grill", "coil", "#2E2B3F", "#FFB4A2"),
                     ("warp_tank", "Warp Tank", "tank", "#2E2B3F", "#5E548E"),
                     ("quasar_oven", "Quasar Oven", "oven", "#5E548E", "#FFD6A5"),
                     ("matter_fryer", "Matter Fryer", "pot", "#2E2B3F", "#FFB4A2"),
                     ("horizon_combo", "Horizon Combo Bar", "crystal", "#9F86C0", "#FFB4A2")],
        "species": [("blinkit", "Blinkit", "orb", "#FFB4A2", "#FFFFFF", 1, "halo"),
                    ("tempo", "Tempo", "tall", "#5E548E", "#FFD6A5", 2, "antenna"),
                    ("graviton", "Graviton", "squat", "#2E2B3F", "#FFB4A2", 2, "horns"),
                    ("void_emperor", "Void Emperor", "cone", "#0B0B12", "#FFD6A5", 3, "crown")],
        "lore": ["Blinkits are here, then there, then asking for ketchup.",
                 "Tempos arrive before they order and leave before they finish.",
                 "Gravitons pull up a chair. And the table. And the next table.",
                 "The Void Emperor has eaten a star. He says your fries are better."],
    },
]


def money(x):
    """Round to 2 significant figures."""
    if x < 100:
        return int(round(x))
    mag = 10 ** (len(str(int(x))) - 2)
    return int(round(x / mag) * mag)


def build_config(p, index, nxt):
    m = 4 ** (index - 3)  # x4 per planet over Magma Market (index 3)
    pid = p["id"]
    tw = p["twist"]
    prods = p["products"]
    st = p["stations"]
    sp = p["species"]
    base_prices = [320, 200, 380, 420, 1200]
    cfg = OD()
    cfg["planet_id"] = pid
    cfg["display_name"] = p["name"]
    cfg["music"] = p["music"]
    cfg["sign_color"] = p["sign"]
    cfg["next_planet_name"] = nxt["name"] if nxt else ""
    cfg["next_planet"] = nxt["id"] if nxt else ""
    if not nxt:
        cfg["complete_goal"] = "FUELED! MORE PLANETS SOON"
    cfg["intro_line"] = p["intro"]
    cfg["twists"] = {"new": tw["id"], "returning": "hot_food"}
    lanes_src = LANES_A if p["lanes"] == "A" else LANES_B
    lanes = []
    for i, l in enumerate(lanes_src):
        lane = OD([("id", "lane_%d" % (i + 1)), ("pipe", "%s_%d" % (tw["id"], i + 1)), ("phase", l["phase"]), ("cells", l["cells"])])
        if "dirs" in tw:
            lane["dir"] = tw["dirs"][i]
        lanes.append(lane)
    tcfg = OD()
    tcfg["name"] = tw["name"]
    tcfg["rule"] = tw["rule"]
    tcfg["hint"] = tw["hint"]
    tcfg["effect"] = tw["effect"]
    for k in ("slow", "push_speed", "boost", "stun_seconds"):
        if k in tw:
            tcfg[k] = tw[k]
    tcfg["shout"] = tw["shout"]
    tcfg["warning_hint"] = tw["hint"]
    tcfg["contact_hint"] = "%s! %ss settle a lane for good: look for them in Upgrades." % (tw["shout"].rstrip("!"), tw["cover"])
    tcfg["cool_time"], tcfg["warming_time"], tcfg["hot_time"] = tw["times"]
    tcfg["wave_step"] = 0.35
    tcfg["look"] = tw["look"]
    tcfg["lanes"] = lanes
    cfg[tw["id"]] = tcfg
    cfg["hot_food"] = {"warmth_time": 14.0, "warm_bonus": 0.25, "cold_multiplier": 1.0, "hint": "Serve it hot for a bonus!"}
    cfg["spawn_interval"] = {"start": 4.0, "end": 1.5}
    cfg["offline"] = {"income_ratio": 0.3, "cap_hours": 4.0}
    cfg["floor"] = p["floor"]
    cfg["look"] = {"sky": p["sky"], "planet": p["planet"], "map": p["map"]}
    cfg["decor"] = {"props": p["decor"]}
    products = []
    for i, (iid, name, *_r) in enumerate(prods):
        pr = OD([("id", iid), ("name", name), ("price", money(base_prices[i] * m))])
        if i in (0, 2):
            pr["hot"] = True
        if i == 4:
            pr["combo"] = [prods[0][0], prods[2][0]]
        products.append(pr)
    cfg["products"] = products
    unlock_costs = [0, 10000, 75000, 150000, 350000]
    times = [4.0, 2.0, 5.0, 5.0, 2.0]
    stations = []
    for i, (sid, name, *_r) in enumerate(st):
        s = OD([("id", sid), ("name", name), ("product", prods[i][0]), ("time", times[i]),
                ("unlock_cost", money(unlock_costs[i] * m)), ("capacity", 6)])
        if i == 0:
            s["upgrade_base_cost"] = money(6400 * m)
        if i == 4:
            s["inputs"] = [prods[0][0], prods[2][0]]
            s["input_capacity"] = 6
        stations.append(s)
    cfg["stations"] = stations
    cfg["station_upgrades_after"] = st[1][0]
    cfg["station_level_cost_multiplier"] = 0.43
    tmpl = [
        (4, "A local regular. Orders 1–2 items.", [1, 2], "any", 35, [0.0, 0.1], {}),
        (2, "Patient, orders big, but only comes in when there's a seat.", [3, 3], "any", 45, [0.1, 0.2], {"needs_seat": True, "walk_speed": 1.3}),
        (2.5, "Very impatient. Tips 100% if served in under 6 s.", [1, 1], "any", 12, [1.0, 1.0], {"fast_serve_time": 6.0}),
        (0.5, "VIP. Orders a combo plus 2 items. Ad: ×3 tip.", [3, 3], "combo_plus", 30, [0.0, 0.0], {"ad_tip_multiplier": 3.0}),
    ]
    after = [None, st[2][0], st[3][0], st[4][0]]
    custs = []
    for i, (cid, name, *_r) in enumerate(sp):
        w, trait, items, orders, pat, tip, extra = tmpl[i]
        c = OD([("id", cid), ("name", name), ("weight", w), ("trait", trait), ("lore", p["lore"][i]), ("items", items),
                ("orders", orders), ("patience", pat), ("tip", tip)])
        c.update(extra)
        c["unlock_after"] = after[i]
        custs.append(c)
    cfg["customers"] = custs
    cfg["seating"] = {"bonus": 0.2, "eat_time": 6.0, "table_order_chance": 0.35, "table_patience_multiplier": 2.0}
    cfg["staff"] = [
        OD([("id", "cook_bot"), ("name", "Cook-bot"), ("hire_cost", money(32000 * m)), ("station", st[0][0]), ("boost", 2.0), ("low_pile_fraction", 0.5)]),
        OD([("id", "waiter_bot"), ("name", "Waiter-bot"), ("hire_cost", money(51200 * m)), ("speed", 3.0), ("carry", 2)]),
        OD([("id", "cashier_bot"), ("name", "Cashier-bot"), ("hire_cost", money(96000 * m))]),
        OD([("id", "busser_bot"), ("name", "Busser-bot"), ("hire_cost", money(160000 * m)), ("speed", 3.0)]),
    ]
    cfg["side_unlocks"] = [
        OD([("id", "cash_vacuum"), ("name", "Cash Vacuum"), ("cost", money(60000 * m)), ("after", "waiter_bot"),
            ("toast", "Cash Vacuum on! Cash is collected for you every few seconds.")]),
        OD([("id", "cook_bot"), ("name", "Cook-bot"), ("cost", money(32000 * m)), ("after", "waiter_bot"), ("toast", "Cook-bot hired!")]),
    ]
    cover = tw["cover"]
    t = tw["id"]
    cfg["unlock_order"] = [
        OD([("id", st[0][0]), ("name", st[0][1]), ("cost", 0), ("grants", [st[0][0], "counter"])]),
        OD([("id", st[1][0]), ("name", st[1][1]), ("cost", money(10000 * m))]),
        OD([("id", "waiter_bot"), ("name", "Waiter-bot"), ("cost", money(51200 * m)), ("goal", "Hire a Waiter-bot"),
            ("toast", "Waiter-bot hired! It serves customers and takes table orders.")]),
        OD([("id", "pack_1"), ("name", "%s + Tables 1–2" % st[2][1]), ("goal", "Unlock the %s" % st[2][1]),
            ("cost", money(75000 * m)), ("grants", [st[2][0], "table_1", "table_2"])]),
        OD([("id", "%s_1" % t), ("name", "%s 1" % cover), ("cost", money(120000 * m)), ("goal", "Lay %s 1" % cover),
            ("toast", "%s in! That lane is settled for good." % cover)]),
        OD([("id", st[3][0]), ("name", st[3][1]), ("cost", money(150000 * m))]),
        OD([("id", "pack_final"), ("name", "Tables 3–6, Busser-bot, %s 4" % cover), ("goal", "Unlock the dining pack"),
            ("cost", money(220000 * m)), ("grants", ["table_3", "table_4", "table_5", "table_6", "busser_bot", "%s_4" % t])]),
        OD([("id", "pack_covers"), ("name", "%ss 2–3 + Cashier-bot" % cover), ("goal", "Lay %ss 2–3" % cover),
            ("cost", money(340000 * m)), ("grants", ["%s_2" % t, "%s_3" % t, "cashier_bot"])]),
        OD([("id", st[4][0]), ("name", st[4][1]), ("cost", money(350000 * m))]),
        OD([("id", "fuel_1"), ("name", "Rocket Fuel 1/3"), ("cost", money(330000 * m)), ("goal", "Fuel the rocket (1/3)"), ("toast", "Fuel tank 1 filled!")]),
        OD([("id", "fuel_2"), ("name", "Rocket Fuel 2/3"), ("cost", money(330000 * m)), ("goal", "Fuel the rocket (2/3)"), ("toast", "Fuel tank 2 filled!")]),
        OD([("id", "fuel_3"), ("name", "Rocket Fuel 3/3"), ("cost", money(340000 * m)), ("goal", "Fuel the rocket (3/3)"),
            ("toast", "FUELED! Ready for launch!"), ("completes_planet", True)]),
    ]
    looks = OD([("food", OD()), ("station", OD()), ("species", OD())])
    for iid, _n, shape, a, b, c in prods:
        looks["food"][iid] = {"shape": shape, "a": a, "b": b, "c": c}
    for sid, _n, top, base, accent in st:
        looks["station"][sid] = {"top": top, "base": base, "accent": accent}
    for cid, _n, body, color, belly, eyes, extra in sp:
        looks["species"][cid] = {"body": body, "color": color, "belly": belly, "eyes": eyes, "extra": extra}
    cfg["looks"] = looks
    return cfg


def rgb(c):
    return "Color(%s, %s, %s, 1)" % tuple(round(v, 4) for v in c)


def build_scene(p):
    src = open(os.path.join(SCN, "lava.tscn"), encoding="utf-8").read()
    moon = open(os.path.join(SCN, "moon.tscn"), encoding="utf-8").read()
    blocks = re.split(r"\n(?=\[)", src)
    drop_names = {"OutsideCrater1", "OutsideCrater2", "OutsideCrater3", "Beacon", "Volcano", "MeteorShower",
                  "CoolingVent0", "CoolingVent1", "CoolingVent2", "CoolingVent3", "Pad_hq_beacon", "Pad_snow_mats",
                  "Pad_golem_bot", "Pad_heat_shield_boots"}
    drop_ext = ("hq_beacon.gd", "volcano_backdrop.gd", "meteor_shower.gd", "ice_floor.gd", "heat_floor.gd")
    out = []
    for b in blocks:
        if b.startswith("[node"):
            name = re.search(r'name="([^"]+)"', b).group(1)
            if name in drop_names:
                continue
        if b.startswith("[ext_resource") and any(x in b for x in drop_ext):
            continue
        if b.startswith('[sub_resource type="CylinderMesh" id="big_crater_mesh"]') or b.startswith('[sub_resource type="StandardMaterial3D" id="mat_crater_out"]'):
            continue
        out.append(b)
    t = "\n".join(out)
    st = [s[0] for s in p["stations"]]
    env = p["env"]

    def rep(a, b, count=1):
        nonlocal t
        assert t.count(a) == count, (p["id"], a, t.count(a))
        t = t.replace(a, b)

    t = re.sub(r'^\[gd_scene[^\]]*\]', "[gd_scene format=3]", t)
    rep('[ext_resource type="Script" path="res://scripts/planets/glass_walls.gd" id="glass_walls"]',
        '[ext_resource type="Script" path="res://scripts/planets/glass_walls.gd" id="glass_walls"]\n'
        '[ext_resource type="Script" path="res://scripts/planets/floor_tiles.gd" id="floor_tiles"]\n'
        '[ext_resource type="Script" path="res://scripts/planets/zone_floor.gd" id="zone_floor"]\n'
        '[ext_resource type="Script" path="res://scripts/planets/planet_decor.gd" id="planet_decor"]\n'
        '[ext_resource type="Script" path="res://scripts/planets/rocket.gd" id="rocket"]')
    t = re.sub(r'background_color = Color\([^)]*\)', "background_color = " + rgb(env["bg"]), t, count=1)
    t = re.sub(r'ambient_light_color = Color\([^)]*\)', "ambient_light_color = " + rgb(env["ambient"]), t, count=1)
    rep('albedo_color = Color(0.16, 0.15, 0.19, 1)', "albedo_color = " + rgb(env["outside"]))
    rep('[node name="Lava" type="Node3D"]', '[node name="%s" type="Node3D"]' % p["name"].replace(" ", ""))
    rep('[node name="Tiles" type="Node3D" parent="Floor"]\nscript = ExtResource("15")\nbase_tile = "basalt_tile"',
        '[node name="Tiles" type="Node3D" parent="Floor"]\nscript = ExtResource("floor_tiles")\nstyle = "%s"' % p["id"])
    rep('[node name="Heat" type="Node3D" parent="Floor"]\nscript = ExtResource("19")',
        '[node name="Zones" type="Node3D" parent="Floor"]\nscript = ExtResource("zone_floor")')
    t = re.sub(r'(\[node name="Walls"[^\n]*\]\nscript = ExtResource\("glass_walls"\)\n)(glass_tint = Color\([^)]*\)\n)?',
               lambda mm: mm.group(1) + "glass_tint = " + rgb(env["wall"]) + "\n", t, count=1)
    rep('[node name="Walls"', '[node name="Decor" type="Node3D" parent="."]\nscript = ExtResource("planet_decor")\n\n[node name="Walls"')
    # Stations: same spots as Magma Market, this planet's ids.
    for old, new in [('name="LavaGrill"', 'name="Station1"'), ('name="ObsidianPress"', 'name="Station2"'),
                     ('name="FireOven"', 'name="Station3"'), ('name="Smokehouse"', 'name="Station4"'), ('name="Combo"', 'name="Station5"')]:
        rep(old, new)
    for old, new in [('station_id = "lava_grill"', st[0]), ('station_id = "press"', st[1]), ('station_id = "fire_oven"', st[2]),
                     ('station_id = "smokehouse"', st[3]), ('station_id = "combo"', st[4])]:
        rep(old, 'station_id = "%s"' % new)
    tw = p["twist"]["id"]
    for old, new in [("press", st[1]), ("cooling_pipe_1", tw + "_1"), ("oven_pack", "pack_1"), ("pack_pipes", "pack_covers"),
                     ("combo", st[4]), ("smokehouse", st[3])]:
        rep('[node name="Pad_%s"' % old, '[node name="Pad_%s"' % new)
        rep('unlock_id = "%s"' % old, 'unlock_id = "%s"' % new)
    # Rocket and its fuel circles where the beacon stood (as on the Moon).
    rocket = re.search(r'\[node name="RocketPad".*?(?=\n\[node name="Stations")', moon, re.S).group(0)
    rocket = re.sub(r' unique_id=\d+', "", rocket).replace('ExtResource("10")', 'ExtResource("rocket")').replace('ExtResource("14")', 'ExtResource("14")')
    rep('[node name="Stations"', rocket + '\n\n[node name="Stations"')
    fuel = "".join('[node name="Pad_fuel_%d" parent="UnlockPads" instance=ExtResource("8")]\n'
                   'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -7.8, 0, -3.4)\nunlock_id = "fuel_%d"\n\n' % (i, i) for i in (1, 2, 3))
    rep('[node name="Pad_cook_bot"', fuel + '[node name="Pad_cook_bot"')
    rep('light_color = Color(1, 0.65, 0.35, 1)', "light_color = " + rgb([min(1, c + 0.2) for c in env["wall"]]))
    return t if t.endswith("\n") else t + "\n"


def main():
    gpath = os.path.join(BAL, "global.json")
    g = open(gpath, encoding="utf-8").read()
    ids = [p["id"] for p in PLANETS]
    for i, p in enumerate(PLANETS):
        nxt = PLANETS[i + 1] if i + 1 < len(PLANETS) else None
        if p["id"] in HANDMADE:
            continue
        cfg = build_config(p, 4 + i, nxt)
        with open(os.path.join(BAL, "planet_%s.json" % p["id"]), "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n")
        with open(os.path.join(SCN, "%s.tscn" % p["id"]), "w", encoding="utf-8", newline="\n") as f:
            f.write(build_scene(p))
    # Planet list: add (or refresh) planets 5+ after Magma Market.
    planets_line = re.search(r'\n  "planets": \[\n(.*?)\n  \],', g, re.S)
    entries = [e for e in planets_line.group(1).split("\n") if not any('"id": "%s"' % i in e for i in ids)]
    entries = [e.rstrip(",") for e in entries]
    for p in PLANETS:
        entries.append('    { "id": "%s", "name": "%s", "available": true }' % (p["id"], p["name"]))
    g = g[:planets_line.start(1)] + ",\n".join(entries) + g[planets_line.end(1):]
    # Field Manual cards for the new twists.
    defs = re.search(r'\n    "defs": \{\n(.*?)\n    \}', g, re.S)
    body = defs.group(1)
    for p in PLANETS:
        if p["id"] in HANDMADE:
            continue
        tw = p["twist"]
        line = '      "%s": { "name": "%s", "rule": "%s", "hint": "%s" }' % (tw["id"], tw["name"], tw["rule"], tw["hint"])
        if '"%s":' % tw["id"] in body:
            body = re.sub(r'      "%s": \{[^\n]*\}' % tw["id"], line.replace("\\", "\\\\"), body)
        else:
            body = body.rstrip() + ",\n" + line
    g = g[:defs.start(1)] + body + g[defs.end(1):]
    json.loads(g)
    with open(gpath, "w", encoding="utf-8", newline="\n") as f:
        f.write(g)
    # Magma Market now leads on to the first new planet.
    lpath = os.path.join(BAL, "planet_lava.json")
    lava = open(lpath, encoding="utf-8").read()
    lava = re.sub(r'"next_planet_name": "[^"]*"', '"next_planet_name": "%s"' % PLANETS[0]["name"], lava, count=1)
    lava = re.sub(r'"next_planet": "[^"]*"', '"next_planet": "%s"' % PLANETS[0]["id"], lava, count=1)
    lava = re.sub(r'"complete_goal": "[^"]*"', '"complete_goal": "HQ ONLINE! NEXT STOP: %s"' % PLANETS[0]["name"].upper(), lava, count=1)
    json.loads(lava)
    with open(lpath, "w", encoding="utf-8", newline="\n") as f:
        f.write(lava)
    print("generated:", ", ".join(ids))


if __name__ == "__main__":
    main()
