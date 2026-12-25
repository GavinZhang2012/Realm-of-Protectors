class_name Unit
extends Node3D
## Base class for everything that has health: Protectors, minions, towers, cores, monsters.
## The Game node calls update(delta) on every unit each frame.

var game
var team: int = 0
var kind: String = "unit"   # hero, minion, tower, core, monster
var display_name: String = ""
var radius: float = 0.8
var bar_height: float = 2.8
var model: Node3D
var structure: bool = false

# --- stats (heroes recalculate these from level + items)
var max_hp: float = 100.0
var hp: float = 100.0
var max_mana: float = 0.0
var mana: float = 0.0
var ad: float = 10.0
var ap: float = 0.0
var armor: float = 0.0
var mr: float = 0.0
var attack_range: float = 2.0
var base_as: float = 0.7
var as_bonus: float = 0.0
var move_speed: float = 6.0
var crit: float = 0.0
var lifesteal: float = 0.0
var magic_pen: float = 0.0
var armor_pen: float = 0.0     # v1.3: physical armor penetration (items)
var hp_regen: float = 0.0
var mana_regen: float = 0.0
var thorns: float = 0.0
var on_hit_magic: float = 0.0
var ranged: bool = false
var proj_color: Color = Color(1, 0.95, 0.6)
var dmg_mult: float = 1.0
var invulnerable: bool = false
var untargetable: bool = false
var cc_immune: bool = false

# --- state
var dead: bool = false
var net_id: int = 0      # v1.6: set by game.add_unit; online commands name units by it
var target = null
var attack_cd: float = 0.0
var vel: Vector3 = Vector3.ZERO
var _last_pos: Vector3 = Vector3.ZERO
var hit_hero_t: float = -100.0         # last time this unit damaged an enemy hero
var last_hero_attacker = null
var last_hero_attacker_t: float = -100.0
var brush: int = -1                    # index of the brush this unit stands in (v0.6), -1 = none
var reveal_t: float = -100.0           # last attack / cast (reveals you in brush briefly)

# --- status effects
var stun_t: float = 0.0
var root_t: float = 0.0
var knock_t: float = 0.0       # knocked up (airborne): like a stun, tenacity does not shorten it
var knock_total: float = 0.0
var silence_t: float = 0.0     # cannot cast abilities
var taunt_t: float = 0.0       # v0.9: forced to walk to and attack `taunter`, no abilities
var taunter = null
var cc_shield_t: float = 0.0   # v0.6: short CC immunity after a long hard CC (no endless chain stuns)
var hard_cc_acc: float = 0.0
var tenacity: float = 0.0
var slows: Array = []      # [amount, time]
var shields: Array = []    # [amount, time]
var buffs: Array = []      # {name, stats, t}
var bonus: Dictionary = {}

# --- movement
var path: PackedVector3Array = PackedVector3Array()
var path_i: int = 0
var repath_t: float = 0.0
var facing: Vector3 = Vector3(0, 0, 1)
var dashing: bool = false
var dash_to: Vector3
var dash_from: Vector3
var dash_speed: float = 30.0
var dash_arc: float = 0.0
var dash_total: float = 0.0
var dash_end_cb = null
var dash_hit_cb = null
var dash_hit_radius: float = 0.0
var dash_stop_hero: bool = false
var dash_hit_set: Dictionary = {}
var anim_t: float = 0.0

# --- visuals (procedural animation)
var walk_phase: float = 0.0
var yaw_target: float = 0.0          # v1.0: models turn smoothly toward this
var yaw_init: bool = false
var idle_phase: float = randf() * 10.0
var flash_t: float = 0.0
var _base_scale := Vector3.ZERO
var _body: MeshInstance3D = null
var _body_checked: bool = false
static var _flash_mat: StandardMaterial3D

func setup(g, t: int) -> void:
	game = g
	team = t

# ------------------------------------------------------------------ queries
func flat_pos() -> Vector3:
	return Vector3(position.x, 0.0, position.z)

func dist_to(u) -> float:
	return flat_pos().distance_to(u.flat_pos())

func edge_dist(u) -> float:
	return dist_to(u) - radius - u.radius

func is_valid_target_for(t: int) -> bool:
	return is_instance_valid(self) and not dead and team != t and not untargetable

func b(stat: String) -> float:
	return float(bonus.get(stat, 0.0))

