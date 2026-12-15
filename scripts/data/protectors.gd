class_name Protectors
extends RefCounted
## All Protectors (heroes) and their abilities. Pure data.
##
## Ability "type" values (handled in abilities.gd):
##   projectile  - skillshot flying toward the cursor
##   aoe_target  - circle at the cursor (optional delay / damage over time)
##   aoe_self    - circle around the Protector
##   cone        - wedge in front of the Protector
##   dash        - dash toward the cursor, hitting enemies on the way
##   blink       - instant teleport toward the cursor
##   leap        - jump to the cursor and slam the landing spot
##   target      - hit one enemy near the cursor (must be in range)
##   target_dash - dash onto one enemy near the cursor and hit it
##   buff        - self buff only
## v1.4 types (advanced Protectors, handled in kits.gd):
##   stance      - switch stance/form: abilities with an "alt" entry change (Ysolde, Faen)
##   trap        - rune trap that explodes when an enemy steps on it (Veyl)
##   rune_swap   - teleport to your newest trap and detonate it (Veyl)
##   cage        - board that enemy Protectors cannot leave (Veyl)
##   return_mark - go back to the sigil left by a "sigil" blink (Kestrel)
##   flurry      - untargetable multi-slash on one Protector (Ryn)
##   transform   - burst + long self buff with a bigger model (Azhar)
## v1.4 keys: recast/recast_window/stages (cast again before the cooldown starts), knockback/kb_mode/
##   wall_stun (thrown into a wall = stunned), pull, carry/end_stun, follow (ticking circle follows you),
##   return (projectile flies back), hero_cd (cooldown cut on a Protector hit), reset_marked, dash_speed.
## Every Protector has "difficulty" (1-5 stars) and "rating" (damage, survival, control, mobility, 1-10).
## Values given as arrays are per rank (Q/W/E have 4 ranks, R has 3).

const BASE := {
	"vanguard": {"hp": 720.0, "hp_l": 108.0, "mana": 320.0, "mana_l": 42.0, "ad": 66.0, "ad_l": 4.0,
		"armor": 38.0, "armor_l": 4.4, "mr": 34.0, "mr_l": 2.1, "as": 0.68, "as_l": 0.022,
		"range": 2.5, "ms": 7.3, "ranged": false, "hp_regen": 2.4, "mana_regen": 1.8},
	"arcanist": {"hp": 520.0, "hp_l": 86.0, "mana": 420.0, "mana_l": 55.0, "ad": 50.0, "ad_l": 3.0,
		"armor": 22.0, "armor_l": 4.0, "mr": 30.0, "mr_l": 1.3, "as": 0.64, "as_l": 0.015,
		"range": 10.0, "ms": 7.0, "ranged": true, "hp_regen": 1.2, "mana_regen": 2.2},
	"stalker": {"hp": 560.0, "hp_l": 90.0, "mana": 320.0, "mana_l": 40.0, "ad": 58.0, "ad_l": 3.8,
		"armor": 26.0, "armor_l": 4.0, "mr": 30.0, "mr_l": 1.8, "as": 0.68, "as_l": 0.025,
		"range": 2.4, "ms": 7.4, "ranged": false, "hp_regen": 1.6, "mana_regen": 1.6},
	"ranger": {"hp": 540.0, "hp_l": 90.0, "mana": 330.0, "mana_l": 40.0, "ad": 60.0, "ad_l": 3.6,
		"armor": 24.0, "armor_l": 4.0, "mr": 30.0, "mr_l": 1.3, "as": 0.68, "as_l": 0.035,
		"range": 10.5, "ms": 7.0, "ranged": true, "hp_regen": 1.2, "mana_regen": 1.6},
}

