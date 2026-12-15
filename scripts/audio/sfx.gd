class_name Sfx
extends Node
## Sound effects, synthesized in code when the game starts (no audio files needed).
## Usage: Global.sfx.play("hit", world_pos)   (world_pos optional: quieter the further from the camera)

const RATE := 22050
const VOICES := 24
const HEAR_DIST := 52.0

var streams: Dictionary = {}
var players: Array = []
var last_play: Dictionary = {}     # name -> msec
var volume: float = 0.8            # 0..1 master volume for effects
var muted := false
var listener = null                # anything with a `focus` Vector3 (the CameraRig)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	var t0 := Time.get_ticks_msec()
	_build_all()
	if Global.autotest:
		print("[sfx] %d sounds synthesized in %d ms" % [streams.size(), Time.get_ticks_msec() - t0])

## Play a sound. `pos` (Vector3) makes it quieter with distance from the camera.
func play(name: String, pos = null, vol_db := 0.0, pitch_var := 0.07, min_gap_ms := 45) -> void:
	if muted or volume <= 0.001 or not streams.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(name, -100000)) < min_gap_ms:
		return
	var db := vol_db + linear_to_db(volume)
	if pos != null and listener != null and is_instance_valid(listener):
		var f: Vector3 = listener.focus
		var d := Vector2(pos.x - f.x, pos.z - f.z).length()
		if d > HEAR_DIST:
			return
		db -= maxf(0.0, d - 14.0) * 0.45
	last_play[name] = now
	var p: AudioStreamPlayer = null
	for q in players:
		if not q.playing:
			p = q
			break
	if p == null:
		return     # too many sounds at once: skip rather than cut one off
	p.stream = streams[name]
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

# ================================================================== synthesis helpers
func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b

## Adds a tone that glides from f0 to f1. wave: 0 sine, 1 square, 2 saw, 3 triangle.
## Envelope: linear attack, then exponential decay (`decay` = how fast, bigger = shorter).
func _tone(b: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, vol: float, wave := 0, atk := 0.005, decay := 6.0, vib := 0.0) -> void:
	var s0 := int(start * RATE)
	var n := mini(int(dur * RATE), b.size() - s0)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := float(i) / n
		var f := f0 * pow(f1 / f0, k)
		if vib > 0.0:
			f *= 1.0 + sin(t * 38.0) * vib
		ph += f / RATE
		var x := ph - floorf(ph)
		var v: float
		match wave:
			0: v = sin(x * TAU)
			1: v = 1.0 if x < 0.5 else -1.0
			2: v = x * 2.0 - 1.0
			_: v = 1.0 - 4.0 * absf(x - 0.5)
		var env := minf(1.0, t / atk) * exp(-k * decay)
		b[s0 + i] += v * vol * env * (1.0 - k * 0.15)

## Adds filtered noise. Cutoff glides from c0 to c1 Hz (low-pass); hp > 0 removes rumble below it.
func _noise(b: PackedFloat32Array, start: float, dur: float, vol: float, c0: float, c1: float, atk := 0.003, decay := 6.0, hp := 0.0) -> void:
	var s0 := int(start * RATE)
	var n := mini(int(dur * RATE), b.size() - s0)
	var lp := 0.0
	var lp2 := 0.0
	var hpf := 1.0 - exp(-TAU * hp / RATE) if hp > 0.0 else 0.0
	for i in n:
		var t := float(i) / RATE
		var k := float(i) / n
		var c := c0 * pow(c1 / c0, k)
		var a := 1.0 - exp(-TAU * c / RATE)
		lp += (randf() * 2.0 - 1.0 - lp) * a
		var v := lp
		if hp > 0.0:
			lp2 += (lp - lp2) * hpf
			v = lp - lp2
		var env := minf(1.0, t / atk) * exp(-k * decay)
		b[s0 + i] += v * vol * env * 2.5