func get_ad() -> float: return ad + b("ad")
func get_ap() -> float: return ap + b("ap")
func get_armor() -> float: return armor + b("armor")
func get_mr() -> float: return mr + b("mr")
func get_range() -> float: return attack_range + b("range")
func get_lifesteal() -> float: return lifesteal + b("lifesteal")
func get_as() -> float: return clampf(base_as * (1.0 + as_bonus + b("as")), 0.2, 2.5)

func slow_amount() -> float:
	var s := 0.0
	for sl in slows:
		s = maxf(s, sl[0])
	return s

func get_ms() -> float:
	if stun_t > 0.0 or root_t > 0.0 or knock_t > 0.0:
		return 0.0
	return maxf(1.5, (move_speed + b("ms")) * (1.0 - slow_amount()))

func can_act() -> bool:
	return not dead and stun_t <= 0.0 and knock_t <= 0.0

## Immune to crowd control right now? (structures, Unstoppable buffs, post-CC immunity)
func is_cc_immune() -> bool:
	return cc_immune or cc_shield_t > 0.0 or b("unstoppable") > 0.0

func get_tenacity() -> float:
	return minf(0.6, tenacity + b("ten"))

func hard_ccd() -> bool:
	return stun_t > 0.0 or knock_t > 0.0

func shield_total() -> float:
	var s := 0.0
	for sh in shields:
		s += sh[0]
	return s

func hp_ratio() -> float:
	return hp / maxf(1.0, max_hp)

# ------------------------------------------------------------------ status
func update_status(delta: float) -> void:
	if position.distance_squared_to(_last_pos) < 100.0:
		vel = (position - _last_pos) / maxf(delta, 0.0001)
	_last_pos = position
	var was_hard := hard_ccd()
	stun_t = maxf(0.0, stun_t - delta)
	root_t = maxf(0.0, root_t - delta)
	silence_t = maxf(0.0, silence_t - delta)
	if taunt_t > 0.0:
		taunt_t = maxf(0.0, taunt_t - delta)
		if taunter == null or not is_instance_valid(taunter) or taunter.dead:
			taunt_t = 0.0
		if taunt_t <= 0.0:
			taunter = null
	cc_shield_t = maxf(0.0, cc_shield_t - delta)
	if knock_t > 0.0:
		knock_t = maxf(0.0, knock_t - delta)
		if not dashing:
			var kp := 1.0 - knock_t / maxf(0.01, knock_total)
			position.y = sin(kp * PI) * 2.2
			if knock_t <= 0.0:
				position.y = 0.0
	if was_hard:
		hard_cc_acc += delta
		if not hard_ccd():
			# a long hard CC (1.5 s+ in a row) earns a moment of CC immunity
			if hard_cc_acc >= 1.5 and kind == "hero":
				cc_shield_t = 1.0
				if game:
					game.fx.ring(flat_pos(), 1.3, Color(1, 1, 1), 0.4)
			hard_cc_acc = 0.0
	attack_cd -= delta
	for i in range(slows.size() - 1, -1, -1):
		slows[i][1] -= delta
		if slows[i][1] <= 0.0:
			slows.remove_at(i)
	for i in range(shields.size() - 1, -1, -1):
		shields[i][1] -= delta
		if shields[i][1] <= 0.0 or shields[i][0] <= 0.0:
			shields.remove_at(i)
	var changed := false
	for i in range(buffs.size() - 1, -1, -1):
		buffs[i]["t"] -= delta
		if buffs[i]["t"] <= 0.0:
			buffs.remove_at(i)
			changed = true
	if changed:
		_rebuild_bonus()
	if hp < max_hp and hp_regen > 0.0:
		hp = minf(max_hp, hp + hp_regen * delta)
	if mana < max_mana:
		mana = minf(max_mana, mana + (mana_regen + b("mana_regen")) * delta)
	if model and anim_t > 0.0:
		anim_t -= delta
	_animate(delta)

