class_name Items
extends RefCounted
## Equipment sold in the shop. Pure data. v1.3: Honor of Kings style.
##   - Three tiers: basic components -> intermediate -> finished items, built from recipes ("from").
##     Buying an item uses the components you carry and subtracts their cost (they merge into it).
##   - Finished items have a Unique Passive ("passive"); the same passive never stacks.
##   - Jungle items are for Stalkers (who carry Smite). They evolve with monster kills
##     ("stack" stats per stack, "evolved" bonus at MAX_STACKS).
##   - One pair of boots, one jungle item, 6 slots. Selling refunds 60%.
## Stat keys: ad, ap, hp, mana, armor, mr, as (attack speed %), crit (chance), ms (move speed),
## cdr (cooldown reduction), lifesteal, mpen (magic pen %), apen (armor pen %), thorns (reflect %),
## onhit (magic dmg per hit), monster (bonus dmg vs monsters), hp_regen, mana_regen, ten (tenacity)

const CATS := ["attack", "magic", "defense", "boots", "jungle"]
const CAT_NAMES := {"attack": "Attack", "magic": "Magic", "defense": "Defense", "boots": "Movement", "jungle": "Jungle"}
const TIER_NAMES := {1: "Basic", 2: "Intermediate", 3: "Advanced"}
const SELL_RATE := 0.6
const MAX_SLOTS := 6
const MAX_STACKS := 12

