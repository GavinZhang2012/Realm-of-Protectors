class_name Items
extends RefCounted
## Equipment sold in the shop. Pure data.
## Stat keys: ad, ap, hp, mana, armor, mr, as (attack speed %), crit (chance), ms (move speed),
## cdr (cooldown reduction), lifesteal, mpen (magic pen %), thorns (reflect %), onhit (magic dmg per hit),
## monster (bonus dmg vs monsters), hp_regen, mana_regen

const CATS := ["attack", "magic", "defense", "boots"]
const CAT_NAMES := {"attack": "Attack", "magic": "Magic", "defense": "Defense", "boots": "Boots"}

const LIST := {
	# ---------------------------------------------------- attack
	"iron_fang": {"name": "Iron Fang", "cost": 450, "cat": "attack", "stats": {"ad": 15}},
	"quick_dagger": {"name": "Quick Dagger", "cost": 400, "cat": "attack", "stats": {"as": 0.15}},
	"hunters_talon": {"name": "Hunter's Talon", "cost": 450, "cat": "attack", "stats": {"ad": 10, "monster": 0.3, "hp_regen": 2.0},
		"note": "+30% damage to jungle monsters."},
	"storm_blade": {"name": "Stormbreaker Blade", "cost": 1300, "cat": "attack", "stats": {"ad": 40, "cdr": 0.1}},
	"crimson_reaver": {"name": "Crimson Reaver", "cost": 1400, "cat": "attack", "stats": {"ad": 35, "lifesteal": 0.12}},
	"gale_bow": {"name": "Gale Bow", "cost": 1250, "cat": "attack", "stats": {"as": 0.35, "crit": 0.2}},
	"viper_edge": {"name": "Viper's Edge", "cost": 2600, "cat": "attack", "stats": {"ad": 45, "as": 0.35, "onhit": 30}},
	"sunforged": {"name": "Sunforged Greatsword", "cost": 3000, "cat": "attack", "stats": {"ad": 75, "crit": 0.3}},
	"warlord_axe": {"name": "Warlord's Axe", "cost": 2900, "cat": "attack", "stats": {"ad": 55, "hp": 350, "cdr": 0.15}},
	# ---------------------------------------------------- magic
	"ember_shard": {"name": "Ember Shard", "cost": 450, "cat": "magic", "stats": {"ap": 25}},
	"sapphire_vial": {"name": "Sapphire Vial", "cost": 400, "cat": "magic", "stats": {"mana": 250, "mana_regen": 1.0}},
	"sage_lantern": {"name": "Sage's Lantern", "cost": 1150, "cat": "magic", "stats": {"ap": 50, "mana": 250, "cdr": 0.1}},
	"witch_moon": {"name": "Witch Moon Pendant", "cost": 2500, "cat": "magic", "stats": {"ap": 70, "mana": 300, "cdr": 0.2}},
	"void_codex": {"name": "Void Codex", "cost": 2800, "cat": "magic", "stats": {"ap": 90, "mpen": 0.3}},
	"starweave": {"name": "Starweave Staff", "cost": 3000, "cat": "magic", "stats": {"ap": 130}},
	"soul_lantern": {"name": "Soul Lantern", "cost": 2700, "cat": "magic", "stats": {"ap": 65, "hp": 400, "mr": 30}},
	# ---------------------------------------------------- defense
	"vital_gem": {"name": "Vital Gem", "cost": 800, "cat": "defense", "stats": {"hp": 250}},
	"oak_plate": {"name": "Oak Plate", "cost": 500, "cat": "defense", "stats": {"armor": 25}},
	"mistcloak": {"name": "Mistcloak", "cost": 500, "cat": "defense", "stats": {"mr": 25}},
	"heart_mountain": {"name": "Heart of the Mountain", "cost": 2800, "cat": "defense", "stats": {"hp": 800, "armor": 40}},
	"titan_aegis": {"name": "Titan's Aegis", "cost": 2700, "cat": "defense", "stats": {"hp": 600, "mr": 50, "cdr": 0.1}},
	"bramble_mail": {"name": "Bramble Mail", "cost": 2500, "cat": "defense", "stats": {"hp": 350, "armor": 60, "thorns": 0.25},
		"note": "Reflects 25% of basic attack damage taken back to the attacker."},
	"unbroken_will": {"name": "Unbroken Will", "cost": 2300, "cat": "defense", "stats": {"hp": 350, "mr": 35, "ten": 0.3},
		"note": "Crowd control on you (stun, root, slow, silence) lasts 30% shorter."},
	"phoenix_plume": {"name": "Phoenix Plume", "cost": 2900, "cat": "defense", "stats": {"hp": 500, "armor": 30, "mr": 30, "hp_regen": 8.0}},
	# ---------------------------------------------------- boots (only one pair)
	"swift_boots": {"name": "Swift Boots", "cost": 500, "cat": "boots", "stats": {"ms": 1.0}},
	"warrior_treads": {"name": "Warrior Treads", "cost": 1100, "cat": "boots", "stats": {"ms": 1.6, "armor": 20, "ten": 0.15}, "from": "swift_boots"},
	"arcane_slippers": {"name": "Arcane Slippers", "cost": 1100, "cat": "boots", "stats": {"ms": 1.6, "cdr": 0.15}, "from": "swift_boots"},
	"swiftstrike_greaves": {"name": "Swiftstrike Greaves", "cost": 1100, "cat": "boots", "stats": {"ms": 1.6, "as": 0.3}, "from": "swift_boots"},
	"mystic_steps": {"name": "Mystic Steps", "cost": 1100, "cat": "boots", "stats": {"ms": 1.6, "mr": 25, "ten": 0.3}, "from": "swift_boots"},
}