## Cheap procedural animation: bob + waddle + lean while walking, breathing while idle,
## and a quick white flash when hit.
func _animate(delta: float) -> void:
	if model == null or structure or not visible:
		return
	if not _body_checked:
		_body_checked = true
		_body = model.get_node_or_null("Body")
		_base_scale = model.scale
	var spd := Vector2(vel.x, vel.z).length()
	var k := minf(1.0, delta * 12.0)
	# v1.0: turn smoothly (about 0.1 s for a half turn) instead of snapping
	model.rotation.y = lerp_angle(model.rotation.y, yaw_target, minf(1.0, delta * 20.0))
	if spd > 0.8 and not dashing:
		walk_phase += delta * clampf(spd, 3.0, 12.0) * 1.7
		var s := sin(walk_phase)
		model.position.y = absf(s) * 0.16 * _base_scale.y
		model.rotation.z = s * 0.07
		model.rotation.x = lerpf(model.rotation.x, 0.11, k)
		model.scale = _base_scale
	else:
		idle_phase += delta
		model.position.y = lerpf(model.position.y, 0.0, k)
		model.rotation.z = lerpf(model.rotation.z, 0.0, k)
		model.rotation.x = lerpf(model.rotation.x, 0.0, k)
		var br := 1.0 + sin(idle_phase * 2.4) * 0.022
		model.scale = Vector3(_base_scale.x * (2.0 - br), _base_scale.y * br, _base_scale.z * (2.0 - br))
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0 and _body != null:
			_body.material_overlay = null

func hit_flash() -> void:
	if _body == null or Global.quality == 0:
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_mat.albedo_color = Color(1, 0.95, 0.9, 0.55)
	_body.material_overlay = _flash_mat
	flash_t = 0.08

func add_buff(bname: String, stats: Dictionary, dur: float) -> void:
	for bf in buffs:
		if bf["name"] == bname:
			bf["t"] = dur
			bf["stats"] = stats
			_rebuild_bonus()
			return
	buffs.append({"name": bname, "stats": stats, "t": dur})
	_rebuild_bonus()

func has_buff(bname: String) -> bool:
	for bf in buffs:
		if bf["name"] == bname:
			return true
	return false

func _rebuild_bonus() -> void:
	bonus = {}
	for bf in buffs:
		for k in bf["stats"]:
			bonus[k] = float(bonus.get(k, 0.0)) + float(bf["stats"][k])

func apply_stun(t: float) -> void:
	if is_cc_immune() or dead:
		return
	stun_t = maxf(stun_t, t * (1.0 - get_tenacity()))
	_on_cc()

func apply_root(t: float) -> void:
	if is_cc_immune() or dead:
		return
	root_t = maxf(root_t, t * (1.0 - get_tenacity()))
	_on_cc()

func apply_slow(amount: float, t: float) -> void:
	if is_cc_immune() or dead:
		return
	slows.append([amount, t * (1.0 - get_tenacity())])

## Knock-up: thrown into the air, cannot move, attack or cast. Tenacity does not reduce it.
func apply_knockup(t: float) -> void:
	if is_cc_immune() or dead or structure:
		return
	knock_t = maxf(knock_t, t)
	knock_total = knock_t
	_on_cc()

## Damage-taken multiplier (Hero overrides it with its role curve).
func defense_mult() -> float:
	return 1.0

## Taunt: must walk to and attack the taunter, and cannot cast abilities.
func apply_taunt(src, t: float) -> void:
	if is_cc_immune() or dead or structure or src == null:
		return
	taunt_t = maxf(taunt_t, t * (1.0 - get_tenacity()))
	taunter = src
	target = src
	_on_cc()

## Silence: can still move and attack, but not cast abilities.
func apply_silence(t: float) -> void:
	if is_cc_immune() or dead:
		return
	silence_t = maxf(silence_t, t * (1.0 - get_tenacity()))
	_on_cc()

## Removes slows and roots (and optionally stuns/silences).
func cleanse(hard := false) -> void:
	slows.clear()
	root_t = 0.0
	if hard:
		stun_t = 0.0
		silence_t = 0.0

func add_shield(amount: float, t: float) -> void:
	shields.append([amount, t])

func heal(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)

func _on_cc() -> void:
	pass

# ------------------------------------------------------------------ damage
## Returns damage actually dealt to health + shield.
const FORTIFIED_MULT := 0.3

## v1.5: overridden by structures (are minions of `team` close enough to siege this?).
func has_minion_cover(_team: int) -> bool:
	return true

func _fortified_fx() -> void:
	pass

