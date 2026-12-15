class_name Loadout
## v1.5: loadouts - chosen before the match on the setup screen (no arcanas).
## For every Protector and role you pick your 2 battle spells and your 6-item build. The build is
## what the quick-buy card (5), auto-buy and the shop's "build" row follow.
## Saved in Global.loadouts ("pid@role" -> {"spells": [a, b], "build": [ids]}) with your profile.
## Bots always use the recommended loadout.

## Battle spells in the order the loadout screen shows them (their data is Hero.SPELLS).
const SPELL_ORDER := ["flash", "heal", "barrier", "purify", "sprint", "scorch", "frostbite", "smite", "teleport"]

static func key(pid: String, role: String) -> String:
	return pid + "@" + role

static func default_spells(role: String) -> Array:
	match role:
		"stalker":
			return ["flash", "smite"]
		"vanguard":
			return ["flash", "teleport"]
	return ["flash", "heal"]

## "" when this role may take the spell, otherwise why not.
static func spell_block_reason(sp: String, role: String) -> String:
	if sp == "teleport" and role != "vanguard":
		return "Vanguards only"
	if sp == "smite" and role != "stalker":
		return "Stalkers only"
	return ""

## Stalkers always carry Smite (the jungle needs it): it stays in their second slot.
static func locked_slot(role: String) -> int:
	return 1 if role == "stalker" else -1

static func _saved(pid: String, role: String) -> Dictionary:
	return Global.loadouts.get(key(pid, role), {})

## The 2 battle spells for this Protector and role (checked, so an old save can never break a match).
static func spells_for(pid: String, role: String) -> Array:
	var s: Array = _saved(pid, role).get("spells", [])
	if s.size() != 2 or s[0] == s[1]:
		return default_spells(role)
	for sp in s:
		if not Hero.SPELLS.has(sp) or spell_block_reason(sp, role) != "":
			return default_spells(role)
	if role == "stalker" and s[1] != "smite":
		return default_spells(role)
	return s.duplicate()

## Finished items only, at most one pair of boots and one jungle item (only with Smite), no copies.
static func build_problem(b: Array, spells: Array) -> String:
	var boots := 0
	var jungle := 0
	for i in b.size():
		var id: String = b[i]
		if not Items.LIST.has(id):
			return "unknown item"
		if b.find(id) != i:
			return "%s is in the build twice" % Items.LIST[id]["name"]
		var cat: String = Items.LIST[id]["cat"]
		boots += 1 if cat == "boots" else 0
		jungle += 1 if cat == "jungle" else 0
	if b.size() > Items.MAX_SLOTS:
		return "a build has at most %d items" % Items.MAX_SLOTS
	if boots > 1:
		return "only one pair of boots"
	if jungle > 1:
		return "only one jungle item"
	if jungle > 0 and not "smite" in spells:
		return "jungle items need Smite"
	return ""

## The custom build if you made one, otherwise the recommended one. Never empty.
static func build_for(pid: String, role: String) -> Array:
	var b: Array = _saved(pid, role).get("build", [])
	if b.is_empty() or build_problem(b, spells_for(pid, role)) != "":
		return Items.build_for(pid, role)
	return b.duplicate()

static func has_custom_build(pid: String, role: String) -> bool:
	return not (_saved(pid, role).get("build", []) as Array).is_empty() and build_for(pid, role) != Items.build_for(pid, role)

static func set_loadout(pid: String, role: String, spells: Array, build: Array) -> void:
	var entry := {"spells": spells.duplicate()}
	if build != Items.build_for(pid, role):
		entry["build"] = build.duplicate()
	if spells == default_spells(role) and not entry.has("build"):
		Global.loadouts.erase(key(pid, role))
	else:
		Global.loadouts[key(pid, role)] = entry
	Global.save_profile()

## Items you can put in a build: everything that does not upgrade into something else.
static func finished_items(cat: String) -> Array:
	var out: Array = []
	for id in Items.by_cat(cat):
		if Items.builds_into(id).is_empty() and Items.tier(id) >= 2:
			out.append(id)
	out.sort_custom(func(a, b): return int(Items.LIST[a]["cost"]) < int(Items.LIST[b]["cost"]))
	return out