## Bell / chime: sine plus a few inharmonic partials.
func _bell(b: PackedFloat32Array, start: float, dur: float, f: float, vol: float, decay := 5.0) -> void:
	_tone(b, start, dur, f, f, vol, 0, 0.002, decay)
	_tone(b, start, dur * 0.7, f * 2.01, f * 2.01, vol * 0.35, 0, 0.002, decay * 1.4)
	_tone(b, start, dur * 0.4, f * 3.98, f * 3.98, vol * 0.15, 0, 0.002, decay * 2.0)

func _finish(name: String, b: PackedFloat32Array, gain := 1.0) -> void:
	var peak := 0.0001
	for v in b:
		peak = maxf(peak, absf(v))
	var g := gain * 0.9 / peak
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	var fade := mini(200, b.size())
	for i in b.size():
		var v := b[i] * g
		if i >= b.size() - fade:
			v *= float(b.size() - i) / fade
		v = tanh(v * 1.2)                       # soft clip
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	streams[name] = s

# ================================================================== the sound list
func _build_all() -> void:
	var b: PackedFloat32Array
	_build_announcer()
	# --- combat
	b = _buf(0.16)                                       # melee swing whoosh
	_noise(b, 0, 0.16, 0.6, 3500, 700, 0.03, 4.0, 400)
	_finish("swing", b, 0.55)
	b = _buf(0.14)                                       # melee impact
	_tone(b, 0, 0.12, 170, 60, 0.9, 0, 0.002, 7.0)
	_noise(b, 0, 0.07, 0.6, 2500, 600, 0.001, 8.0)
	_finish("hit", b, 0.7)
	b = _buf(0.22)                                       # heavy impact
	_tone(b, 0, 0.2, 120, 40, 1.0, 0, 0.002, 6.0)
	_noise(b, 0, 0.14, 0.8, 1800, 300, 0.001, 6.0)
	_tone(b, 0, 0.05, 900, 500, 0.2, 1, 0.001, 10.0)
	_finish("hit_heavy", b, 0.8)
	b = _buf(0.2)                                        # bow twang + arrow whoosh
	_tone(b, 0, 0.12, 330, 300, 0.5, 3, 0.001, 7.0)
	_noise(b, 0.02, 0.18, 0.4, 6000, 1500, 0.02, 5.0, 1200)
	_finish("arrow", b, 0.55)
	b = _buf(0.32)                                       # gunshot
	_noise(b, 0, 0.05, 1.0, 8000, 3000, 0.0005, 6.0)
	_noise(b, 0, 0.3, 0.7, 1200, 150, 0.001, 7.0)
	_tone(b, 0, 0.18, 140, 45, 0.8, 0, 0.001, 6.0)
	_finish("gun", b, 0.65)
	b = _buf(0.26)                                       # magic bolt
	_tone(b, 0, 0.24, 700, 1400, 0.5, 0, 0.01, 4.0, 0.03)
	_tone(b, 0, 0.24, 1050, 2100, 0.25, 3, 0.01, 5.0)
	_noise(b, 0, 0.22, 0.2, 9000, 5000, 0.01, 5.0, 3000)
	_finish("magic", b, 0.5)
	b = _buf(0.16)                                       # caster minion / tower zap
	_tone(b, 0, 0.15, 520, 160, 0.6, 1, 0.002, 5.0)
	_noise(b, 0, 0.1, 0.2, 5000, 1000, 0.001, 6.0, 800)
	_finish("zap", b, 0.4)
	b = _buf(0.38)                                       # tower bolt (deeper)
	_tone(b, 0, 0.36, 260, 90, 0.7, 2, 0.003, 4.0)
	_tone(b, 0, 0.3, 780, 300, 0.25, 0, 0.003, 5.0)
	_noise(b, 0, 0.2, 0.3, 4000, 600, 0.001, 5.0)
	_finish("tower", b, 0.6)
	b = _buf(0.7)                                        # explosion
	_noise(b, 0, 0.7, 1.0, 2400, 120, 0.002, 4.5)
	_tone(b, 0, 0.5, 90, 32, 0.9, 0, 0.003, 4.0)
	_finish("explode", b, 0.85)
	b = _buf(0.22)                                       # sharp blade slash
	_noise(b, 0, 0.2, 0.7, 9000, 2000, 0.01, 6.0, 1500)
	_tone(b, 0.02, 0.18, 2400, 2100, 0.15, 0, 0.002, 7.0)
	_tone(b, 0.02, 0.1, 160, 70, 0.6, 0, 0.002, 7.0)
	_finish("slash", b, 0.65)
	# --- ability casts
	b = _buf(0.3)                                        # generic cast swell
	_tone(b, 0, 0.3, 300, 900, 0.4, 3, 0.05, 3.0)
	_noise(b, 0, 0.3, 0.25, 3000, 8000, 0.08, 3.5, 2000)
	_finish("cast", b, 0.5)
	b = _buf(0.3)                                        # dash whoosh
	_noise(b, 0, 0.3, 0.8, 900, 4500, 0.05, 3.0, 300)
	_noise(b, 0.12, 0.18, 0.5, 4000, 800, 0.01, 4.0, 300)
	_finish("dash", b, 0.55)
	b = _buf(0.4)                                        # blink shimmer
	_tone(b, 0, 0.35, 1600, 400, 0.4, 0, 0.003, 4.0)
	_tone(b, 0.03, 0.35, 2400, 600, 0.25, 0, 0.003, 4.0)
	_noise(b, 0, 0.3, 0.25, 10000, 4000, 0.003, 4.0, 4000)
	_finish("blink", b, 0.5)
	b = _buf(0.6)                                        # shield hum
	for f in [392.0, 523.0, 659.0]:
		_tone(b, 0, 0.6, f, f * 1.01, 0.3, 3, 0.06, 3.5, 0.01)
	_bell(b, 0, 0.5, 1568, 0.15)
	_finish("shield", b, 0.45)
	b = _buf(0.5)                                        # buff / power up
	var notes := [330.0, 440.0, 554.0, 660.0]
	for i in notes.size():
		_tone(b, i * 0.06, 0.3, notes[i], notes[i], 0.3, 1, 0.005, 5.0)
	_noise(b, 0, 0.45, 0.15, 3000, 9000, 0.1, 3.0, 2000)
	_finish("buff", b, 0.4)
	b = _buf(0.75)                                       # ground slam / quake
	_noise(b, 0, 0.75, 1.0, 600, 60, 0.003, 3.5)
	_tone(b, 0, 0.6, 70, 30, 1.0, 0, 0.003, 3.5)
	_noise(b, 0.02, 0.2, 0.4, 3000, 800, 0.002, 6.0, 500)
	_finish("quake", b, 0.9)
	b = _buf(0.7)                                        # beast roar / battle cry
	_tone(b, 0, 0.65, 150, 95, 0.7, 2, 0.06, 2.5, 0.06)
	_tone(b, 0, 0.65, 225, 140, 0.35, 2, 0.06, 2.5, 0.05)
	_noise(b, 0, 0.6, 0.5, 1500, 500, 0.06, 2.5, 200)
	_finish("roar", b, 0.7)
	b = _buf(0.9)                                        # fire storm crackle
	_noise(b, 0, 0.9, 0.8, 1800, 700, 0.05, 2.0, 200)
	for i in 14:
		_noise(b, randf() * 0.8, 0.03, 0.8, 7000, 3000, 0.001, 8.0, 1500)
	_finish("fire", b, 0.6)
	b = _buf(0.5)                                        # falling star / meteor
	_tone(b, 0, 0.5, 2200, 500, 0.4, 0, 0.01, 1.5)
	_noise(b, 0, 0.5, 0.4, 2000, 7000, 0.1, 1.0, 1000)
	_finish("meteor", b, 0.5)
	b = _buf(0.35)                                       # roots / thorns erupting
	_noise(b, 0, 0.3, 0.8, 800, 2500, 0.004, 5.0, 150)
	for i in 5:
		_tone(b, i * 0.04, 0.08, 300 + i * 40, 120, 0.25, 2, 0.001, 8.0)
	_finish("roots", b, 0.6)
	# --- progression / UI
	b = _buf(0.9)                                        # level up chime
	var lv := [523.0, 659.0, 784.0, 1047.0]
	for i in lv.size():
		_bell(b, i * 0.08, 0.6, lv[i], 0.4, 4.0)
	_noise(b, 0.25, 0.6, 0.12, 6000, 12000, 0.2, 3.0, 4000)
	_finish("levelup", b, 0.6)
	b = _buf(0.4)                                        # buy / coins
	_bell(b, 0, 0.3, 1319, 0.5, 6.0)
	_bell(b, 0.07, 0.33, 1760, 0.5, 6.0)
	_bell(b, 0.13, 0.25, 2093, 0.3, 7.0)
	_finish("coin", b, 0.5)
	b = _buf(0.55)                                       # a Protector dies
	_tone(b, 0, 0.55, 440, 110, 0.5, 2, 0.003, 2.5)
	_tone(b, 0, 0.55, 330, 82, 0.3, 1, 0.003, 2.5)
	_noise(b, 0, 0.25, 0.4, 2000, 300, 0.002, 5.0)
	_finish("death", b, 0.6)
	b = _buf(0.5)                                        # you got a kill
	_tone(b, 0, 0.16, 523, 523, 0.4, 1, 0.003, 3.0)
	_tone(b, 0.12, 0.38, 784, 784, 0.45, 1, 0.003, 2.5)
	_tone(b, 0.12, 0.38, 1047, 1047, 0.2, 0, 0.003, 2.5)
	_finish("kill", b, 0.45)
	b = _buf(1.4)                                        # tower / core destroyed
	_noise(b, 0, 1.4, 1.0, 1500, 60, 0.002, 3.0)
	_tone(b, 0, 1.0, 60, 25, 1.0, 0, 0.003, 3.0)
	for i in 10:
		_noise(b, 0.1 + randf() * 1.0, 0.06, 0.5, 3000, 1000, 0.001, 6.0, 400)
	_finish("tower_fall", b, 0.95)
	b = _buf(0.05)                                       # UI click
	_tone(b, 0, 0.05, 1800, 1200, 0.5, 0, 0.001, 10.0)
	_finish("click", b, 0.3)
	b = _buf(0.18)                                       # can't do that
	_tone(b, 0, 0.18, 120, 110, 0.5, 1, 0.003, 3.0)
	_tone(b, 0, 0.18, 127, 117, 0.4, 1, 0.003, 3.0)
	_finish("error", b, 0.3)
	b = _buf(0.7)                                        # recall start
	for i in 6:
		_bell(b, i * 0.08, 0.3, 880.0 * pow(1.12, i), 0.25, 6.0)
	_finish("recall", b, 0.35)
	b = _buf(1.8)                                        # victory fanfare
	var vic := [[0.0, 523.0], [0.15, 659.0], [0.3, 784.0], [0.5, 1047.0]]
	for nn in vic:
		_tone(b, nn[0], 1.2, nn[1], nn[1], 0.35, 1, 0.01, 2.5)
		_tone(b, nn[0], 1.2, nn[1] * 0.5, nn[1] * 0.5, 0.25, 2, 0.01, 2.5)
	_bell(b, 0.5, 1.2, 2093, 0.3, 3.0)
	_finish("victory", b, 0.6)
	b = _buf(1.8)                                        # defeat
	var dft := [[0.0, 392.0], [0.3, 349.0], [0.6, 311.0], [0.9, 262.0]]
	for nn in dft:
		_tone(b, nn[0], 0.9, nn[1], nn[1], 0.35, 2, 0.02, 2.5)
	_tone(b, 0.9, 0.9, 131, 131, 0.35, 0, 0.02, 2.0)
	_finish("defeat", b, 0.55)