func take_damage(amount: float, dtype: String, source, show_number := true) -> float:
	if dead or invulnerable or amount <= 0.0:
		return 0.0
	var dmg := amount
	if source != null and is_instance_valid(source) and source is Unit:
		dmg *= maxf(0.0, 1.0 + source.b("dmg_out"))   # v1.5 Frostbite: the chilled attacker deals less
	if dtype == "phys":
		# v1.3: armor penetration (Doombringer) and Rend shred (Warlord's Axe)
		var apen := 0.0
		if source != null and is_instance_valid(source):
			apen = source.armor_pen
		dmg *= 100.0 / (100.0 + maxf(0.0, get_armor() * (1.0 - apen) * (1.0 - armor_shred())))
	elif dtype == "magic":
		var pen := 0.0
		if source != null and is_instance_valid(source):
			pen = source.magic_pen
		dmg *= 100.0 / (100.0 + maxf(0.0, get_mr() * (1.0 - pen)))
	# towers and cores crumble as the match goes on (+32% damage taken per minute after 2:00)
	if structure:
		dmg *= 1.0 + maxf(0.0, game.time / 60.0 - 2.0) * 0.32
		if source != null and is_instance_valid(source) and source.kind == "minion":
			dmg *= 1.5
		# v1.5 Fortified: without the attacker's minions nearby, Protectors deal 70% less to structures
		if source != null and is_instance_valid(source) and source.kind == "hero" and not has_minion_cover(source.team):
			dmg *= FORTIFIED_MULT
			_fortified_fx()
	# v0.7: Protector passives that boost outgoing damage (e.g. Vex: Predator)
	if source != null and is_instance_valid(source) and source.kind == "hero":
		dmg *= source.passive_mult(self)
	# v0.9 role curve on the receiving side (Vanguards shrug off damage, late Rangers are fragile)
	# v1.5.2: but not against towers - a Vanguard's role toughness doesn't help under a tower
	if kind == "hero" and source != null and not (is_instance_valid(source) and source.structure):
		dmg *= defense_mult()
	# v0.6: minions hit Protectors softer and fall faster to them (towers unchanged)
	if source != null and is_instance_valid(source):
		if source.kind == "minion" and kind == "hero":
			dmg *= 0.45
		elif source.kind == "hero" and kind == "minion":
			dmg *= 1.35
	# tenacity-style damage reduction from buffs (e.g. Unstoppable ults)
	if b("dr") > 0.0:
		dmg *= 1.0 - minf(0.6, b("dr"))
	# underdog bonus: lower-level Protectors hit higher-level ones harder (+6% per level, max +25%)
	if kind == "hero" and source != null and is_instance_valid(source) and source.kind == "hero" and source.level < self.get("level"):
		dmg *= 1.0 + minf(0.25, 0.06 * (int(self.get("level")) - source.level))
	# v0.6 Vanguard passive "Bulwark": 10% less damage from Protectors, and a Stalker needs a
	# real lead (2+ levels or 600+ more gold) to bully a Vanguard (another 18% less otherwise).
	if kind == "hero" and self.get("role") == "vanguard" and source != null and is_instance_valid(source) and source.kind == "hero":
		dmg *= 0.9
		if source.role == "stalker" and source.level < int(self.get("level")) + 2 and source.total_gold < float(self.get("total_gold")) + 600.0:
			dmg *= 0.82
	var total := dmg
	# shields soak first
	for sh in shields:
		if dmg <= 0.0:
			break
		var soak := minf(sh[0], dmg)
		sh[0] -= soak
		dmg -= soak
	hp -= dmg
	if source != null and is_instance_valid(source):
		if source.kind == "hero" and kind == "hero":
			source.hit_hero_t = game.time
		if source.kind == "hero":
			last_hero_attacker = source
			last_hero_attacker_t = game.time
	# v1.0 match stats (bot-match balance reports)
	if source != null and is_instance_valid(source) and source.kind == "hero" and source.team != team:
		if kind == "hero":
			source.st_hero += total
		elif structure:
			source.st_struct += total
	if kind == "hero":
		set("st_taken", float(get("st_taken")) + total)
	if game and game.practice != null:
		game.practice.on_damage(self, source, total)
	if show_number and game:
		game.on_damage_number(self, source, total, dtype)
	if total >= 1.0 and not structure:
		hit_flash()
	_on_damaged(source, total)
	if hp <= 0.0:
		hp = 0.0
		die(source)
	return total

func _on_damaged(source, amount: float) -> void:
	pass

