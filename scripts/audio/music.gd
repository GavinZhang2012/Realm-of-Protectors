class_name Music
extends Node
## v1.5: background music. The menu theme is read from the project's `music` folder at run time:
## put a file called menu.ogg, menu.mp3 or menu.wav there to replace the built-in theme (v1.5,
## composed in code below). That folder is in .gitignore, so a song
## you only have for personal testing is never uploaded with the code.
## It loops, fades in on the menu and fades out when a match starts.

const FOLDER := "res://music/"
const EXTS := ["ogg", "mp3", "wav"]
const FADE := 1.2

var level: float = 0.6        # music volume 0..1 (multiplied by the master Sound volume)
var player: AudioStreamPlayer
var current := ""
var _tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.volume_db = -80.0
	add_child(player)

## Loads music/<track>.(ogg|mp3|wav). Returns null if there is no such file.
static func load_track(track: String) -> AudioStream:
	return load_file(FOLDER + track)

## Loads <base>.(ogg|mp3|wav) from disk at run time (looping or not). Null if there is none.
static func load_file(base: String, looping := true) -> AudioStream:
	for ext in EXTS:
		var path := ProjectSettings.globalize_path(base + "." + ext)
		if not FileAccess.file_exists(path):
			continue
		var s: AudioStream = null
		match ext:
			"ogg":
				s = AudioStreamOggVorbis.load_from_file(path)
				if s != null:
					(s as AudioStreamOggVorbis).loop = looping
			"mp3":
				s = AudioStreamMP3.load_from_file(path)
				if s != null:
					(s as AudioStreamMP3).loop = looping
			"wav":
				s = AudioStreamWAV.load_from_file(path)
				if s != null and looping:
					(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					(s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).get_length() * (s as AudioStreamWAV).mix_rate)
		if s != null:
			return s
	return null

## Volume in dB for the current settings (Sound slider x Music slider).
func target_db() -> float:
	var master: float = Global.sfx.volume if Global.sfx else 0.8
	if Global.sfx and Global.sfx.muted:
		master = 0.0
	var v := master * level
	return -80.0 if v <= 0.001 else linear_to_db(v)

func play(track: String) -> void:
	if Global.autotest or Global.passivetest or Global.uitest:
		return   # tests run silently
	if track == current and player.playing:
		return
	var s := load_track(track)
	if s == null:
		if track == "menu":
			# v1.5: no song file: play the original theme composed in code
			current = track
			_builtin_theme(func():
				if current == "menu" and not player.playing:
					_start(_theme))
		return
	current = track
	_start(s)

func _start(s: AudioStream) -> void:
	player.stream = s
	player.volume_db = -40.0
	player.play()
	_fade_to(target_db())

func stop() -> void:
	current = ""   # also cancels a theme that is still being composed
	if not player.playing:
		return
	_fade_to(-80.0, true)

## Re-apply the volume after a slider moves.
func refresh_volume() -> void:
	if player.playing and current != "":
		if _tween:
			_tween.kill()
		player.volume_db = target_db()

func _fade_to(db: float, stop_after := false) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(player, "volume_db", db, FADE)
	if stop_after:
		_tween.tween_callback(player.stop)

# ================================================================== v1.5: original menu theme
## "Realm of Protectors" theme, composed in code (no files, free to share). D minor, 80 BPM,
## 16 bars (48 s) that loop: a soft pad, bass, a harp arpeggio, a melody with echo and frame drums.
## The first launch generates it on a background thread and caches it in user://.
const THEME_CACHE := "user://menu_theme_v1.wav"
const RATE := 22050
const BEAT := 0.75   # 80 BPM

# chord per bar: [bass MIDI note, chord tones (MIDI)]
const CHORDS := [
	[38, [62, 65, 69]], [34, [58, 62, 65]], [41, [57, 60, 65]], [36, [55, 60, 64]],
	[38, [62, 65, 69]], [34, [58, 62, 65]], [36, [55, 60, 64]], [33, [57, 61, 64]],
	[34, [58, 62, 65]], [41, [57, 60, 65]], [31, [55, 58, 62]], [38, [57, 62, 65]],
	[34, [58, 62, 65]], [41, [57, 60, 65]], [33, [57, 61, 64]], [38, [57, 62, 65]]]
# melody per bar: [beat, MIDI note, length in beats]
const MELODY := [
	[[0, 74, 1.5], [1.5, 72, 0.5], [2, 69, 2]],
	[[0, 70, 1], [1, 69, 1], [2, 65, 2]],
	[[0, 69, 1.5], [1.5, 72, 0.5], [2, 77, 2]],
	[[0, 76, 1], [1, 74, 1], [2, 72, 2]],
	[[0, 74, 1.5], [1.5, 76, 0.5], [2, 77, 1], [3, 76, 1]],
	[[0, 74, 2], [2, 70, 1], [3, 72, 1]],
	[[0, 72, 1], [1, 74, 1], [2, 76, 2]],
	[[0, 73, 3], [3, 76, 1]],
	[[0, 77, 1.5], [1.5, 76, 0.5], [2, 74, 2]],
	[[0, 72, 1], [1, 69, 1], [2, 72, 2]],
	[[0, 70, 1.5], [1.5, 72, 0.5], [2, 74, 1], [3, 70, 1]],
	[[0, 69, 4]],
	[[0, 74, 1], [1, 77, 1], [2, 81, 2]],
	[[0, 79, 1], [1, 77, 1], [2, 76, 1], [3, 77, 1]],
	[[0, 76, 2], [2, 73, 2]],
	[[0, 74, 3]]]

var _thread: Thread
var _theme: AudioStream