# ================================================================== v1.5: announcer stingers
## A short brass stab: a chord of saw + square tones with a little vibrato.
func _brass(b: PackedFloat32Array, start: float, dur: float, notes: Array, vol: float, decay := 2.6) -> void:
	for f in notes:
		_tone(b, start, dur, f, f, vol, 2, 0.015, decay, 0.004)
		_tone(b, start, dur, f * 1.003, f * 1.003, vol * 0.6, 1, 0.02, decay, 0.005)
		_tone(b, start, dur * 0.8, f * 0.5, f * 0.5, vol * 0.5, 0, 0.01, decay)

func _hit_drum(b: PackedFloat32Array, start: float, vol: float) -> void:
	_tone(b, start, 0.5, 110, 45, vol, 0, 0.002, 6.0)
	_noise(b, start, 0.12, vol * 0.4, 3000, 600, 0.001, 9.0)

func _cymbal(b: PackedFloat32Array, start: float, dur: float, vol: float) -> void:
	_noise(b, start, dur, vol, 12000, 6000, 0.004, 3.0, 5000)

## Kill announcer stingers (the banner text says the words). Played by Game._announce.
func _build_announcer() -> void:
	var b := _buf(1.3)                                   # first blood: drum, rising minor brass, cymbal
	_hit_drum(b, 0, 0.9)
	_brass(b, 0.0, 0.35, [147.0, 220.0], 0.25)
	_brass(b, 0.2, 0.35, [175.0, 262.0], 0.25)
	_brass(b, 0.42, 0.85, [294.0, 349.0, 440.0], 0.28, 1.6)
	_hit_drum(b, 0.42, 1.0)
	_cymbal(b, 0.42, 0.85, 0.35)
	_finish("ann_first_blood", b, 0.9)
	# double / triple / quadra: 2, 3, 4 quick rising major stabs, then a held chord
	var steps := [[262.0, 330.0, 392.0], [294.0, 370.0, 440.0], [330.0, 415.0, 494.0], [392.0, 494.0, 587.0]]
	for n in [2, 3, 4]:
		b = _buf(0.16 * n + 0.9)
		for k in n:
			_brass(b, k * 0.16, 0.18, steps[k], 0.22, 5.0)
			_hit_drum(b, k * 0.16, 0.6)
		_brass(b, n * 0.16, 0.8, steps[n - 1].map(func(f): return f * 1.0), 0.26, 1.8)
		_bell(b, n * 0.16, 0.8, steps[n - 1][2] * 2.0, 0.18)
		_cymbal(b, n * 0.16, 0.7, 0.18 + 0.06 * n)
		_finish(["", "", "ann_double", "ann_triple", "ann_quadra"][n], b, 0.9)
	b = _buf(1.9)                                        # ace: a full triumphant chord with bells
	for k in 3:
		_hit_drum(b, k * 0.12, 0.7)
	_brass(b, 0.36, 1.4, [196.0, 262.0, 330.0, 392.0, 523.0], 0.2, 1.1)
	for k in 4:
		_bell(b, 0.36 + k * 0.1, 1.0, [1047.0, 1319.0, 1568.0, 2093.0][k], 0.12)
	_cymbal(b, 0.36, 1.4, 0.4)
	_finish("ann_ace", b, 0.95)
	b = _buf(1.0)                                        # killing spree / rampage / legendary: fast arpeggio up
	for k in 5:
		_brass(b, k * 0.07, 0.2, [[220.0, 262.0, 330.0, 440.0, 523.0][k]], 0.25, 5.0)
	_brass(b, 0.35, 0.6, [330.0, 440.0, 523.0, 659.0], 0.22, 2.0)
	_cymbal(b, 0.35, 0.55, 0.2)
	_finish("ann_spree", b, 0.85)
	b = _buf(1.0)                                        # shutdown: a heavy falling hit
	_hit_drum(b, 0, 1.0)
	_brass(b, 0.0, 0.8, [233.0, 311.0, 370.0], 0.25, 2.2)
	_tone(b, 0.0, 0.8, 440, 110, 0.25, 2, 0.01, 2.5)
	_cymbal(b, 0.0, 0.6, 0.25)
	_finish("ann_shutdown", b, 0.9)
	b = _buf(1.1)                                        # the enemy scored: low, ominous
	_hit_drum(b, 0, 0.8)
	_brass(b, 0.0, 0.4, [117.0, 139.0], 0.28, 3.0)
	_brass(b, 0.3, 0.75, [110.0, 131.0, 156.0], 0.28, 2.0)
	_noise(b, 0.3, 0.6, 0.2, 800, 200, 0.05, 3.0)
	_finish("ann_enemy", b, 0.8)
