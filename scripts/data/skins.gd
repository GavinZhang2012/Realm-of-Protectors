class_name Skins
extends RefCounted
## v1.2: one skin for each of the 8 basic Protectors. Bought with coins earned by winning matches.
## A skin recolours the model (color / accent), adds themed parts ("extra", built in models.gd),
## a floating aura around the feet, and recolours every ability effect ("fx").

const LIST := {
	"brakka": {"id": "brakka_magma", "name": "Magma Core", "price": 500,
		"color": Color(0.24, 0.21, 0.22), "accent": Color(1.0, 0.45, 0.12), "fx": Color(1.0, 0.5, 0.15),
		"extra": "magma", "aura": Color(1.0, 0.45, 0.1),
		"desc": "Basalt armour split by rivers of lava. Every slam erupts in fire."},
	"kaida": {"id": "kaida_celestial", "name": "Celestial Blade", "price": 600,
		"color": Color(0.92, 0.9, 0.96), "accent": Color(0.4, 0.75, 1.0), "fx": Color(0.45, 0.8, 1.0),
		"extra": "wings", "aura": Color(0.6, 0.85, 1.0),
		"desc": "White-gold armour, wings of light and a blade forged from the sky."},
	"morwen": {"id": "morwen_frost", "name": "Frost Witch", "price": 500,
		"color": Color(0.5, 0.7, 0.95), "accent": Color(0.75, 0.97, 1.0), "fx": Color(0.55, 0.9, 1.0),
		"extra": "ice", "aura": Color(0.7, 0.95, 1.0),
		"desc": "Her curses freeze instead of burn. An ice crown and a crystal staff."},
	"solis": {"id": "solis_eclipse", "name": "Eclipse", "price": 600,
		"color": Color(0.26, 0.16, 0.36), "accent": Color(1.0, 0.35, 0.75), "fx": Color(1.0, 0.4, 0.8),
		"extra": "eclipse", "aura": Color(1.0, 0.4, 0.85),
		"desc": "The star that swallowed the sun. Orbiting rings and a black-pink corona."},
	"vex": {"id": "vex_neon", "name": "Neon Phantom", "price": 500,
		"color": Color(0.11, 0.11, 0.15), "accent": Color(0.2, 1.0, 0.85), "fx": Color(0.25, 1.0, 0.85),
		"extra": "neon", "aura": Color(0.2, 1.0, 0.85),
		"desc": "A cyber assassin with a glowing visor and light blades."},
	"thorne": {"id": "thorne_autumn", "name": "Autumn Ancient", "price": 500,
		"color": Color(0.66, 0.36, 0.16), "accent": Color(1.0, 0.6, 0.2), "fx": Color(1.0, 0.55, 0.2),
		"extra": "antlers", "aura": Color(1.0, 0.6, 0.25),
		"desc": "The forest in its last bright season. Antlers of branches and falling leaves."},
	"lyra": {"id": "lyra_starlight", "name": "Starlight", "price": 500,
		"color": Color(0.16, 0.2, 0.46), "accent": Color(1.0, 0.85, 0.4), "fx": Color(1.0, 0.85, 0.4),
		"extra": "stars", "aura": Color(1.0, 0.9, 0.5),
		"desc": "A night-sky cloak, a bow of starlight and golden arrows."},
	"grit": {"id": "grit_golden", "name": "Golden Outlaw", "price": 500,
		"color": Color(0.56, 0.15, 0.16), "accent": Color(1.0, 0.78, 0.25), "fx": Color(1.0, 0.7, 0.2),
		"extra": "gold", "aura": Color(1.0, 0.8, 0.3),
		"desc": "A crimson coat, a solid-gold revolver and bullets that leave golden trails."},
}

## The skin with this id, or {} (the default look).
static func by_id(id: String) -> Dictionary:
	for pid in LIST:
		if LIST[pid]["id"] == id:
			return LIST[pid]
	return {}

static func for_hero(pid: String) -> Dictionary:
	return LIST.get(pid, {})
