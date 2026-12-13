class_name CameraRig
extends Node3D
## Angled MOBA camera. Locked to your Protector by default (Y toggles, Space re-centres).

var cam: Camera3D
var focus: Vector3 = Vector3.ZERO
var follow = null
var locked: bool = true
var zoom: float = 1.0
var hold_center: bool = false
var peek = null   # Vector3 while the minimap is being held, else null
const OFFSET := Vector3(0, 38, 23)
const EDGE := 12.0
const PAN_SPEED := 70.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.5
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_apply()

func snap_to(p: Vector3) -> void:
	focus = Vector3(p.x, 0, p.z)
	_apply()

var shake_t: float = 0.0
var shake_amp: float = 0.0

func shake(amount: float, dur := 0.4) -> void:
	shake_amp = maxf(shake_amp, amount)
	shake_t = maxf(shake_t, dur)

func _apply() -> void:
	var off := Vector3.ZERO
	if shake_t > 0.0:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amp * minf(1.0, shake_t * 3.0)
	cam.position = focus + OFFSET * zoom + off
	cam.look_at(focus + off * 0.5, Vector3.UP)

func _process(delta: float) -> void:
	var rd := delta / maxf(0.01, Engine.time_scale)   # pan at real-time speed
	if shake_t > 0.0:
		shake_t -= rd
		if shake_t <= 0.0:
			shake_amp = 0.0
	if peek != null:
		# minimap peek: look at that spot only while the mouse button is held
		focus = peek
	elif follow != null and is_instance_valid(follow) and not follow.dead and (locked or hold_center):
		focus = focus.lerp(follow.flat_pos(), minf(1.0, rd * 12.0))
	elif not locked and DisplayServer.window_is_focused():
		var vp := get_viewport()
		var m := vp.get_mouse_position()
		var size := vp.get_visible_rect().size
		var pan := Vector3.ZERO
		if m.x < EDGE: pan.x -= 1
		if m.x > size.x - EDGE: pan.x += 1
		if m.y < EDGE: pan.z -= 1
		if m.y > size.y - EDGE: pan.z += 1
		if Input.is_key_pressed(KEY_LEFT): pan.x -= 1
		if Input.is_key_pressed(KEY_RIGHT): pan.x += 1
		if Input.is_key_pressed(KEY_UP): pan.z -= 1
		if Input.is_key_pressed(KEY_DOWN): pan.z += 1
		focus += pan * PAN_SPEED * zoom * rd
	focus.x = clampf(focus.x, -MapData.MAP_LIMIT, MapData.MAP_LIMIT)
	focus.z = clampf(focus.z, -MapData.MAP_LIMIT + 4.0, MapData.MAP_LIMIT + 8.0)
	_apply()

## Point on the ground under a screen position.
func ground_at(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return focus
	var t := -o.y / d.y
	var p := o + d * t
	return Vector3(p.x, 0, p.z)
