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
		"color": Color(0.55, 0.62, 0.72), "accent": Color(0.85, 0.75, 0.45),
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
		"color": Color(0.8, 0.45, 0.3), "accent": Color(0.95, 0.9, 0.8),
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
		"name": "Vex", "title": "the Nightfang", "role": "stalker", "style": "assassin",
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
		"color": Color(0.35, 0.55, 0.25), "accent": Color(0.7, 0.45, 0.2),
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
		"color": Color(0.35, 0.75, 0.7), "accent": Color(0.95, 0.95, 1.0),
		"lore": "An archer who rides the wind and never misses twice.",
		"mods": {},
		"passive": {"name": "Tailwind", "desc": "Each basic attack gives a Wind stack for 3 seconds (max 4). Each stack gives +0.5 move speed and +5% attack speed."},
		"abilities": [
			{"name": "Piercing Arrow", "type": "projectile", "range": 20.0, "speed": 45.0, "width": 1.2, "pierce": true,
				"dmg": [55, 90, 125, 160], "ad": 0.9, "dtype": "phys",
				"cd": [7, 6.5, 6, 5.5], "mana": [50, 50, 50, 50],
				"desc": "Fire an arrow that passes through every enemy in a line."},
			{"name": "Rapid Fire", "type": "buff", "buff": {"as": [0.35, 0.45, 0.55, 0.65]}, "duration": 4.0,
				"cd": [14, 13, 12, 11], "mana": [40, 40, 40, 40],
				"desc": "Greatly increase your attack speed."},
			{"name": "Tumble", "type": "dash", "dist": 6.0, "empower": [30, 50, 70, 90], "empower_ad": 0.4,
				"cd": [10, 9, 8, 7], "mana": [30, 30, 30, 30],
				"desc": "Roll a short distance. Your next attack deals bonus damage."},
			{"name": "Arrow Storm", "type": "aoe_target", "range": 20.0, "radius": 7.0, "ticks": 5, "dot_time": 2.5,
				"dmg": [250, 375, 500], "ad": 0.9, "dtype": "phys", "slow": 0.4, "slow_dur": 0.6,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Rain arrows on an area for 2.5 seconds, damaging and slowing enemies."},
		],
	},
	"grit": {
		"name": "Grit", "title": "the Gunslinger", "role": "ranger", "style": "gunner",
		"color": Color(0.6, 0.4, 0.25), "accent": Color(1.0, 0.65, 0.2),
		"lore": "A bounty hunter with a gun almost as loud as her temper.",
		"mods": {"ad": 5.0},
		"passive": {"name": "Headshot", "desc": "Every 5th basic attack is a Headshot that deals bonus physical damage (35 + 8 per level + 60% AD)."},
		"abilities": [
			{"name": "Buckshot", "type": "cone", "range": 11.0, "angle": 55.0, "dmg": [80, 125, 170, 215], "ad": 1.0,
				"dtype": "phys", "cd": [7, 6.5, 6, 5.5], "mana": [45, 45, 45, 45],
				"desc": "Blast a spray of pellets in a cone in front of you."},
			{"name": "Focus", "type": "buff", "buff": {"range": 3.0, "ad": [20, 32, 44, 56], "as": 0.15}, "duration": 5.0,
				"cd": [16, 15, 14, 13], "mana": [50, 50, 50, 50],
				"desc": "Steady your aim: bonus attack range, attack damage and 15% attack speed."},
			{"name": "Roll", "type": "dash", "dist": 6.0, "buff": {"as": 0.3}, "duration": 2.0, "cleanse": true,
				"cd": [11, 10, 9, 8], "mana": [30, 30, 30, 30],
				"desc": "Roll away, shaking off slows and roots, and gain attack speed for 2 seconds."},
			{"name": "Deadeye", "type": "projectile", "range": 40.0, "speed": 60.0, "width": 1.5,
				"dmg": [300, 450, 600], "ad": 1.4, "dtype": "phys", "heroes_first": true,
				"cd": [80, 70, 60], "mana": [100, 100, 100],
				"desc": "Fire one huge shot across the map. Hits the first enemy Protector in its path."},
		],
	},
}

static func for_role(role: String) -> Array:
	var out: Array = []
	for id in LIST:
		if LIST[id]["role"] == role:
			out.append(id)
	return out