const LIST := {
	# ======================================================== attack
	"iron_fang": {"name": "Iron Fang", "cost": 350, "cat": "attack", "tier": 1, "stats": {"ad": 12}},
	"quick_dagger": {"name": "Quick Dagger", "cost": 350, "cat": "attack", "tier": 1, "stats": {"as": 0.12}},
	"lucky_coin": {"name": "Lucky Coin", "cost": 400, "cat": "attack", "tier": 1, "stats": {"crit": 0.1}},
	"vampire_tooth": {"name": "Vampire Tooth", "cost": 400, "cat": "attack", "tier": 1, "stats": {"ad": 8, "lifesteal": 0.06}},
	"serrated_blade": {"name": "Serrated Blade", "cost": 950, "cat": "attack", "tier": 2, "stats": {"ad": 25, "apen": 0.08},
		"from": ["iron_fang", "iron_fang"]},
	"gale_bow": {"name": "Gale Bow", "cost": 1000, "cat": "attack", "tier": 2, "stats": {"as": 0.22, "crit": 0.12},
		"from": ["quick_dagger", "lucky_coin"]},
	"blood_axe": {"name": "Blood Axe", "cost": 1000, "cat": "attack", "tier": 2, "stats": {"ad": 22, "lifesteal": 0.1},
		"from": ["vampire_tooth", "iron_fang"]},
	"storm_blade": {"name": "Stormbreaker Blade", "cost": 2200, "cat": "attack", "tier": 3, "stats": {"ad": 50, "cdr": 0.1},
		"from": ["serrated_blade", "iron_fang"],
		"passive": {"id": "charged", "name": "Charged Edge", "desc": "After you cast an ability, your next basic attack within 4 s deals +60% AD bonus damage (2 s cooldown)."}},
	"crimson_reaver": {"name": "Crimson Reaver", "cost": 2400, "cat": "attack", "tier": 3, "stats": {"ad": 45, "lifesteal": 0.14},
		"from": ["blood_axe", "iron_fang"],
		"passive": {"id": "bloodthirst", "name": "Bloodthirst", "desc": "Below 40% health, your life steal is doubled."}},
	"viper_edge": {"name": "Viper's Edge", "cost": 2500, "cat": "attack", "tier": 3, "stats": {"ad": 30, "as": 0.35, "onhit": 25},
		"from": ["gale_bow", "quick_dagger"],
		"passive": {"id": "venom", "name": "Venom Storm", "desc": "Every 3rd basic attack sends a bolt of lightning that chains to up to 3 enemies for 70 + 30% AD magic damage."}},
	"sunforged": {"name": "Sunforged Greatsword", "cost": 2900, "cat": "attack", "tier": 3, "stats": {"ad": 65, "crit": 0.22},
		"from": ["gale_bow", "serrated_blade"],
		"passive": {"id": "sunfire", "name": "Sunfire Edge", "desc": "Critical hits deal 225% damage instead of 175%."}},
	"warlord_axe": {"name": "Warlord's Axe", "cost": 2700, "cat": "attack", "tier": 3, "stats": {"ad": 45, "hp": 350, "cdr": 0.15},
		"from": ["serrated_blade", "vital_gem"],
		"passive": {"id": "rend", "name": "Rend", "desc": "Basic attacks on Protectors strip 6% of their armor for 3 s, stacking 5 times (30%)."}},
	"doombringer": {"name": "Doombringer", "cost": 2600, "cat": "attack", "tier": 3, "stats": {"ad": 40, "as": 0.15, "apen": 0.35},
		"from": ["serrated_blade", "quick_dagger"],
		"passive": {"id": "breaker", "name": "Armor Breaker", "desc": "Your physical damage ignores 35% of the target's armor. Made for killing tanks."}},
	# ======================================================== magic
	"ember_shard": {"name": "Ember Shard", "cost": 400, "cat": "magic", "tier": 1, "stats": {"ap": 22}},
	"sapphire_vial": {"name": "Sapphire Vial", "cost": 300, "cat": "magic", "tier": 1, "stats": {"mana": 200, "mana_regen": 0.8}},
	"rune_ring": {"name": "Rune Ring", "cost": 350, "cat": "magic", "tier": 1, "stats": {"cdr": 0.05, "mana": 100}},
	"sage_lantern": {"name": "Sage's Lantern", "cost": 950, "cat": "magic", "tier": 2, "stats": {"ap": 40, "mana": 250, "cdr": 0.08},
		"from": ["ember_shard", "sapphire_vial"]},
	"mystic_tome": {"name": "Mystic Tome", "cost": 1000, "cat": "magic", "tier": 2, "stats": {"ap": 55},
		"from": ["ember_shard", "ember_shard"]},
	"witch_moon": {"name": "Witch Moon Pendant", "cost": 2400, "cat": "magic", "tier": 3, "stats": {"ap": 70, "mana": 300, "cdr": 0.2},
		"from": ["sage_lantern", "rune_ring"],
		"passive": {"id": "moonrise", "name": "Moonrise", "desc": "Casting your ultimate takes 20% off the remaining cooldown of your other abilities."}},
	"void_codex": {"name": "Void Codex", "cost": 2600, "cat": "magic", "tier": 3, "stats": {"ap": 80, "mpen": 0.3},
		"from": ["mystic_tome", "ember_shard"],
		"passive": {"id": "void", "name": "Void Pierce", "desc": "Your magic damage ignores 30% of the target's magic resist."}},
	"starweave": {"name": "Starweave Staff", "cost": 2900, "cat": "magic", "tier": 3, "stats": {"ap": 110},
		"from": ["mystic_tome", "mystic_tome"],
		"passive": {"id": "overflow", "name": "Overflow", "desc": "Increases your total Ability Power by 25%."}},
	"soul_lantern": {"name": "Soul Lantern", "cost": 2500, "cat": "magic", "tier": 3, "stats": {"ap": 60, "hp": 400, "mr": 30},
		"from": ["sage_lantern", "vital_gem"],
		"passive": {"id": "soul", "name": "Soul Ward", "desc": "Gain a shield of 120 + 40% AP for 3 s when you drop below 30% health (45 s cooldown)."}},
	"grimoire": {"name": "Scorched Grimoire", "cost": 2600, "cat": "magic", "tier": 3, "stats": {"ap": 75, "hp": 200},
		"from": ["mystic_tome", "vital_gem"],
		"passive": {"id": "witchfire", "name": "Witchfire", "desc": "Abilities set enemy Protectors on fire: 3 burns of 1.2% max health + 10% AP magic damage over 3 s."}},
	"frost_orb": {"name": "Frost Orb", "cost": 2400, "cat": "magic", "tier": 3, "stats": {"ap": 65, "hp": 300},
		"from": ["sage_lantern", "ember_shard"],
		"passive": {"id": "chill", "name": "Chill", "desc": "Ability hits slow enemies by 25% for 1 s."}},
	# ======================================================== defense
	"vital_gem": {"name": "Vital Gem", "cost": 400, "cat": "defense", "tier": 1, "stats": {"hp": 180}},
	"oak_plate": {"name": "Oak Plate", "cost": 350, "cat": "defense", "tier": 1, "stats": {"armor": 18}},
	"mistcloak": {"name": "Mistcloak", "cost": 350, "cat": "defense", "tier": 1, "stats": {"mr": 18}},
	"chain_vest": {"name": "Chain Vest", "cost": 900, "cat": "defense", "tier": 2, "stats": {"armor": 30, "hp": 150},
		"from": ["oak_plate", "vital_gem"]},
	"ward_cloak": {"name": "Warding Cloak", "cost": 900, "cat": "defense", "tier": 2, "stats": {"mr": 30, "hp": 150},
		"from": ["mistcloak", "vital_gem"]},
	"giant_belt": {"name": "Giant's Belt", "cost": 950, "cat": "defense", "tier": 2, "stats": {"hp": 420},
		"from": ["vital_gem", "vital_gem"]},
	"heart_mountain": {"name": "Heart of the Mountain", "cost": 2700, "cat": "defense", "tier": 3, "stats": {"hp": 800, "armor": 40},
		"from": ["giant_belt", "chain_vest"],
		"passive": {"id": "stoneheart", "name": "Stoneheart", "desc": "Regenerate 1% of your max health every second while below 50% health."}},
	"titan_aegis": {"name": "Titan's Aegis", "cost": 2600, "cat": "defense", "tier": 3, "stats": {"hp": 500, "mr": 50, "cdr": 0.1},
		"from": ["ward_cloak", "giant_belt"],
		"passive": {"id": "guardian", "name": "Guardian", "desc": "When you drop below 30% health, gain a shield of 250 + 10% max health for 4 s (40 s cooldown)."}},
	"bramble_mail": {"name": "Bramble Mail", "cost": 2300, "cat": "defense", "tier": 3, "stats": {"hp": 300, "armor": 60, "thorns": 0.25},
		"from": ["chain_vest", "oak_plate"],
		"passive": {"id": "thornskin", "name": "Thornskin", "desc": "Reflects 25% of basic attack damage you take back to the attacker as magic damage."}},
	"glacial_plate": {"name": "Glacial Plate", "cost": 2400, "cat": "defense", "tier": 3, "stats": {"hp": 300, "armor": 50, "cdr": 0.1},
		"from": ["chain_vest", "rune_ring"],
		"passive": {"id": "frostbite", "name": "Frostbite", "desc": "Enemies who hit you with basic attacks lose 25% attack speed for 2 s."}},
	"unbroken_will": {"name": "Unbroken Will", "cost": 2200, "cat": "defense", "tier": 3, "stats": {"hp": 350, "mr": 35, "ten": 0.3},
		"from": ["ward_cloak", "mistcloak"],
		"passive": {"id": "unbroken", "name": "Unbroken", "desc": "Crowd control on you (stun, root, slow, silence) lasts 30% shorter."}},
	"phoenix_plume": {"name": "Phoenix Plume", "cost": 2900, "cat": "defense", "tier": 3, "stats": {"hp": 400, "armor": 30, "mr": 30},
		"from": ["chain_vest", "ward_cloak"],
		"passive": {"id": "rebirth", "name": "Rebirth", "desc": "The first time you would die, rise from the ashes 2 s later with 40% health instead (150 s cooldown)."}},
	# ======================================================== boots (only one pair)
	"swift_boots": {"name": "Swift Boots", "cost": 300, "cat": "boots", "tier": 1, "stats": {"ms": 0.8}},
	"warrior_treads": {"name": "Warrior Treads", "cost": 800, "cat": "boots", "tier": 2, "stats": {"ms": 1.6, "armor": 20, "ten": 0.15}, "from": ["swift_boots"]},
	"arcane_slippers": {"name": "Arcane Slippers", "cost": 800, "cat": "boots", "tier": 2, "stats": {"ms": 1.6, "cdr": 0.15}, "from": ["swift_boots"]},
	"swiftstrike_greaves": {"name": "Swiftstrike Greaves", "cost": 800, "cat": "boots", "tier": 2, "stats": {"ms": 1.6, "as": 0.3}, "from": ["swift_boots"]},
	"mystic_steps": {"name": "Mystic Steps", "cost": 800, "cat": "boots", "tier": 2, "stats": {"ms": 1.6, "mr": 25, "ten": 0.3}, "from": ["swift_boots"]},
	# ======================================================== jungle (Stalkers with Smite only)
	"hunters_talon": {"name": "Hunter's Talon", "cost": 300, "cat": "jungle", "tier": 1, "stats": {"monster": 0.3, "hp_regen": 2.0},
		"note": "Only for Protectors with Smite (Stalkers). Upgrade it into an evolving jungle item."},
	"bloodfang_talon": {"name": "Bloodfang Talon", "cost": 900, "cat": "jungle", "tier": 2, "stats": {"ad": 15, "monster": 0.4, "hp_regen": 3.0},
		"from": ["hunters_talon", "iron_fang"], "stack": {"ad": 1.2}, "evolved": {"ad": 10, "ms": 0.4},
		"passive": {"id": "hunt", "name": "Hunt and Evolve", "desc": "Each monster you kill gives a stack (+1.2 AD, big monsters give 2). At 12 stacks it evolves: +10 AD and +move speed."}},
	"ironbark_talon": {"name": "Ironbark Talon", "cost": 900, "cat": "jungle", "tier": 2, "stats": {"hp": 250, "monster": 0.4, "hp_regen": 4.0},
		"from": ["hunters_talon", "vital_gem"], "stack": {"hp": 25.0}, "evolved": {"hp": 200, "armor": 20},
		"passive": {"id": "hunt", "name": "Hunt and Evolve", "desc": "Each monster you kill gives a stack (+25 health, big monsters give 2). At 12 stacks it evolves: +200 health and +20 armor."}},
	"moonfire_talon": {"name": "Moonfire Talon", "cost": 900, "cat": "jungle", "tier": 2, "stats": {"ap": 30, "monster": 0.4, "hp_regen": 3.0},
		"from": ["hunters_talon", "ember_shard"], "stack": {"ap": 3.0}, "evolved": {"ap": 25, "cdr": 0.05},
		"passive": {"id": "hunt", "name": "Hunt and Evolve", "desc": "Each monster you kill gives a stack (+3 AP, big monsters give 2). At 12 stacks it evolves: +25 AP and +5% cooldown reduction."}},
}