func die(killer) -> void:
	if dead:
		return
	dead = true
	target = null
	game.on_unit_killed(self, killer)

# ------------------------------------------------------------------ attacking
## Handles the current target; returns true when in range (the unit should stand still).
func attack_tick() -> bool:
	if target == null or not is_instance_valid(target) or target.dead or target.untargetable:
		target = null
		return false
	if edge_dist(target) <= get_range():
		face(target.flat_pos() - flat_pos())
		if attack_cd <= 0.0:
			attack_cd = 1.0 / get_as()
			perform_attack(target)
		return true
	return false

func perform_attack(t) -> void:
	anim_t = 0.25
	reveal_t = game.time
	if model and not structure:
		var tw := create_tween().set_parallel(true)
		var fwd := facing * 0.5
		tw.tween_property(model, "position:x", fwd.x, 0.08).set_ease(Tween.EASE_OUT)
		tw.tween_property(model, "position:z", fwd.z, 0.08).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(model, "position:x", 0.0, 0.16)
		tw.tween_property(model, "position:z", 0.0, 0.16)
	_attack_sfx()
	if ranged:
		game.spawn_homing(self, t, proj_color)
	else:
		if kind == "hero" or kind == "monster":
			var big: float = radius * 1.1 + 0.6
			game.fx.swoosh(flat_pos() + Vector3(0, 1.2, 0), facing, big, proj_color.lightened(0.3) if kind == "hero" else Color(1, 0.9, 0.8), 140.0, 0.2)
		deliver_attack(t)

## Sound of this unit starting an attack (bow, gun, spell, sword swing...).
func _attack_sfx() -> void:
	var pos := flat_pos()
	match kind:
		"hero":
			var pid: String = str(self.get("pid"))
			if Global.sfx and Global.sfx.has_hero(pid):
				Global.sfx.play("atk_" + pid, pos, -3.0, 0.08)
				return
			var st: String = self.get("pdata")["style"]
			match st:
				"archer": Global.sound("arrow", pos, -3.0)
				"gunner": Global.sound("gun", pos, -5.0)
				"witch", "mage": Global.sound("magic", pos, -5.0)
				_: Global.sound("swing", pos, -2.0)
		"tower":
			Global.sound("tower", pos, -3.0)
		"minion":
			match str(self.get("mtype")):
				"caster": Global.sound("zap", pos, -14.0, 0.1, 90)
				"cannon": Global.sound("gun", pos, -12.0, 0.1, 120)
				_: Global.sound("swing", pos, -14.0, 0.12, 90)
		"monster":
			Global.sound("swing", pos, -6.0, 0.15)

func attack_bonus(t) -> float:
	return 0.0

func deliver_attack(t) -> void:
	if t == null or not is_instance_valid(t) or t.dead:
		return
	var dmg := get_ad()
	var is_crit: bool = game.rng.randf() < crit
	if is_crit:
		dmg *= crit_mult()
	dmg += attack_bonus(t)
	dmg *= dmg_mult * game.team_mult(team)
	var dealt: float = t.take_damage(dmg, "phys", self)
	if kind == "hero" or kind == "monster" or t.kind == "hero":
		Global.sound("hit_heavy" if is_crit else "hit", t.flat_pos(), -4.0 if kind == "hero" else -9.0, 0.12, 60)
	if is_crit:
		game.fx.impact(t.flat_pos() + Vector3(0, 1.2, 0), Color(1, 0.75, 0.3), 1.0)
	if on_hit_magic > 0.0 and not t.dead:
		t.take_damage(on_hit_magic * dmg_mult, "magic", self, false)
	if get_lifesteal() > 0.0:
		heal(dealt * get_lifesteal())
	if t.thorns > 0.0 and not dead and is_instance_valid(t):
		take_damage(dealt * t.thorns, "magic", t, false)
	_on_attack_landed(t, dealt, is_crit)
	if is_instance_valid(t) and not t.dead:
		t._on_attacked_by(self)

func _on_attack_landed(t, dealt: float, is_crit: bool) -> void:
	pass

## v1.3: called on the target of a basic attack (item passives like Frostbite).
func _on_attacked_by(attacker) -> void:
	pass

func crit_mult() -> float:
	return 1.75

## Armor stripped by Rend stacks (0..0.3).
func armor_shred() -> float:
	if not has_meta("shred"):
		return 0.0
	var s: Array = get_meta("shred")
	if game == null or game.time > float(s[1]):
		return 0.0
	return 0.06 * int(s[0])