## Recommended build per role (bots buy these in order; the shop highlights them).
const BUILDS := {
	"vanguard": ["swift_boots", "oak_plate", "warrior_treads", "heart_mountain", "unbroken_will", "warlord_axe", "titan_aegis", "phoenix_plume"],
	"arcanist": ["ember_shard", "swift_boots", "sage_lantern", "arcane_slippers", "witch_moon", "void_codex", "starweave", "soul_lantern"],
	"stalker": ["hunters_talon", "swift_boots", "crimson_reaver", "warrior_treads", "warlord_axe", "heart_mountain", "sunforged", "bramble_mail"],
	"ranger": ["iron_fang", "swift_boots", "gale_bow", "swiftstrike_greaves", "sunforged", "viper_edge", "crimson_reaver", "phoenix_plume"],
}

const STAT_NAMES := {
	"ad": "Attack Damage", "ap": "Ability Power", "hp": "Health", "mana": "Mana", "armor": "Armor", "mr": "Magic Resist",
	"as": "Attack Speed", "crit": "Crit Chance", "ms": "Move Speed", "cdr": "Cooldown Reduction", "lifesteal": "Life Steal",
	"mpen": "Magic Penetration", "thorns": "Thorns", "onhit": "Magic Dmg on Hit", "monster": "Dmg vs Monsters",
	"hp_regen": "Health Regen/s", "mana_regen": "Mana Regen/s", "ten": "Tenacity",
}
const PERCENT_STATS := ["as", "crit", "cdr", "lifesteal", "mpen", "thorns", "monster", "ten"]

static func stat_lines(id: String) -> String:
	var it: Dictionary = LIST[id]
	var lines: PackedStringArray = []
	for k in it["stats"]:
		var v = it["stats"][k]
		if k in PERCENT_STATS:
			lines.append("+%d%% %s" % [int(round(v * 100.0)), STAT_NAMES[k]])
		elif k == "ms":
			lines.append("+%d%% %s" % [int(round(v / 7.0 * 100.0)), STAT_NAMES[k]])
		else:
			lines.append("+%s %s" % [str(v), STAT_NAMES[k]])
	if it.has("note"):
		lines.append(it["note"])
	if it.has("from"):
		lines.append("Upgrades from %s (its cost is subtracted)." % LIST[it["from"]]["name"])
	return "\n".join(lines)