## HoK-style recommended build: 6 finished items per Protector (bots buy these, the quick-buy card
## follows them one component at a time). Basic boots are always picked up early.
const BUILDS := {
	"brakka": ["warrior_treads", "heart_mountain", "titan_aegis", "glacial_plate", "bramble_mail", "phoenix_plume"],
	"kaida": ["warrior_treads", "storm_blade", "warlord_axe", "heart_mountain", "crimson_reaver", "phoenix_plume"],
	"morwen": ["arcane_slippers", "grimoire", "witch_moon", "void_codex", "starweave", "soul_lantern"],
	"solis": ["arcane_slippers", "witch_moon", "frost_orb", "void_codex", "starweave", "soul_lantern"],
	"vex": ["bloodfang_talon", "warrior_treads", "storm_blade", "crimson_reaver", "doombringer", "phoenix_plume"],
	"thorne": ["bloodfang_talon", "warrior_treads", "warlord_axe", "crimson_reaver", "glacial_plate", "heart_mountain"],
	"lyra": ["swiftstrike_greaves", "viper_edge", "sunforged", "doombringer", "crimson_reaver", "phoenix_plume"],
	"grit": ["swiftstrike_greaves", "sunforged", "doombringer", "viper_edge", "crimson_reaver", "phoenix_plume"],
	# v1.4 advanced Protectors
	"rhogar": ["warrior_treads", "warlord_axe", "heart_mountain", "titan_aegis", "glacial_plate", "phoenix_plume"],
	"corsa": ["warrior_treads", "heart_mountain", "warlord_axe", "titan_aegis", "bramble_mail", "phoenix_plume"],
	"ysolde": ["warrior_treads", "storm_blade", "warlord_axe", "crimson_reaver", "heart_mountain", "phoenix_plume"],
	"veyl": ["arcane_slippers", "witch_moon", "frost_orb", "void_codex", "starweave", "soul_lantern"],
	"lirael": ["mystic_steps", "grimoire", "soul_lantern", "witch_moon", "void_codex", "starweave"],
	"kestrel": ["arcane_slippers", "void_codex", "starweave", "witch_moon", "grimoire", "phoenix_plume"],
	"selka": ["moonfire_talon", "arcane_slippers", "grimoire", "void_codex", "starweave", "soul_lantern"],
	"kaelen": ["bloodfang_talon", "warrior_treads", "storm_blade", "warlord_axe", "crimson_reaver", "heart_mountain"],
	"ryn": ["bloodfang_talon", "warrior_treads", "storm_blade", "doombringer", "crimson_reaver", "phoenix_plume"],
	"azhar": ["swiftstrike_greaves", "viper_edge", "sunforged", "doombringer", "crimson_reaver", "phoenix_plume"],
	"tamsin": ["swiftstrike_greaves", "storm_blade", "sunforged", "doombringer", "crimson_reaver", "phoenix_plume"],
	"faen": ["swiftstrike_greaves", "crimson_reaver", "sunforged", "doombringer", "viper_edge", "phoenix_plume"],
	# v1.5 flex roles
	"faen@stalker": ["bloodfang_talon", "warrior_treads", "storm_blade", "crimson_reaver", "doombringer", "phoenix_plume"],
	"corsa@stalker": ["ironbark_talon", "warrior_treads", "warlord_axe", "heart_mountain", "titan_aegis", "phoenix_plume"],
	"kaida@stalker": ["bloodfang_talon", "warrior_treads", "storm_blade", "crimson_reaver", "warlord_axe", "phoenix_plume"],
	"thorne@vanguard": ["warrior_treads", "warlord_axe", "heart_mountain", "bramble_mail", "titan_aegis", "phoenix_plume"],
	# v1.5 Iskra (Wallwing): jungle, and Mid Lane as a flex pick
	"iskra": ["bloodfang_talon", "swiftstrike_greaves", "storm_blade", "doombringer", "crimson_reaver", "phoenix_plume"],
	"iskra@arcanist": ["swiftstrike_greaves", "viper_edge", "doombringer", "storm_blade", "crimson_reaver", "phoenix_plume"],
}
## Fallback per role (for Protectors without their own build).
const ROLE_BUILDS := {
	"vanguard": ["warrior_treads", "heart_mountain", "titan_aegis", "warlord_axe", "unbroken_will", "phoenix_plume"],
	"arcanist": ["arcane_slippers", "witch_moon", "void_codex", "starweave", "frost_orb", "soul_lantern"],
	"stalker": ["bloodfang_talon", "warrior_treads", "storm_blade", "crimson_reaver", "warlord_axe", "heart_mountain"],
	"ranger": ["swiftstrike_greaves", "gale_bow", "sunforged", "viper_edge", "crimson_reaver", "phoenix_plume"],
}