const LIST := {
	# ---------------------------------------------------------------- VANGUARD
	"brakka": {
		"name": "Brakka", "title": "the Stonewarden", "role": "vanguard", "style": "tank",
		"difficulty": 1, "rating": {"damage": 4, "survival": 9, "control": 8, "mobility": 4},
		"color": Color(0.55, 0.62, 0.72), "accent": Color(0.85, 0.75, 0.45), "fx": Color(1.0, 0.62, 0.18),
		"lore": "A living fortress of granite who swore to guard the Realm's heart.",
		"mods": {"hp": 60.0, "armor": 4.0},
		"passive": {"name": "Bedrock", "desc": "When you drop below 35% health, gain a shield worth 15% of your max health for 4 seconds (once every 30 seconds)."},
		"abilities": [
			{"name": "Shield Bash", "type": "dash", "dist": 8.0, "hit_radius": 2.2, "stop_on_hero": true,
				"dmg": [60, 95, 130, 165], "ad": 0.6, "dtype": "phys", "stun": 0.8,
				"cd": [10, 9.5, 9, 8.5], "mana": [50, 50, 50, 50],
				"desc": "Charge forward with your shield. The first enemy Protector hit is stunned."},
			{"name": "Granite Skin", "type": "buff", "shield": [80, 130, 180, 230], "shield_hp": 0.08,
				"buff": {"armor": [15, 20, 25, 30], "mr": [15, 20, 25, 30], "ten": 0.3}, "duration": 4.0, "cleanse": true,
				"cd": [16, 15, 14, 13], "mana": [60, 60, 60, 60],
				"desc": "Harden into stone: shake off slows and roots, gain a shield, armor, magic resist and 30% tenacity."},
			{"name": "Quake", "type": "aoe_self", "radius": 6.0, "dmg": [50, 80, 110, 140], "ap": 0.3, "hpr": 0.03,
				"dtype": "magic", "slow": 0.35, "slow_dur": 1.5, "taunt": [0.6, 0.7, 0.8, 0.9],
				"cd": [8, 7.5, 7, 6.5], "mana": [45, 45, 45, 45],
				"desc": "Stomp the ground, damaging, slowing and TAUNTING everything around you (they must attack you)."},
			{"name": "Mountain Fall", "type": "leap", "range": 14.0, "radius": 6.0, "arc": 6.0,
				"dmg": [150, 250, 350], "ap": 0.5, "hpr": 0.05, "dtype": "magic", "knockup": 1.1, "unstoppable": 1.6,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Become Unstoppable, leap into the air and crash down, knocking up all enemies where you land."},
		],
	},
	"kaida": {
		"name": "Kaida", "title": "the Bladebreaker", "role": "vanguard", "style": "fighter",
		"difficulty": 2, "rating": {"damage": 7, "survival": 7, "control": 5, "mobility": 6},
		"color": Color(0.8, 0.45, 0.3), "accent": Color(0.95, 0.9, 0.8), "fx": Color(1.0, 0.38, 0.12), "roles": ["stalker"],
		"lore": "A duelist who has never lost a fight she finished.",
		"mods": {"ad": 6.0},
		"passive": {"name": "Third Strike", "desc": "Every 3rd basic attack deals bonus physical damage (30 + 5 per level + 25% AD) and heals you for 40% of it."},
		"abilities": [
			{"name": "Cleave", "type": "cone", "range": 5.5, "angle": 100.0, "dmg": [70, 110, 150, 190], "ad": 0.9,
				"dtype": "phys", "vamp": 0.25, "cd": [6, 5.5, 5, 4.5], "mana": [30, 30, 30, 30],
				"desc": "Swing in a wide arc. Heals you for 25% of the damage dealt."},
			{"name": "Battle Cry", "type": "buff", "buff": {"as": [0.3, 0.4, 0.5, 0.6], "ms": 1.5}, "duration": 4.0, "cleanse": true,
				"ally_buff": true, "taunt": 0.6, "radius": 5.0,
				"cd": [14, 13, 12, 11], "mana": [40, 40, 40, 40],
				"desc": "Roar: shake off slows and roots, TAUNT enemies within 5 m, and give yourself and allies nearby attack speed and movement speed."},
			{"name": "Lunge", "type": "dash", "dist": 8.0, "hit_radius": 2.0, "dmg": [50, 80, 110, 140], "ad": 0.6,
				"dtype": "phys", "slow": 0.3, "slow_dur": 1.5, "cd": [11, 10, 9, 8], "mana": [40, 40, 40, 40],
				"desc": "Dash forward, cutting and slowing every enemy you pass."},
			{"name": "Executioner", "type": "target", "range": 5.0, "heroes_only": true, "dmg": [200, 300, 400], "ad": 1.0,
				"missing_hp": 0.25, "dtype": "phys", "unstoppable": 1.5, "cd": [70, 60, 50], "mana": [100, 100, 100],
				"desc": "Become Unstoppable and strike an enemy Protector. Deals extra damage equal to 25% of their missing health."},
		],
	},
	# ---------------------------------------------------------------- ARCANIST
	"morwen": {
		"name": "Morwen", "title": "the Hexweaver", "role": "arcanist", "style": "witch",
		"difficulty": 3, "rating": {"damage": 7, "survival": 4, "control": 8, "mobility": 5},
		"color": Color(0.5, 0.3, 0.75), "accent": Color(0.45, 1.0, 0.55),
		"lore": "A swamp witch whose curses are older than the kingdoms.",
		"mods": {},
		"passive": {"name": "Witch's Mark", "desc": "Your abilities mark enemies for 4 seconds. Your next basic attack on a marked enemy pops the mark for bonus magic damage (45 + 10 per level + 45% AP)."},
		"abilities": [
			{"name": "Hex Bolt", "type": "projectile", "range": 18.0, "speed": 30.0, "width": 1.2,
				"dmg": [95, 140, 185, 230], "ap": 0.75, "dtype": "magic", "slow": 0.25, "slow_dur": 1.0, "silence": 1.0,
				"cd": [5, 4.5, 4, 3.5], "mana": [45, 50, 55, 60],
				"desc": "Fire a cursed bolt that damages, slows and silences (no abilities) the first enemy hit."},
			{"name": "Bog Snare", "type": "aoe_target", "range": 16.0, "radius": 4.5, "delay": 0.55,
				"dmg": [80, 125, 170, 215], "ap": 0.6, "dtype": "magic", "root": 1.25,
				"cd": [12, 11, 10, 9], "mana": [70, 75, 80, 85],
				"desc": "After a short delay the ground erupts, damaging and rooting enemies."},
			{"name": "Shadow Step", "type": "blink", "dist": 7.0, "buff": {"ms": 2.0}, "duration": 1.5,
				"cd": [16, 14, 12, 10], "mana": [60, 60, 60, 60],
				"desc": "Blink a short distance and gain a burst of speed."},
			{"name": "Witchfire Storm", "type": "aoe_target", "range": 18.0, "radius": 7.0, "ticks": 6, "dot_time": 3.0,
				"dmg": [360, 520, 680], "ap": 1.1, "dtype": "magic", "slow": 0.3, "slow_dur": 0.6,
				"cd": [90, 75, 60], "mana": [120, 120, 120],
				"desc": "Call down green fire for 3 seconds, burning and slowing enemies inside."},
		],
	},
	"solis": {
		"name": "Solis", "title": "the Starcaller", "role": "arcanist", "style": "mage",
		"difficulty": 2, "rating": {"damage": 9, "survival": 4, "control": 7, "mobility": 3},
		"color": Color(0.95, 0.8, 0.35), "accent": Color(0.4, 0.75, 1.0),
		"lore": "An astronomer who learned to pull the stars down from the sky.",
		"mods": {"ap": 0.0},
		"passive": {"name": "Astral Charge", "desc": "Each ability you cast stores a charge. With 3 charges, your next ability deals 25% more damage."},
		"abilities": [
			{"name": "Starfall", "type": "aoe_target", "range": 17.0, "radius": 3.5, "delay": 0.6,
				"dmg": [80, 120, 160, 200], "ap": 0.65, "dtype": "magic",
				"cd": [6, 5.5, 5, 4.5], "mana": [55, 60, 65, 70],
				"desc": "A falling star strikes the target area after a short delay."},
			{"name": "Radiant Ward", "type": "buff", "shield": [70, 110, 150, 190], "shield_ap": 0.4,
				"buff": {"ms": 1.5}, "duration": 3.0, "cd": [14, 13, 12, 11], "mana": [60, 60, 60, 60],
				"desc": "Wrap yourself in starlight: gain a shield and movement speed."},
			{"name": "Comet Lance", "type": "projectile", "range": 22.0, "speed": 40.0, "width": 1.6, "pierce": true,
				"dmg": [65, 95, 125, 155], "ap": 0.55, "dtype": "magic", "stun": 0.65,
				"cd": [13, 12, 11, 10], "mana": [70, 75, 80, 85],
				"desc": "Hurl a comet that pierces through every enemy, stunning them."},
			{"name": "Supernova", "type": "aoe_target", "range": 22.0, "radius": 7.0, "delay": 1.0,
				"dmg": [200, 300, 400], "ap": 0.75, "dtype": "magic", "stun": 1.0,
				"cd": [100, 85, 70], "mana": [120, 120, 120],
				"desc": "Ignite a star in a huge area. After 1 second it explodes, stunning enemies."},
		],
	},
	# ---------------------------------------------------------------- STALKER
	"vex": {
		"name": "Vex", "title": "the Nightfang", "role": "stalker", "light": true, "style": "assassin",
		"difficulty": 3, "rating": {"damage": 8, "survival": 5, "control": 2, "mobility": 8},
		"color": Color(0.25, 0.25, 0.32), "accent": Color(0.9, 0.2, 0.35),
		"lore": "A shadow that hunts other hunters.",
		"mods": {"ad": 1.0},
		"passive": {"name": "Predator", "desc": "Deal 15% more damage to enemy Protectors below 50% health. A kill or assist on a Protector resets Pounce."},
		"abilities": [
			{"name": "Pounce", "type": "target_dash", "range": 9.0, "dmg": [65, 100, 135, 170], "ad": 0.75, "dtype": "phys",
				"cd": [8, 7, 6, 5], "mana": [35, 35, 35, 35],
				"desc": "Leap onto any enemy unit and maul it."},
			{"name": "Bloodlust", "type": "buff", "buff": {"as": [0.3, 0.4, 0.5, 0.6], "lifesteal": 0.25}, "duration": 5.0,
				"cd": [15, 14, 13, 12], "mana": [40, 40, 40, 40],
				"desc": "Gain attack speed and 25% life steal."},
			{"name": "Shadow Leap", "type": "blink", "dist": 8.5, "buff": {"ms": 2.5}, "duration": 2.5, "cleanse": true,
				"empower": [40, 70, 100, 130], "empower_ad": 0.5,
				"cd": [12, 11, 10, 9], "mana": [45, 45, 45, 45],
				"desc": "Blink through the shadows (even over walls), shaking off slows and roots. Gain a big speed boost and your next attack deals bonus damage."},
			{"name": "Hunter's Mark", "type": "target_dash", "range": 12.0, "heroes_only": true,
				"dmg": [160, 250, 340], "ad": 1.05, "missing_hp": 0.15, "dtype": "phys",
				"cd": [75, 65, 55], "mana": [100, 100, 100],
				"desc": "Dash to an enemy Protector and strike. Bonus damage from their missing health."},
		],
	},
	"thorne": {
		"name": "Thorne", "title": "the Wildheart", "role": "stalker", "style": "beast",
		"difficulty": 1, "rating": {"damage": 6, "survival": 8, "control": 6, "mobility": 6},
		"color": Color(0.35, 0.55, 0.25), "accent": Color(0.7, 0.45, 0.2), "roles": ["vanguard"],
		"lore": "Raised by the forest itself, part man and part oak.",
		"mods": {"hp": 20.0, "armor": 1.0},
		"passive": {"name": "Oakheart", "desc": "In brush or near a jungle camp, regenerate 1.5% of your max health every second. Monsters deal 10% less damage to you."},
		"abilities": [
			{"name": "Thorn Whip", "type": "projectile", "range": 14.0, "speed": 32.0, "width": 1.5,
				"dmg": [70, 110, 150, 190], "ad": 0.9, "dtype": "phys", "slow": 0.4, "slow_dur": 1.5,
				"cd": [7, 6.5, 6, 5.5], "mana": [40, 40, 40, 40],
				"desc": "Lash out with a thorned vine, damaging and slowing the first enemy hit."},
			{"name": "Bark Hide", "type": "buff", "shield": [80, 130, 180, 230], "shield_hp": 0.06,
				"buff": {"armor": 15}, "duration": 4.0, "cd": [15, 14, 13, 12], "mana": [50, 50, 50, 50],
				"desc": "Grow bark armour: a shield and bonus armor."},
			{"name": "Wild Leap", "type": "leap", "range": 11.0, "radius": 3.2, "arc": 3.5,
				"dmg": [60, 95, 130, 165], "ad": 0.6, "dtype": "phys", "stun": 0.6,
				"cd": [11, 10, 9, 8], "mana": [50, 50, 50, 50],
				"desc": "Leap to the target spot (even over walls), stunning enemies where you land."},
			{"name": "Primal Roar", "type": "aoe_self", "radius": 8.0, "dmg": [150, 250, 350], "ad": 0.8,
				"dtype": "phys", "knockup": 1.0, "unstoppable": 1.0, "cd": [90, 75, 60], "mana": [100, 100, 100],
				"desc": "Become Unstoppable and roar, damaging and knocking up all enemies around you."},
		],
	},
	# ---------------------------------------------------------------- RANGER
	"lyra": {
		"name": "Lyra", "title": "the Windrunner", "role": "ranger", "style": "archer",
		"difficulty": 1, "rating": {"damage": 8, "survival": 4, "control": 3, "mobility": 5},
		"color": Color(0.35, 0.75, 0.7), "accent": Color(0.95, 0.95, 1.0),
		"lore": "An archer who rides the wind and never misses twice.",
		"mods": {"ad": 11.5, "hp": 45.0, "armor": 2.0, "as": 0.04},   # v1.5: early-game buff (was ad 8), toned down a touch
		"passive": {"name": "Tailwind", "desc": "Each basic attack gives a Wind stack for 3 seconds (max 4). Each stack gives +0.5 move speed and +5% attack speed."},
		"abilities": [
			{"name": "Piercing Arrow", "type": "projectile", "range": 20.0, "speed": 45.0, "width": 1.2, "pierce": true,
				"dmg": [58, 80, 102, 124], "ad": 0.6, "dtype": "phys",
				"cd": [6, 5.5, 5, 4.5], "mana": [40, 40, 40, 40],
				"desc": "Fire an arrow that passes through every enemy in a line."},
			{"name": "Rapid Fire", "type": "buff", "buff": {"as": [0.35, 0.45, 0.55, 0.65]}, "duration": 4.0,
				"cd": [14, 13, 12, 11], "mana": [40, 40, 40, 40],
				"desc": "Greatly increase your attack speed."},
			{"name": "Tumble", "type": "dash", "dist": 6.0, "empower": [44, 60, 76, 92], "empower_ad": 0.4,
				"cd": [10, 9, 8, 7], "mana": [30, 30, 30, 30],
				"desc": "Roll a short distance. Your next attack deals bonus damage."},
			{"name": "Arrow Storm", "type": "aoe_target", "range": 20.0, "radius": 7.0, "ticks": 5, "dot_time": 2.5,
				"dmg": [200, 300, 400], "ad": 0.7, "dtype": "phys", "slow": 0.4, "slow_dur": 0.6,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Rain arrows on an area for 2.5 seconds, damaging and slowing enemies."},
		],
	},
	"grit": {
		"name": "Grit", "title": "the Gunslinger", "role": "ranger", "style": "gunner",
		"difficulty": 2, "rating": {"damage": 9, "survival": 3, "control": 1, "mobility": 5},
		"color": Color(0.6, 0.4, 0.25), "accent": Color(1.0, 0.65, 0.2),
		"lore": "A bounty hunter with a gun almost as loud as her temper.",
		"mods": {"ad": 16.0},
		"passive": {"name": "Headshot", "desc": "Every 5th basic attack is a Headshot that deals bonus physical damage (35 + 8 per level + 60% AD)."},
		"abilities": [
			{"name": "Buckshot", "type": "cone", "range": 11.0, "angle": 55.0, "dmg": [55, 85, 115, 145], "ad": 0.7,
				"dtype": "phys", "cd": [7, 6.5, 6, 5.5], "mana": [45, 45, 45, 45],
				"desc": "Blast a spray of pellets in a cone in front of you."},
			{"name": "Focus", "type": "buff", "buff": {"range": 3.0, "ad": [20, 32, 44, 56], "as": 0.15}, "duration": 5.0,
				"cd": [16, 15, 14, 13], "mana": [50, 50, 50, 50],
				"desc": "Steady your aim: bonus attack range, attack damage and 15% attack speed."},
			{"name": "Roll", "type": "dash", "dist": 6.0, "buff": {"as": 0.3}, "duration": 2.0, "cleanse": true,
				"cd": [11, 10, 9, 8], "mana": [30, 30, 30, 30],
				"desc": "Roll away, shaking off slows and roots, and gain attack speed for 2 seconds."},
			{"name": "Deadeye", "type": "projectile", "range": 40.0, "speed": 60.0, "width": 1.5,
				"dmg": [220, 330, 440], "ad": 1.1, "dtype": "phys", "heroes_first": true,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Fire one huge shot across the map. Hits the first enemy Protector in its path."},
		],
	},
	# ================================================================ v1.4: advanced Protectors
	# ---------------------------------------------------------------- VANGUARD (advanced)
	"rhogar": {
		"name": "Rhogar", "title": "the Warlord", "role": "vanguard", "style": "fighter", "look": "halberd",
		"difficulty": 3, "rating": {"damage": 6, "survival": 8, "control": 8, "mobility": 4},
		"color": Color(0.55, 0.2, 0.18), "accent": Color(0.95, 0.75, 0.3), "fx": Color(1.0, 0.32, 0.08), "size": 1.45,
		"lore": "A conqueror who throws whole armies into the walls of their own castles.",
		"mods": {"hp": 160.0, "armor": 8.0, "mr": 5.0, "ms": -0.7, "as": -0.08},
		"passive": {"name": "Unyielding", "desc": "A giant: too heavy to be knocked back or pulled. The lower your health, the tougher you get: take 0.4% less damage for every 1% of health you are missing (up to 30%)."},
		"abilities": [
			{"name": "Overrun", "type": "dash", "dist": 7.0, "dash_speed": 12.0, "hit_radius": 2.6, "dmg": [55, 85, 115, 145], "ad": 0.6,
				"dtype": "phys", "knockback": 3.0, "kb_mode": "caster", "slow": 0.35, "slow_dur": 1.5, "unstoppable": 0.7,
				"cd": [11, 10.5, 10, 9.5], "mana": [40, 40, 40, 40],
				"desc": "Lumber forward like an avalanche (slow, but nothing stops you), trampling, slowing and shoving aside every enemy in your path. The ground cracks behind you."},
			{"name": "War Banner", "type": "buff", "buff": {"armor": [15, 20, 25, 30], "mr": [15, 20, 25, 30], "ad": [10, 15, 20, 25]},
				"duration": 4.0, "ally_buff": true, "cd": [15, 14, 13, 12], "mana": [50, 50, 50, 50],
				"desc": "Plant your banner: you and allies nearby gain armor, magic resist and attack damage for 4 seconds."},
			{"name": "Hurl", "type": "cone", "range": 6.0, "angle": 80.0, "windup": 0.45, "dmg": [80, 120, 160, 200], "ad": 0.7,
				"dtype": "phys", "knockback": 6.0, "kb_mode": "dir", "wall_stun": 1.5, "cd": [12, 11, 10, 9], "mana": [50, 50, 50, 50],
				"desc": "Wind up (0.45 s), then grab and throw enemies in front of you 6 m away. Anyone thrown into a wall is STUNNED for 1.5 s."},
			{"name": "Conqueror's Charge", "type": "target_dash", "range": 9.0, "heroes_only": true, "dash_speed": 18.0, "dmg": [180, 270, 360], "ad": 0.8, "hpr": 0.03,
				"dtype": "phys", "knockback": 8.0, "kb_mode": "dir", "wall_stun": 1.8, "unstoppable": 1.5,
				"cd": [75, 65, 55], "mana": [100, 100, 100],
				"desc": "Become Unstoppable, charge an enemy Protector and launch them 8 m. If they hit a wall they are STUNNED for 1.8 s."},
		],
	},
	"corsa": {
		"name": "Corsa", "title": "the Tidebreaker", "role": "vanguard", "style": "fighter", "look": "anchor",
		"difficulty": 4, "rating": {"damage": 6, "survival": 7, "control": 9, "mobility": 6},
		"color": Color(0.22, 0.48, 0.62), "accent": Color(0.95, 0.85, 0.55), "fx": Color(0.2, 0.78, 1.0), "size": 1.15, "roles": ["stalker"],
		"lore": "A sea captain who drags her enemies under with the tide.",
		"mods": {"hp": 80.0, "armor": 5.0, "ms": -0.3},
		"passive": {"name": "Undertow", "desc": "After you cast an ability, your next basic attack sends out a wave: +(30 + 6 per level + 30% AD) physical damage to every enemy around the target, slowing them by 30%."},
		"abilities": [
			{"name": "Anchor Guard", "type": "buff", "shield": [70, 110, 150, 190], "shield_hp": 0.05, "buff": {"dr": 0.25}, "duration": 2.5,
				"recast": 1, "recast_window": 2.5, "cd": [11, 10.5, 10, 9.5], "mana": [45, 45, 45, 45],
				"desc": "Brace behind your anchor: a shield and 25% damage reduction. RECAST within 2.5 s to swing it.",
				"stages": [
					{"name": "Anchor Swing", "type": "cone", "range": 6.5, "angle": 110.0, "windup": 0.3, "dmg": [80, 120, 160, 200], "ad": 0.9,
						"dtype": "phys", "knockback": 4.5, "kb_mode": "dir", "wall_stun": 1.0, "slow": 0.3, "slow_dur": 1.0, "cd": [11, 10.5, 10, 9.5], "mana": [0, 0, 0, 0],
						"desc": "Swing the anchor, knocking enemies 4 m back. Anyone knocked into a wall is STUNNED."},
				]},
			{"name": "Riptide Leap", "type": "leap", "range": 10.0, "radius": 3.5, "arc": 4.0,
				"dmg": [70, 110, 150, 190], "ad": 0.7, "dtype": "phys", "knockup": 0.5,
				"cd": [12, 11, 10, 9], "mana": [50, 50, 50, 50],
				"desc": "Leap on a wave (even over walls) and crash down, knocking up enemies where you land."},
			{"name": "Breaker Charge", "type": "dash", "dist": 9.0, "dash_speed": 20.0, "hit_radius": 2.2, "stop_on_hero": true,
				"dmg": [60, 95, 130, 165], "ad": 0.6, "dtype": "phys", "knockback": 5.0, "kb_mode": "dir", "wall_stun": 1.2,
				"cd": [13, 12, 11, 10], "mana": [50, 50, 50, 50],
				"desc": "Charge forward. The first enemy Protector hit is driven 5 m further. If they slam into a wall they are STUNNED for 1.2 s."},
			{"name": "Tidal Voyage", "type": "dash", "dist": 34.0, "dash_speed": 24.0, "hit_radius": 3.2, "carry": true,
				"dmg": [160, 240, 320], "ad": 0.7, "hpr": 0.03, "dtype": "phys", "end_stun": 1.0, "wall_stun": 1.0, "unstoppable": 2.0,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Ride a giant tidal wave 34 m (across half a lane). Every enemy it hits is swept along and dropped at the end, STUNNED for 1 s (1 s more if the wave crashes into a wall). Great for ganking another lane, then Teleport back."},
		],
	},
	"ysolde": {
		"name": "Ysolde", "title": "the Twin Blade", "role": "vanguard", "style": "fighter", "look": "twin",
		"difficulty": 5, "rating": {"damage": 8, "survival": 6, "control": 6, "mobility": 8},
		"color": Color(0.72, 0.74, 0.84), "accent": Color(0.95, 0.4, 0.55), "stance_fx": [Color(1.0, 0.42, 0.68), Color(0.4, 0.72, 1.0)],
		"lore": "She carries a light sword and a heavy blade, and switches between them mid-swing.",
		"mods": {"ad": 3.0},
		"stances": ["Swift Stance", "Iron Stance"],
		"stance_buff": [{"as": 0.15, "ms": 0.6}, {"armor": 20.0, "mr": 20.0, "ms": -0.6}],
		"passive": {"name": "Shifting Steel", "desc": "Switching stance gives you a shield (40 + 12 per level + 4% max health) for 2 s, and your next basic attack deals +60% AD. Swift Stance: attack and move speed. Iron Stance: armor and magic resist, and different skills."},
		"abilities": [
			{"name": "Gale Slash", "type": "dash", "dist": 7.0, "hit_radius": 1.9, "dmg": [65, 100, 135, 170], "ad": 0.7, "dtype": "phys",
				"recast": 1, "recast_window": 3.0, "cd": [8, 7.5, 7, 6.5], "mana": [30, 30, 30, 30],
				"desc": "SWIFT: dash and cut through enemies. You can dash a second time within 3 s.",
				"alt": {"name": "Sundering Blow", "type": "cone", "range": 6.0, "angle": 60.0, "dmg": [90, 135, 180, 225], "ad": 1.0,
					"dtype": "phys", "stun": 0.75, "cd": [8, 7.5, 7, 6.5], "mana": [30, 30, 30, 30],
					"desc": "IRON: a crushing overhead blow that STUNS enemies in front of you."}},
			{"name": "Switch Stance", "type": "stance", "cd": [3, 3, 3, 3], "mana": [0, 0, 0, 0],
				"desc": "Switch between Swift Stance (speed, dashes) and Iron Stance (toughness, stuns). Your Q, E and R change too."},
			{"name": "Rising Cut", "type": "aoe_self", "radius": 4.0, "dmg": [70, 105, 140, 175], "ad": 0.75, "dtype": "phys", "knockup": 0.6,
				"cd": [11, 10, 9, 8], "mana": [40, 40, 40, 40],
				"desc": "SWIFT: an upward spin that knocks up enemies around you.",
				"alt": {"name": "Iron Whirl", "type": "aoe_self", "radius": 5.0, "dmg": [70, 105, 140, 175], "ad": 0.8, "dtype": "phys",
					"slow": 0.4, "slow_dur": 1.5, "buff": {"dr": 0.25}, "duration": 2.5, "cd": [11, 10, 9, 8], "mana": [40, 40, 40, 40],
					"desc": "IRON: spin the heavy blade, slowing enemies around you and taking 25% less damage for 2.5 s."}},
			{"name": "Blade Tempest", "type": "target_dash", "range": 8.0, "heroes_only": true, "dmg": [180, 270, 360], "ad": 1.0,
				"missing_hp": 0.12, "dtype": "phys", "cd": [70, 60, 50], "mana": [100, 100, 100],
				"desc": "SWIFT: flash to an enemy Protector in a storm of cuts. Bonus damage from their missing health.",
				"alt": {"name": "Earthsplitter", "type": "leap", "range": 10.0, "radius": 5.0, "arc": 5.0, "dmg": [180, 270, 360], "ad": 0.9,
					"dtype": "phys", "knockup": 1.0, "unstoppable": 1.2, "cd": [70, 60, 50], "mana": [100, 100, 100],
					"desc": "IRON: become Unstoppable, leap and split the ground, knocking up every enemy where you land."}},
		],
	},
	# ---------------------------------------------------------------- ARCANIST (advanced)
	"veyl": {
		"name": "Veyl", "title": "the Gridmaster", "role": "arcanist", "style": "mage", "look": "cubes",
		"difficulty": 4, "rating": {"damage": 7, "survival": 4, "control": 9, "mobility": 5},
		"color": Color(0.25, 0.3, 0.58), "accent": Color(0.4, 0.95, 1.0),
		"lore": "A strategist who sees the battlefield as a board, and every enemy as a piece.",
		"mods": {},
		"passive": {"name": "Checkmate", "desc": "Ability hits put a Rune Mark on enemies (max 3, for 5 s). The 3rd mark detonates for (50 + 14 per level + 40% AP) magic damage and ROOTS for 0.75 s."},
		"abilities": [
			{"name": "Rune Trap", "type": "trap", "range": 16.0, "radius": 3.0, "trap_time": 6.0, "arm": 0.4,
				"dmg": [100, 150, 200, 250], "ap": 0.75, "dtype": "magic", "slow": 0.35, "slow_dur": 1.5,
				"cd": [5, 4.5, 4, 3.5], "mana": [45, 45, 45, 45],
				"desc": "Place a rune (up to 3). It explodes when an enemy steps on it (or after 6 s), damaging and slowing."},
			{"name": "Castling", "type": "rune_swap", "dist": 6.0, "cd": [14, 13, 12, 11], "mana": [60, 60, 60, 60],
				"desc": "Teleport to your newest Rune Trap and detonate it at once. With no rune out, blink 6 m instead."},
			{"name": "Checkline", "type": "projectile", "range": 18.0, "speed": 34.0, "width": 1.4, "pierce": true,
				"dmg": [70, 105, 140, 175], "ap": 0.55, "dtype": "magic", "stun": 0.75,
				"cd": [14, 13, 12, 11], "mana": [70, 70, 70, 70],
				"desc": "Draw a straight line of runes that passes through every enemy, STUNNING them for 0.75 s."},
			{"name": "Grand Board", "type": "cage", "range": 16.0, "radius": 8.0, "duration": 5.0, "cage_stun": 0.6,
				"dmg": [200, 300, 400], "ap": 0.8, "dtype": "magic", "cd": [90, 80, 70], "mana": [120, 120, 120],
				"desc": "Draw a giant rune board for 5 s. Enemy Protectors inside cannot leave: touching the edge throws them back and STUNS them. Inside the board your other cooldowns run twice as fast. Deals damage when drawn and when it shatters."},
		],
	},
	"lirael": {
		"name": "Lirael", "title": "the Petal Dancer", "role": "arcanist", "style": "witch", "look": "fans",
		"difficulty": 4, "rating": {"damage": 7, "survival": 6, "control": 5, "mobility": 8},
		"color": Color(0.92, 0.5, 0.66), "accent": Color(1.0, 0.92, 0.65), "fx": Color(1.0, 0.45, 0.75),
		"lore": "A dancer whose fans scatter petals sharp enough to cut steel.",
		"mods": {"hp": 20.0},
		"passive": {"name": "Blossom", "desc": "Ability hits on enemy Protectors heal you for 2% of your max health + 8% AP and cut Dance Step's cooldown by 1 s."},
		"abilities": [
			{"name": "Petal Fan", "type": "projectile", "range": 14.0, "speed": 26.0, "width": 1.6, "pierce": true, "return": true,
				"dmg": [60, 90, 120, 150], "ap": 0.45, "dtype": "magic", "cd": [5, 4.5, 4, 3.5], "mana": [40, 40, 40, 40],
				"desc": "Throw a fan that flies out and comes BACK to you, cutting every enemy both ways."},
			{"name": "Dance Step", "type": "dash", "dist": 6.0, "dash_speed": 38.0, "hit_radius": 1.8, "dmg": [35, 50, 65, 80], "ap": 0.25, "dtype": "magic",
				"recast": 2, "recast_window": 3.0, "cd": [6, 5.5, 5, 4.5], "mana": [30, 30, 30, 30],
				"desc": "Glide 6 m, cutting enemies you pass. Dash up to 3 times within 3 s. The cooldown is short and every hit on a Protector cuts it further, so keep dancing."},
			{"name": "Moonlit Bloom", "type": "aoe_target", "range": 15.0, "radius": 3.5, "delay": 0.8,
				"dmg": [80, 120, 160, 200], "ap": 0.6, "dtype": "magic", "stun": 0.9,
				"cd": [12, 11, 10, 9], "mana": [65, 65, 65, 65],
				"desc": "A flower blooms at the target spot and bursts after 0.8 s, STUNNING enemies inside."},
			{"name": "Petal Storm", "type": "aoe_self", "radius": 6.0, "ticks": 10, "dot_time": 5.0, "follow": true,
				"dmg": [300, 450, 600], "ap": 1.0, "dtype": "magic", "slow": 0.2, "slow_dur": 0.6,
				"buff": {"ms": 1.0, "cd_rate": 1.0}, "duration": 5.0, "cd": [90, 80, 70], "mana": [120, 120, 120],
				"desc": "A storm of petals follows you for 5 s, cutting and slowing enemies around you. While it lasts, your other abilities recharge twice as fast."},
		],
	},
	"kestrel": {
		"name": "Kestrel", "title": "the Far-Seer", "role": "arcanist", "style": "mage", "look": "eye",
		"difficulty": 5, "rating": {"damage": 9, "survival": 3, "control": 4, "mobility": 6},
		"color": Color(0.25, 0.55, 0.45), "accent": Color(1.0, 0.85, 0.3), "fx": Color(1.0, 0.9, 0.5), "roles": ["ranger"],
		"lore": "An oracle who aims at what she sees in the future, from very far away.",
		"mods": {},
		"passive": {"name": "Far Sight", "desc": "Ability hits on targets at least 65% of the ability's range away deal 35% more damage and refund 30% of its cooldown. Stay far away!"},
		"abilities": [
			{"name": "Needle Ray", "type": "projectile", "range": 24.0, "speed": 50.0, "width": 0.9,
				"dmg": [100, 150, 200, 250], "ap": 0.75, "dtype": "magic", "cd": [6, 5.5, 5, 4.5], "mana": [50, 50, 50, 50],
				"desc": "A very long, very thin ray. Hard to aim, but it hurts."},
			{"name": "Recoil Hop", "type": "dash", "backward": true, "dist": 6.0, "dash_speed": 36.0,
				"buff": {"ms": 1.5}, "duration": 1.5, "cd": [10, 9.5, 9, 8.5], "mana": [40, 40, 40, 40],
				"desc": "Hop 6 m AWAY from where you aim, then move faster for 1.5 s. Keep your distance and keep shooting."},
			{"name": "Gravity Well", "type": "aoe_target", "range": 16.0, "radius": 4.0, "delay": 0.6, "pull": true,
				"dmg": [70, 105, 140, 175], "ap": 0.5, "dtype": "magic", "slow": 0.4, "slow_dur": 1.5,
				"cd": [13, 12, 11, 10], "mana": [70, 70, 70, 70],
				"desc": "After 0.6 s, PULL every enemy in the area to its centre and slow them."},
			{"name": "Starpiercer", "type": "projectile", "range": 38.0, "speed": 60.0, "width": 1.8, "pierce": true,
				"dmg": [200, 280, 360], "ap": 0.7, "dtype": "magic", "recast": 2, "recast_window": 8.0,
				"cd": [80, 70, 60], "mana": [110, 110, 110],
				"desc": "Fire a piercing beam across the map. You can fire it 3 times within 8 s."},

		],
	},
	# ---------------------------------------------------------------- STALKER (advanced)
	"selka": {
		"name": "Selka", "title": "the Moonblade", "role": "stalker", "light": true, "style": "assassin", "look": "crescent",
		"difficulty": 5, "rating": {"damage": 8, "survival": 4, "control": 4, "mobility": 10},
		"color": Color(0.32, 0.34, 0.6), "accent": Color(0.75, 0.85, 1.0),
		"lore": "She dances from foe to foe by moonlight and never touches the ground for long.",
		"mods": {"ap": 10.0},
		"passive": {"name": "Lunar Mark", "desc": "Your abilities put a Moon Mark on enemies for 5 s. Your first basic attack on a marked enemy pops it for (40 + 12 per level + 50% AP) magic damage and restores 4% mana. Eclipse Rush through a marked enemy uses the mark and is ready again, so every skill can refresh it."},
		"abilities": [
			{"name": "Moon Disc", "type": "projectile", "range": 14.0, "speed": 36.0, "width": 1.5,
				"dmg": [70, 105, 140, 175], "ap": 0.6, "dtype": "magic", "slow": 0.3, "slow_dur": 1.2,
				"cd": [6, 5.5, 5, 4.5], "mana": [35, 35, 35, 35],
				"desc": "Throw a spinning crescent of moonlight 14 m. It damages, slows and marks the first enemy hit."},
			{"name": "Moon Veil", "type": "aoe_self", "radius": 4.0, "dmg": [40, 60, 80, 100], "ap": 0.3, "dtype": "magic",
				"shield": [40, 60, 80, 100], "shield_ap": 0.25, "duration": 2.0, "cd": [14, 13, 12, 11], "mana": [45, 45, 45, 45],
				"desc": "A flash of moonlight: small damage, marks enemies around you and gives a light shield."},
			{"name": "Lunar Step", "type": "dash", "dist": 7.0, "dash_speed": 42.0, "hit_radius": 1.8, "dmg": [50, 80, 110, 140], "ap": 0.4,
				"dtype": "magic", "cd": [10, 9, 8, 7], "mana": [40, 40, 40, 40],
				"desc": "Dash through enemies, marking every one you pass."},
			{"name": "Eclipse Rush", "type": "dash", "dist": 8.0, "dash_speed": 48.0, "hit_radius": 2.0, "reset_marked": true,
				"dmg": [95, 140, 185], "ap": 0.5, "dtype": "magic", "cd": [30, 26, 22], "mana": [40, 40, 40],
				"desc": "Dash 8 m through enemies. If you pass through one with a Moon Mark, the mark is used up and Eclipse Rush is READY AGAIN. Chain dashes from mark to mark!"},

		],
	},
	"kaelen": {
		"name": "Kaelen", "title": "the Banner Spear", "role": "stalker", "light": true, "style": "fighter", "look": "spear",
		"difficulty": 4, "rating": {"damage": 7, "survival": 5, "control": 7, "mobility": 9},
		"color": Color(0.72, 0.52, 0.25), "accent": Color(0.95, 0.3, 0.25), "fx": Color(0.55, 1.0, 0.85),
		"lore": "A general's spear who vaults over castle walls to strike from behind.",
		"mods": {"ad": 2.0, "ms": 0.5},
		"passive": {"name": "Sky Lance", "desc": "Every 4th basic attack, and your first attack after Spear Vault, deals +(20 + 5 per level + 35% AD) physical damage and knocks the target up for 0.4 s."},
		"abilities": [
			{"name": "Spear Vault", "type": "leap", "range": 9.0, "radius": 2.2, "arc": 2.2, "leap_speed": 38.0,
				"dmg": [50, 75, 100, 125], "ad": 0.5, "dtype": "phys", "recast": 1, "recast_window": 4.0,
				"cd": [9, 8.5, 8, 7.5], "mana": [35, 35, 35, 35],
				"desc": "Vault 9 m over anything, even walls, hitting enemies where you land. Vault again within 4 s."},
			{"name": "Wind Step", "type": "dash", "dist": 6.5, "dash_speed": 42.0, "hit_radius": 1.8,
				"dmg": [40, 60, 80, 100], "ad": 0.4, "dtype": "phys", "recast": 1, "recast_window": 3.0, "hero_cd": 0.4,
				"cd": [8, 7.5, 7, 6.5], "mana": [30, 30, 30, 30],
				"desc": "A quick, low dash that slices through enemies. Dash again within 3 s. Hitting a Protector refunds 40% of the cooldown."},
			{"name": "Piercing Lunge", "type": "target_dash", "range": 8.5, "dash_speed": 44.0,
				"dmg": [65, 100, 135, 170], "ad": 0.75, "dtype": "phys", "slow": 0.3, "slow_dur": 1.0,
				"cd": [8, 7, 6, 5], "mana": [35, 35, 35, 35],
				"desc": "Lunge spear-first onto any enemy unit, damaging and slowing it."},
			{"name": "Whirlwind Spear", "type": "aoe_self", "radius": 5.0, "ticks": 4, "dot_time": 1.6, "follow": true,
				"dmg": [160, 240, 320], "ad": 0.7, "dtype": "phys", "slow": 0.3, "slow_dur": 0.5,
				"unstoppable": 1.6, "buff": {"ms": 3.0}, "duration": 1.6, "recast": 1, "recast_window": 2.2,
				"cd": [75, 65, 55], "mana": [100, 100, 100],
				"desc": "Spin your spear for 1.6 s (Unstoppable and much faster), cutting enemies around you. Press again to finish with Skyward Thrust, a long dash.",
				"stages": [
					{"name": "Skyward Thrust", "type": "dash", "dist": 10.0, "dash_speed": 46.0, "hit_radius": 2.4,
						"dmg": [90, 135, 180], "ad": 0.5, "dtype": "phys", "cd": [75, 65, 55], "mana": [0, 0, 0],
						"desc": "Dash 10 m in a burst of wind, hitting everything on the way."},
				]},

		],
	},
	"ryn": {
		"name": "Ryn", "title": "the Riftblade", "role": "stalker", "light": true, "style": "assassin", "look": "katana",
		"difficulty": 4, "rating": {"damage": 9, "survival": 3, "control": 3, "mobility": 9},
		"color": Color(0.2, 0.18, 0.26), "accent": Color(0.62, 0.35, 1.0),
		"lore": "A swordsman who cuts holes in the world and steps through them.",
		"mods": {"ad": 2.0},
		"passive": {"name": "Riftcut", "desc": "Hits on an enemy Protector (attacks and abilities) add a Rift stack for 4 s. At 3 stacks they burst for bonus physical damage equal to 6% of the target's max health."},
		"abilities": [
			{"name": "Phase Cut", "type": "dash", "dist": 7.5, "dash_speed": 40.0, "hit_radius": 1.8,
				"dmg": [60, 95, 130, 165], "ad": 0.7, "dtype": "phys", "any_cd": 0.6, "cd": [9, 8, 7, 6], "mana": [30, 30, 30, 30],
				"desc": "Cut through everything in a line. Hitting ANY enemy (Protector, minion or monster) refunds 60% of the cooldown."},
			{"name": "Rift Step", "type": "dash", "dist": 5.5, "dash_speed": 44.0, "hit_radius": 1.6,
				"dmg": [30, 45, 60, 75], "ad": 0.35, "dtype": "phys", "slow": 0.25, "slow_dur": 1.0,
				"recast": 1, "recast_window": 3.0, "cd": [11, 10, 9, 8], "mana": [35, 35, 35, 35],
				"desc": "Step through a rift 5.5 m, slowing enemies you pass. Step again within 3 s."},
			{"name": "Crescent Kick", "type": "cone", "range": 4.5, "angle": 90.0, "dmg": [55, 85, 115, 145], "ad": 0.6,
				"dtype": "phys", "knockup": 0.6, "cd": [13, 12, 11, 10], "mana": [40, 40, 40, 40],
				"desc": "A rising kick that knocks up enemies in front of you."},
			{"name": "Thousand Cuts", "type": "flurry", "range": 8.0, "heroes_only": true, "hits": 5, "interval": 0.22,
				"dmg": [220, 320, 420], "ad": 1.2, "dtype": "phys", "cd": [70, 60, 50], "mana": [100, 100, 100],
				"desc": "Vanish into the rift (UNTARGETABLE) and slash an enemy Protector 5 times from every side."},

		],
	},
	# ---------------------------------------------------------------- RANGER (advanced)
	"azhar": {
		"name": "Azhar", "title": "the Dragonborn", "role": "ranger", "style": "archer", "look": "dragon",
		"difficulty": 3, "rating": {"damage": 9, "survival": 4, "control": 3, "mobility": 5},
		"color": Color(0.72, 0.2, 0.15), "accent": Color(1.0, 0.6, 0.15), "fx": Color(1.0, 0.45, 0.1),
		"lore": "Half dragon, all fire. When angry he grows wings.",
		"mods": {"ad": 11.0, "as": 0.05},
		"passive": {"name": "Dragon Fury", "desc": "Basic attacks build Fury (max 5; an attack with loaded ammo gives 2). At 5 Fury your next attack breathes fire: +(50 + 10 per level + 60% AD) physical damage to the target and every enemy around it."},
		"abilities": [
			{"name": "Fire Rounds", "type": "ammo", "shots": 3, "window": 6.0,
				"ammo": {"dmg": [20, 30, 40, 50], "ad": 0.25, "splash": 2.5},
				"cd": [7, 6.5, 6, 5.5], "mana": [30, 30, 30, 30],
				"desc": "Load 3 fire rounds: your next 3 basic attacks deal bonus damage and burst, hitting enemies around the target for 60% of it. Loaded rounds stack with your other ammo."},
			{"name": "Ash Rounds", "type": "ammo", "shots": 3, "window": 6.0,
				"ammo": {"dmg": [10, 15, 20, 25], "ad": 0.15, "slow": 0.3, "slow_dur": 1.5},
				"buff": {"ms": 1.0}, "duration": 2.0, "cd": [9, 8.5, 8, 7.5], "mana": [30, 30, 30, 30],
				"desc": "Load 3 ash rounds: your next 3 basic attacks slow the target by 30% for 1.5 s. You move faster for 2 s."},
			{"name": "Lance Rounds", "type": "ammo", "shots": 3, "window": 6.0,
				"ammo": {"dmg": [15, 25, 35, 45], "ad": 0.2, "pierce": 6.0},
				"buff": {"as": [0.15, 0.2, 0.25, 0.3]}, "duration": 4.0, "cd": [11, 10.5, 10, 9.5], "mana": [35, 35, 35, 35],
				"desc": "Load 3 lance rounds: your next 3 basic attacks pierce, hitting enemies up to 6 m behind the target. Gain attack speed for 4 s."},
			{"name": "Dragon Ascent", "type": "leap", "range": 12.0, "radius": 4.0, "arc": 7.0, "leap_speed": 30.0, "transform": true,
				"dmg": [150, 225, 300], "ad": 0.6, "dtype": "phys", "unstoppable": 1.0,
				"buff": {"range": 2.0, "ad": [25, 40, 55], "as": 0.3, "ms": 1.0, "splash": 0.4}, "duration": 10.0,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Take off as a dragon, fly up to 12 m and dive down, burning enemies where you land. Stay a dragon for 10 s: +2 range, bonus AD, attack speed, and every attack splashes 40% damage."},

		],
	},
	"tamsin": {
		"name": "Tamsin", "title": "the Cannoneer", "role": "ranger", "style": "gunner", "look": "cannon",
		"difficulty": 3, "rating": {"damage": 8, "survival": 4, "control": 6, "mobility": 6},
		"color": Color(0.3, 0.45, 0.75), "accent": Color(1.0, 0.55, 0.25),
		"lore": "A tinkerer who built a cannon too heavy to lift, then lifted it anyway.",
		"mods": {"ad": 12.0, "as": 0.05},
		"passive": {"name": "Loaded Round", "desc": "After you use an ability, your next basic attack within 4 s gains +4 range and deals +(30 + 5 per level + 50% AD) bonus damage. Basic attacks cut Flip Shot's cooldown by 0.6 s."},
		"abilities": [
			{"name": "Flip Shot", "type": "dash", "dist": 6.0, "buff": {"as": 0.2}, "duration": 2.0,
				"cd": [8, 7.5, 7, 6.5], "mana": [30, 30, 30, 30],
				"desc": "Flip 6 m and load a round. Each basic attack cuts this cooldown by 0.6 s, so keep shooting!"},
			{"name": "Sticky Bomb", "type": "aoe_target", "range": 14.0, "radius": 3.5, "delay": 1.0,
				"dmg": [50, 75, 100, 125], "ad": 0.4, "dtype": "phys", "knockback": 3.5, "kb_mode": "center",
				"cd": [10, 9.5, 9, 8.5], "mana": [50, 50, 50, 50],
				"desc": "Lob a bomb that blows up after 1 s, blasting enemies away from the centre. Little damage: use it to make space."},
			{"name": "Bolas", "type": "projectile", "range": 15.0, "speed": 34.0, "width": 1.4,
				"dmg": [30, 45, 60, 75], "ad": 0.3, "dtype": "phys", "slow": 0.5, "slow_dur": 2.0,
				"cd": [11, 10, 9, 8], "mana": [40, 40, 40, 40],
				"desc": "Throw weighted ropes that SLOW the first enemy hit by 50% for 2 s, so you can keep shooting them."},
			{"name": "Siege Cannon", "type": "projectile", "range": 30.0, "speed": 45.0, "width": 2.2, "heroes_first": true,
				"dmg": [200, 300, 400], "ad": 1.0, "dtype": "phys", "knockback": 6.0, "kb_mode": "dir", "wall_stun": 1.2,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Fire the big cannon. The first enemy Protector hit is blasted 6 m back, STUNNED if they hit a wall."},

		],
	},
	"faen": {
		"name": "Faen", "title": "the Shiftbow", "role": "ranger", "light": true, "style": "archer", "look": "shiftbow",
		"difficulty": 5, "rating": {"damage": 9, "survival": 5, "control": 4, "mobility": 7},
		"color": Color(0.28, 0.52, 0.3), "accent": Color(0.85, 1.0, 0.6), "fx": Color(0.4, 1.0, 0.5), "roles": ["stalker"],
		"lore": "A forest hunter whose bow folds into twin blades.",
		"mods": {"ad": 3.0},
		"stances": ["Bow Form", "Blade Form"],
		"stance_buff": [{}, {"range": -7.5, "ad": 15.0, "lifesteal": 0.1, "armor": 15.0}],
		"passive": {"name": "Twin Craft", "desc": "Switching form empowers your next attack (+50% AD) and gives 30% attack speed for 3 s. Blade Form: melee range, +15 AD, +10% life steal and +15 armor, and different skills."},
		"abilities": [
			{"name": "Split Arrow", "type": "projectile", "range": 18.0, "speed": 42.0, "width": 1.2, "pierce": true,
				"dmg": [60, 95, 130, 165], "ad": 0.9, "dtype": "phys", "slow": 0.2, "slow_dur": 1.0,
				"cd": [7, 6.5, 6, 5.5], "mana": [35, 35, 35, 35],
				"desc": "BOW: an arrow that passes through every enemy in a line.",
				"alt": {"name": "Reaping Dash", "type": "dash", "dist": 6.0, "hit_radius": 1.8, "dmg": [60, 95, 130, 165], "ad": 0.8,
					"dtype": "phys", "cd": [7, 6.5, 6, 5.5], "mana": [35, 35, 35, 35],
					"desc": "BLADE: dash 6 m, cutting through enemies."}},
			{"name": "Shift", "type": "stance", "cd": [2.5, 2.5, 2.5, 2.5], "mana": [0, 0, 0, 0],
				"desc": "Fold your bow into twin blades, or back. Your Q, E and R change too."},
			{"name": "Thorn Trap", "type": "aoe_target", "range": 14.0, "radius": 3.0, "delay": 0.6,
				"dmg": [50, 80, 110, 140], "ad": 0.5, "dtype": "phys", "root": 1.0, "cd": [12, 11, 10, 9], "mana": [45, 45, 45, 45],
				"desc": "BOW: thorns burst from the ground after 0.6 s, ROOTING enemies.",
				"alt": {"name": "Whirling Blades", "type": "aoe_self", "radius": 4.0, "dmg": [70, 105, 140, 175], "ad": 0.8,
					"dtype": "phys", "vamp": 0.3, "cd": [12, 11, 10, 9], "mana": [45, 45, 45, 45],
					"desc": "BLADE: spin both blades, healing for 30% of the damage."}},
			{"name": "Verdant Volley", "type": "aoe_target", "range": 20.0, "radius": 6.0, "ticks": 5, "dot_time": 2.0,
				"dmg": [260, 390, 520], "ad": 1.0, "dtype": "phys", "slow": 0.3, "slow_dur": 0.6,
				"cd": [75, 65, 55], "mana": [100, 100, 100],
				"desc": "BOW: rain enchanted arrows on an area for 2 s.",
				"alt": {"name": "Wild Hunt", "type": "target_dash", "range": 9.0, "heroes_only": true, "dmg": [220, 330, 440], "ad": 1.2,
					"missing_hp": 0.15, "dtype": "phys", "cd": [75, 65, 55], "mana": [100, 100, 100],
					"desc": "BLADE: pounce on an enemy Protector. Bonus damage from their missing health."}},
		],
	},
	# v1.5: Iskra clings to walls (Perch, in kits.gd). Gold Lane, or jungle as a flex pick.
	"iskra": {
		"name": "Iskra", "title": "the Wallwing", "role": "stalker", "light": true, "style": "assassin", "look": "wallwing",
		"difficulty": 5, "rating": {"damage": 9, "survival": 4, "control": 5, "mobility": 10},
		"color": Color(0.24, 0.26, 0.34), "accent": Color(1.0, 0.72, 0.3), "fx": Color(1.0, 0.75, 0.35), "roles": ["arcanist"],
		"lore": "A cliff-dweller who never learned to fear heights. He hunts from the walls.",
		"mods": {"ad": 9.0},
		# v1.5 rework: two forms - on the ground (short-range strikes) and on a wall (long-range bolts, new skills)
		"stances": ["On the Ground", "On the Wall"],
		"stance_buff": [{"as": 0.12, "lifesteal": 0.12}, {"range": 7.5}],   # ground: quick, self-healing strikes (for clearing camps)
		"passive": {"name": "Wallwing", "desc": "On the ground Iskra strikes up close. With Wall Climb he climbs onto a wall and STAYS there: his attacks become long-range bolts and every skill changes. The only ways down are Wall Drop (skill 3) or his ultimate (skill 4) - or being knocked out of the sky during Wall Flight. Landing makes his next attack within 3 s a Swoop: +(40 + 8 per level + 50% AD) damage and a 30% slow."},
		"abilities": [
			{"name": "Talon Dive", "type": "bird_dive", "range": 5.0, "radius": 2.6, "delay": 0.25,
				"dmg": [70, 105, 140, 175], "ad": 0.7, "dtype": "phys", "slow": 0.3, "slow_dur": 1.0,
				"cd": [7, 6.5, 6, 5.5], "mana": [35, 35, 35, 35],
				"desc": "A spirit hawk smashes down on a spot close to you, damaging and slowing enemies there.",
				"alt": {"name": "Sky Dive", "type": "bird_dive", "range": 11.0, "radius": 3.2, "delay": 0.3,
					"dmg": [70, 105, 140, 175], "ad": 0.7, "dtype": "phys", "slow": 0.3, "slow_dur": 1.0,
					"cd": [7, 6.5, 6, 5.5], "mana": [35, 35, 35, 35],
					"desc": "From the wall: the spirit hawk dives much further (11 m) on a bigger area."}},
			{"name": "Wall Climb", "type": "climb", "range": 9.0,
				"cd": [6, 5.5, 5, 4.5], "mana": [30, 30, 30, 30],
				"desc": "Climb onto a wall within 9 m (aim at a wall: rocks, jungle walls, the map edge). You stay up there until you use skill 3 or 4: your attacks reach far and your skills change.",
				"alt": {"name": "Wall Flight", "type": "wall_flight", "range": 30.0, "speed": 38.0,
					"cd": [0.3, 0.3, 0.3, 0.3], "mana": [10, 10, 10, 10],
					"desc": "Fly fast to another wall up to 30 m away (almost no cooldown - chain walls to gank), shooting the nearest enemy as you go. A stun, root, knock-up or silence on the way and you fall to the ground (stunned briefly)."}},
			{"name": "Shadow Talon", "type": "target_dash", "range": 9.0,
				"dmg": [65, 100, 135, 170], "ad": 0.75, "dtype": "phys",
				"cd": [8, 7, 6, 5], "mana": [35, 35, 35, 35],
				"desc": "Leap onto any enemy unit and strike it.",
				"alt": {"name": "Wall Drop", "type": "wall_drop", "range": 12.0, "radius": 2.4,
					"dmg": [90, 135, 180, 225], "ad": 0.9, "dtype": "phys", "slow": 0.4, "slow_dur": 1.0,
					"cd": [8, 7, 6, 5], "mana": [0, 0, 0, 0],
					"desc": "Get down off the wall: drop onto an enemy within 12 m (aim at them) or onto any spot, with a heavy, slowing hit where you land. Free to cast."}},
			{"name": "Thousand Talons", "type": "flurry", "range": 9.0, "heroes_only": true, "hits": 7, "interval": 0.2, "aerial": true,
				"dmg": [220, 330, 440], "ad": 1.1, "dtype": "phys",
				"cd": [70, 60, 50], "mana": [100, 100, 100],
				"desc": "Take to the air and strike an enemy Protector 7 times from every side, untargetable, then dive down on them. From a wall you drop to the ground to do it."},
		],
	},
}

## Protectors that can play `role` (their main role, or a flex role from "roles", v1.5).
static func for_role(role: String) -> Array:
	var out: Array = []
	for id in LIST:
		if role in roles_of(id):
			out.append(id)
	return out

## Main role first, then any flex roles.
static func roles_of(id: String) -> Array:
	var pd: Dictionary = LIST[id]
	var out: Array = [pd["role"]]
	for r in pd.get("roles", []):
		if not r in out:
			out.append(r)
	return out

## v1.4: difficulty as stars, e.g. "★★★☆☆".
static func stars(id: String) -> String:
	var d: int = int(LIST[id].get("difficulty", 1))
	return "★".repeat(d) + "☆".repeat(5 - d)

const DIFF_NAMES := ["", "Easy", "Normal", "Hard", "Expert", "Master"]

static func diff_name(id: String) -> String:
	return DIFF_NAMES[int(LIST[id].get("difficulty", 1))]

## Protectors of a role, easiest first.
static func for_role_sorted(role: String, main_only := false) -> Array:
	var out := for_role(role)
	if main_only:
		out = out.filter(func(id): return LIST[id]["role"] == role)
	out.sort_custom(func(a, b): return int(LIST[a].get("difficulty", 1)) < int(LIST[b].get("difficulty", 1)))
	return out

## v1.5: choose both teams' Protectors for a match (the player's pick plus bots).
## Done on the menu so the loading screen can show everyone before the map is built.
## Returns [{team, role, pid, skin, player}] in spawn order (team 0 roles, then team 1).
static func pick_lineup(player_pid: String, player_role: String, practice := false) -> Array:
	var out: Array = []
	for t in [0, 1]:
		var used: Array = []   # a flex Protector plays only one role per team
		if t == 0:
			used.append(player_pid)
		for role in Global.ROLES:
			var is_player: bool = t == 0 and role == player_role
			if practice and not is_player:
				continue   # Test Mode: only you; the practice node adds the dummies
			var pid: String
			var options: Array = for_role(role).duplicate()
			for u in used:
				if options.size() > 1 and not is_player:
					options.erase(u)
			if is_player:
				pid = player_pid if LIST.has(player_pid) else options[0]
			elif role == player_role and options.size() > 1:
				options.erase(player_pid)
				pid = options[randi() % options.size()]
			else:
				pid = options[randi() % options.size()]
			# you wear your equipped skin; about 1 in 4 bots wear their hero's skin
			var sk := ""
			if is_player:
				sk = Global.equipped_skin(pid)
			elif randf() < 0.25 and not Global.passivetest:
				sk = str(Skins.for_hero(pid).get("id", ""))
			used.append(pid)
			out.append({"team": t, "role": role, "pid": pid, "skin": sk, "player": is_player})
	return out