# ------------------------------------------------------------------ movement
func face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		facing = dir.normalized()
		yaw_target = atan2(facing.x, facing.z)
		if model and (structure or not yaw_init or not visible):
			model.rotation.y = yaw_target
			yaw_init = true

func set_destination(dest: Vector3) -> void:
	path = game.nav.find_path(flat_pos(), Vector3(dest.x, 0, dest.z))
	path_i = 0

func clear_path() -> void:
	path = PackedVector3Array()
	path_i = 0

func has_path() -> bool:
	return path_i < path.size()

## Follows the current path; returns true while still moving.
func step_path(delta: float) -> bool:
	if path_i >= path.size():
		return false
	var ms := get_ms()
	if ms <= 0.0:
		return true
	var goal: Vector3 = path[path_i]
	var to := goal - flat_pos()
	to.y = 0.0
	var d := to.length()
	var step := ms * delta
	if d <= step:
		position.x = goal.x
		position.z = goal.z
		path_i += 1
		return path_i < path.size()
	move_dir(to / d, step)
	return true

func move_dir(dir: Vector3, step: float) -> void:
	var cur := flat_pos()
	var np := cur + dir * step
	if game.nav.is_solid(np) and not game.nav.is_solid(cur):
		var nx := cur + Vector3(dir.x * step, 0, 0)
		var nz := cur + Vector3(0, 0, dir.z * step)
		if not game.nav.is_solid(nx):
			np = nx
		elif not game.nav.is_solid(nz):
			np = nz
		else:
			return
	position.x = np.x
	position.z = np.z
	face(dir)

## Straight-line move toward a point (lanes have no walls).
func move_toward_point(p: Vector3, delta: float) -> void:
	var to := p - flat_pos()
	to.y = 0.0
	var d := to.length()
	if d < 0.05:
		return
	move_dir(to / d, minf(d, get_ms() * delta))

## Path-finding chase of another unit.
func chase(u, delta: float) -> void:
	repath_t -= delta
	if repath_t <= 0.0 or not has_path():
		repath_t = 0.3
		set_destination(u.flat_pos())
	step_path(delta)

func teleport(p: Vector3) -> void:
	position = Vector3(p.x, 0, p.z)
	_last_pos = position
	clear_path()

func start_dash(dest: Vector3, speed: float, arc: float, hit_cb, hit_radius: float, stop_hero: bool, end_cb) -> void:
	dashing = true
	dash_from = flat_pos()
	dash_to = Vector3(dest.x, 0, dest.z)
	dash_speed = speed
	dash_arc = arc
	dash_hit_cb = hit_cb
	dash_hit_radius = hit_radius
	dash_stop_hero = stop_hero
	dash_end_cb = end_cb
	dash_hit_set = {}
	dash_total = maxf(0.01, dash_from.distance_to(dash_to))
	face(dash_to - dash_from)
	clear_path()

func dash_tick(delta: float) -> void:
	var cur := flat_pos()
	var to := dash_to - cur
	to.y = 0.0
	var step := dash_speed * delta
	var finished := false
	if to.length() <= step:
		position.x = dash_to.x
		position.z = dash_to.z
		finished = true
	else:
		var np := cur + to.normalized() * step
		position.x = np.x
		position.z = np.z
	if dash_arc > 0.0:
		var prog := clampf(dash_from.distance_to(flat_pos()) / dash_total, 0.0, 1.0)
		position.y = sin(prog * PI) * dash_arc
	if dash_hit_cb != null:
		for u in game.enemies_in_radius(flat_pos(), dash_hit_radius, team):
			if dash_hit_set.has(u):
				continue
			dash_hit_set[u] = true
			dash_hit_cb.call(u)
			if dash_stop_hero and u.kind == "hero":
				finished = true
				break
	if finished:
		end_dash()

func end_dash() -> void:
	dashing = false
	position.y = 0.0
	var cb = dash_end_cb
	dash_end_cb = null
	dash_hit_cb = null
	if game.nav.is_solid(flat_pos()):
		var p: Vector3 = game.nav.nearest_free(flat_pos())
		position.x = p.x
		position.z = p.z
	if cb != null:
		cb.call()

func update(delta: float) -> void:
	update_status(delta)