static func build_for(pid: String, role: String) -> Array:
	# v1.5: a flex Protector has its own build for its other role ("pid@role")
	if BUILDS.has(pid + "@" + role):
		return BUILDS[pid + "@" + role]
	return BUILDS.get(pid, ROLE_BUILDS.get(role, []))

const STAT_NAMES := {
	"ad": "Attack Damage", "ap": "Ability Power", "hp": "Health", "mana": "Mana", "armor": "Armor", "mr": "Magic Resist",
	"as": "Attack Speed", "crit": "Crit Chance", "ms": "Move Speed", "cdr": "Cooldown Reduction", "lifesteal": "Life Steal",
	"mpen": "Magic Penetration", "apen": "Armor Penetration", "thorns": "Thorns", "onhit": "Magic Dmg on Hit", "monster": "Dmg vs Monsters",
	"hp_regen": "Health Regen/s", "mana_regen": "Mana Regen/s", "ten": "Tenacity",
}
const PERCENT_STATS := ["as", "crit", "cdr", "lifesteal", "mpen", "apen", "thorns", "monster", "ten"]

static func stat_text(k: String, v) -> String:
	if k in PERCENT_STATS:
		return "+%d%% %s" % [int(round(float(v) * 100.0)), STAT_NAMES[k]]
	if k == "ms":
		return "+%d%% %s" % [int(round(float(v) / 7.0 * 100.0)), STAT_NAMES[k]]
	return "+%s %s" % [str(snappedf(float(v), 0.1)).trim_suffix(".0"), STAT_NAMES[k]]

static func stat_lines(id: String) -> String:
	var it: Dictionary = LIST[id]
	var lines: PackedStringArray = []
	for k in it["stats"]:
		lines.append(stat_text(k, it["stats"][k]))
	if it.has("passive"):
		lines.append("Unique Passive - %s: %s" % [it["passive"]["name"], it["passive"]["desc"]])
	if it.has("note"):
		lines.append(it["note"])
	if it.has("from"):
		var names: PackedStringArray = []
		for c in it["from"]:
			names.append(LIST[c]["name"])
		lines.append("Recipe: %s (their cost is subtracted)." % " + ".join(names))
	return "\n".join(lines)

## Items that use `id` in their recipe.
static func builds_into(id: String) -> Array:
	var out: Array = []
	for k in LIST:
		if id in LIST[k].get("from", []):
			out.append(k)
	return out

static func tier(id: String) -> int:
	return int(LIST[id].get("tier", 1))

static func by_cat(cat: String) -> Array:
	var out: Array = []
	for k in LIST:
		if LIST[k]["cat"] == cat:
			out.append(k)
	return out