static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

## A note into buffer `b`. wave 0 sine, 3 triangle. `rel` = fade-out time at the end; `decay` > 0 plucks.
static func _note(b: PackedFloat32Array, t0: float, dur: float, midi: float, vol: float, wave := 0, atk := 0.01, rel := 0.1, decay := 0.0, vib := 0.0, detune := 0.0) -> void:
	var f := _hz(midi)
	var s0 := int(t0 * RATE)
	var n := int((dur + rel) * RATE)
	var ph := 0.0
	var ph2 := 0.0
	var size := b.size()
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / atk)
		if t > dur:
			env *= maxf(0.0, 1.0 - (t - dur) / rel)
		if decay > 0.0:
			env *= exp(-t * decay)
		var fv := f
		if vib > 0.0 and t > 0.2:
			fv *= 1.0 + sin(t * 32.0) * vib
		ph += fv / RATE
		var x := ph - floorf(ph)
		var v: float = sin(x * TAU) if wave == 0 else 1.0 - 4.0 * absf(x - 0.5)
		if detune > 0.0:
			ph2 += fv * (1.0 + detune) / RATE
			var x2 := ph2 - floorf(ph2)
			v = (v + (1.0 - 4.0 * absf(x2 - 0.5))) * 0.5
		b[(s0 + i) % size] += v * env * vol   # wraps around, so note tails continue the loop seamlessly

static func _drum(b: PackedFloat32Array, t0: float, vol: float, f0 := 95.0, f1 := 42.0) -> void:
	var s0 := int(t0 * RATE)
	var n := int(0.45 * RATE)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		ph += f0 * pow(f1 / f0, k) / RATE
		b[(s0 + i) % b.size()] += sin(ph * TAU) * exp(-k * 7.0) * vol

static func _shaker(b: PackedFloat32Array, t0: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int(0.08 * RATE)
	var last := 0.0
	for i in n:
		var w := randf_range(-1.0, 1.0)
		var hp := w - last   # crude high-pass: brighter noise
		last = w
		b[(s0 + i) % b.size()] += hp * exp(-float(i) / n * 5.0) * vol

## Compose the theme (or its first `bars` bars, for tests) as a looping 16-bit mono WAV.
static func compose(bars := 16) -> AudioStreamWAV:
	seed(1234)
	var bar := BEAT * 4.0
	var b := PackedFloat32Array()
	b.resize(int(bars * bar * RATE))
	var mel := PackedFloat32Array()
	mel.resize(b.size())
	for i in bars:
		var t0 := i * bar
		var ch: Array = CHORDS[i]
		var lift := 1.0 if i >= 8 else 0.75   # second half a little fuller
		# pad: soft detuned triangles holding the chord
		for m in ch[1]:
			_note(b, t0, bar - 0.1, m, 0.045 * lift, 3, 0.5, 0.6, 0.0, 0.0, 0.004)
		# bass on beats 1 and 3
		for k in 2:
			_note(b, t0 + k * 2.0 * BEAT, BEAT * 1.8, ch[0], 0.22, 0, 0.01, 0.2, 1.2)
		# harp arpeggio in eighths, an octave up
		var tones: Array = ch[1]
		var pat := [0, 1, 2, 1, 0, 1, 2, 1] if i % 2 == 0 else [0, 2, 1, 2, 0, 2, 1, 2]
		for e in 8:
			_note(b, t0 + e * BEAT * 0.5, 0.3, tones[pat[e]] + 12, 0.05 * lift, 3, 0.004, 0.2, 5.5)
		# melody (sine + triangle, vibrato) into its own buffer for the echo
		for nt in MELODY[i]:
			var st: float = t0 + float(nt[0]) * BEAT
			var ln: float = float(nt[2]) * BEAT
			_note(mel, st, ln * 0.92, nt[1], 0.13, 0, 0.04, 0.25, 0.25, 0.004)
			_note(mel, st, ln * 0.92, nt[1], 0.05, 3, 0.04, 0.25, 0.4)
		# frame drums and shaker (drums only in the second half and the last bar of the first)
		if i >= 7:
			_drum(b, t0, 0.32)
			_drum(b, t0 + 2.5 * BEAT, 0.22)
			_drum(b, t0 + 3.0 * BEAT, 0.18, 140.0, 70.0)
		for e in 8:
			_shaker(b, t0 + e * BEAT * 0.5, (0.05 if e % 2 == 0 else 0.03) * lift)
	# echo on the melody (dotted eighth), wrapping like the notes do
	var d := int(BEAT * 0.75 * RATE)
	for pass_i in 2:
		for i in mel.size():
			mel[i] += mel[(i - d + mel.size()) % mel.size()] * 0.28
	var peak := 0.001
	for i in b.size():
		b[i] += mel[i]
		peak = maxf(peak, absf(b[i]))
	var g := 0.85 / peak
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i] * g, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = b.size()
	return w

## The built-in theme: from the cache, or composed on a background thread (then `cb` is called).
func _builtin_theme(cb: Callable) -> void:
	if _theme != null:
		cb.call()
		return
	if FileAccess.file_exists(THEME_CACHE):
		var s := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(THEME_CACHE))
		if s != null:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
			_theme = s
			cb.call()
			return
	if _thread != null:
		return
	_thread = Thread.new()
	_thread.start(func():
		var w := compose()
		w.save_to_wav(THEME_CACHE)
		_on_composed.call_deferred(w, cb))

func _on_composed(w: AudioStreamWAV, cb: Callable) -> void:
	_thread.wait_to_finish()
	_thread = null
	_theme = w
	cb.call()
