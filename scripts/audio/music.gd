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
	current = track
	var s := load_track(track)
	if s == null and Global.is_web:
		s = web_theme(track)
	if s != null:
		_start(s)
		return
	if THEMES.has(track):
		# v1.5: no song file: play the original theme composed in code
		_builtin_theme(track, func():
			if current == track:
				_start(_themes[track]))

## v1.6: the browser version has no threads and composing a theme takes minutes, so it ships the
## themes ready-made: web_music/<track>.ogg, made from the cached WAVs by
## web_music/make_web_music.sh. Only the Web export includes that folder.
var _web_themes: Dictionary = {}
func web_theme(track: String) -> AudioStream:
	if not _web_themes.has(track):
		var path := "res://web_music/%s.ogg" % track
		var s: AudioStreamOggVorbis = load(path) if ResourceLoader.exists(path) else null
		if s != null:
			s.loop = true
		_web_themes[track] = s
	return _web_themes[track]

## Starts a stream; if another one is playing, it fades out quickly first.
func _start(s: AudioStream) -> void:
	if player.playing and player.stream == s:
		return
	if _tween:
		_tween.kill()
	if player.playing:
		_tween = create_tween()
		_tween.tween_property(player, "volume_db", -40.0, 0.35)
		_tween.tween_callback(func():
			player.stream = s
			player.play()
			_fade_to(target_db()))
		return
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

# ================================================================== v1.5: original themes
## Two themes composed in code (no files, free to share), generated once on a background thread
## and cached in user:// (bump CACHE_VER after changing a theme so it is composed again).
##   menu     - "Heart of the Realm": an emotional anthem. 72 BPM half-time, Bm G D A, 16 bars (53 s).
##   training - "Protectors Rise": brave march. D major, 108 BPM, 16 bars (35.6 s).
##   shop - "Moonlit Market": calm. D minor, 80 BPM, 16 bars (48 s). The first theme, kept for the Skin Shop.
const THEMES := ["menu", "training", "shop"]
const CACHE_VER := 6
const RATE := 22050

var _themes: Dictionary = {}    # track -> AudioStream
var _threads: Dictionary = {}   # track -> Thread
static var _abort := false     # set when the game quits mid-compose

## Quitting while a theme is still being composed: stop it and wait for the thread (no crash).
func _exit_tree() -> void:
	_abort = true
	for tr in _threads:
		(_threads[tr] as Thread).wait_to_finish()
	_threads.clear()

static func cache_path(track: String) -> String:
	return "user://theme_%s_v%d.wav" % [track, CACHE_VER]

## The built-in theme: from memory, the cache, or composed on a background thread (then `cb`).
func _builtin_theme(track: String, cb: Callable) -> void:
	if _themes.has(track):
		cb.call()
		return
	var path := cache_path(track)
	if FileAccess.file_exists(path):
		var s := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
		if s != null:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
			_themes[track] = s
			cb.call()
			return
	if _threads.has(track):
		return
	var th := Thread.new()
	_threads[track] = th
	th.start(func():
		var w := compose(track)
		if _abort:
			return
		w.save_to_wav(path)
		_on_composed.call_deferred(track, w, cb))

func _on_composed(track: String, w: AudioStreamWAV, cb: Callable) -> void:
	if not _threads.has(track):
		return
	_threads[track].wait_to_finish()
	_threads.erase(track)
	_themes[track] = w
	cb.call()

## Compose a theme (or only its first `bars` bars, for tests) as a looping 16-bit mono WAV.
static func compose(track: String, bars := -1) -> AudioStreamWAV:
	seed(1234)
	var b: PackedFloat32Array
	match track:
		"menu": b = _anthem(16 if bars < 0 else bars)
		"training": b = _heroic(16 if bars < 0 else bars)
		_: b = _calm(16 if bars < 0 else bars)
	return _to_wav(b)

# ------------------------------------------------------------------ instruments
static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

## A note into buffer `b` (wraps around the end so tails continue the loop seamlessly).
## wave 0 sine, 2 saw, 3 triangle. `rel` = fade-out after `dur`; `decay` > 0 plucks; `detune` adds a 2nd voice.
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
		var v: float
		if wave == 0:
			v = sin(x * TAU)
		elif wave == 2:
			v = x * 2.0 - 1.0
		else:
			v = 1.0 - 4.0 * absf(x - 0.5)
		if detune > 0.0:
			ph2 += fv * (1.0 + detune) / RATE
			var x2 := ph2 - floorf(ph2)
			v = (v + ((x2 * 2.0 - 1.0) if wave == 2 else (1.0 - 4.0 * absf(x2 - 0.5)))) * 0.5
		b[(s0 + i) % size] += v * env * vol

static func _drum(b: PackedFloat32Array, t0: float, vol: float, f0 := 95.0, f1 := 42.0, len := 0.45) -> void:
	var s0 := int(t0 * RATE)
	var n := int(len * RATE)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		ph += f0 * pow(f1 / f0, k) / RATE
		b[(s0 + i) % b.size()] += sin(ph * TAU) * exp(-k * 7.0) * vol

## High-passed noise burst: shaker (short) or snare / crash (longer).
static func _noise_hit(b: PackedFloat32Array, t0: float, vol: float, len := 0.08, decay := 5.0) -> void:
	var s0 := int(t0 * RATE)
	var n := int(len * RATE)
	var last := 0.0
	for i in n:
		var w := randf_range(-1.0, 1.0)
		var hp := w - last
		last = w
		b[(s0 + i) % b.size()] += hp * exp(-float(i) / n * decay) * vol

static func _snare(b: PackedFloat32Array, t0: float, vol: float) -> void:
	_noise_hit(b, t0, vol, 0.18, 6.0)
	_drum(b, t0, vol * 0.5, 220.0, 160.0, 0.12)

## One-pole low-pass (softens saw brass). `a` = 0..1, smaller = darker. Two passes, wrapping.
static func _lowpass(b: PackedFloat32Array, a: float) -> void:
	for pass_i in 2:
		var y := b[b.size() - 1]
		for i in b.size():
			y += (b[i] - y) * a
			b[i] = y

## Dotted-eighth style echo, wrapping like the notes do.
static func _echo(b: PackedFloat32Array, delay: float, fb: float) -> void:
	var d := int(delay * RATE)
	for pass_i in 2:
		for i in b.size():
			b[i] += b[(i - d + b.size()) % b.size()] * fb

static func _to_wav(b: PackedFloat32Array) -> AudioStreamWAV:
	# level by loudness (RMS), not by the loudest drum hit, then a soft limiter (tanh) on peaks
	var sq := 0.0
	for v in b:
		sq += v * v
	var rms := sqrt(sq / maxf(1.0, b.size()))
	var g := 0.17 / maxf(0.0001, rms)
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(tanh(b[i] * g) * 0.92 * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = b.size()
	return w

# ------------------------------------------------------------------ training: "Protectors Rise"
const HERO_BEAT := 60.0 / 108.0
# [bass MIDI, chord tones]: D A Bm G | D A G A | Bm G D A | Em G A A (ends on A to lead back to D)
const HERO_CHORDS := [
	[38, [62, 66, 69]], [33, [61, 64, 69]], [35, [62, 66, 71]], [31, [62, 67, 71]],
	[38, [62, 66, 69]], [33, [61, 64, 69]], [31, [62, 67, 71]], [33, [61, 64, 69]],
	[35, [62, 66, 71]], [31, [62, 67, 71]], [38, [62, 66, 69]], [33, [61, 64, 69]],
	[40, [64, 67, 71]], [31, [62, 67, 71]], [33, [61, 64, 69]], [33, [61, 64, 69]]]
const HERO_MELODY := [
	[[0, 69, 0.75], [0.75, 74, 0.25], [1, 74, 1], [2, 78, 1.5], [3.5, 76, 0.5]],
	[[0, 76, 1], [1, 73, 1], [2, 69, 2]],
	[[0, 71, 0.75], [0.75, 74, 0.25], [1, 78, 1], [2, 83, 2]],
	[[0, 81, 1], [1, 79, 1], [2, 78, 1], [3, 76, 1]],
	[[0, 69, 0.75], [0.75, 74, 0.25], [1, 74, 1], [2, 78, 1.5], [3.5, 81, 0.5]],
	[[0, 81, 1.5], [1.5, 79, 0.5], [2, 76, 2]],
	[[0, 79, 1], [1, 78, 1], [2, 76, 1], [3, 74, 1]],
	[[0, 76, 3]],
	[[0, 78, 1.5], [1.5, 79, 0.5], [2, 81, 2]],
	[[0, 83, 1], [1, 81, 1], [2, 79, 2]],
	[[0, 78, 0.75], [0.75, 79, 0.25], [1, 81, 1], [2, 86, 2]],
	[[0, 85, 1], [1, 83, 1], [2, 81, 2]],
	[[0, 79, 1], [1, 83, 1], [2, 79, 1], [3, 76, 1]],
	[[0, 74, 1], [1, 79, 1], [2, 83, 2]],
	[[0, 81, 1.5], [1.5, 79, 0.5], [2, 76, 1], [3, 73, 1]],
	[[0, 76, 2]]]

static func _heroic(bars: int) -> PackedFloat32Array:
	var beat := HERO_BEAT
	var bar := beat * 4.0
	var size := int(bars * bar * RATE)
	var b := PackedFloat32Array()
	b.resize(size)
	var brass := PackedFloat32Array()
	brass.resize(size)
	for i in bars:
		if _abort:
			break
		var t0 := i * bar
		var ch: Array = HERO_CHORDS[i]
		var big := i >= 8                   # second half: fuller, louder, horns double the tune
		var lift := 1.0 if big else 0.8
		# brass chord swell under everything
		for m in ch[1]:
			_note(brass, t0, bar - 0.05, m - 12, 0.05 * lift, 2, 0.12, 0.25, 0.0, 0.0, 0.006)
		# galloping strings: root and fifth, "da-da-dum" (8th + two 16ths) on every beat
		for k in 4:
			for g in [[0.0, 0.5], [0.5, 0.25], [0.75, 0.25]]:
				var st: float = t0 + (k + g[0]) * beat
				_note(b, st, g[1] * beat * 0.8, ch[0] + 12, 0.07 * lift, 3, 0.004, 0.04, 3.0)
				_note(b, st, g[1] * beat * 0.8, ch[0] + 19, 0.045 * lift, 3, 0.004, 0.04, 3.0)
		# bass
		_note(b, t0, bar * 0.48, ch[0], 0.2, 0, 0.01, 0.1, 0.8)
		_note(b, t0 + bar * 0.5, bar * 0.48, ch[0], 0.18, 0, 0.01, 0.1, 0.8)
		# heroic melody on brass (saw, low-passed later), horns an octave down in the second half
		for nt in HERO_MELODY[i]:
			var s2: float = t0 + float(nt[0]) * beat
			var ln: float = float(nt[2]) * beat
			_note(brass, s2, ln * 0.9, nt[1], 0.16, 2, 0.03, 0.12, 0.0, 0.005, 0.004)
			if big:
				_note(brass, s2, ln * 0.9, nt[1] - 12, 0.09, 2, 0.04, 0.12, 0.0, 0.004, 0.004)
		# bell sparkle on the downbeat of the big bars
		if big:
			_note(b, t0, 0.6, ch[1][2] + 24, 0.05, 0, 0.002, 0.2, 4.0)
		# timpani and snare: march backbeat, rolls into the next phrase
		_drum(b, t0, 0.42, 110.0, 50.0)
		_drum(b, t0 + 2.0 * beat, 0.3, 110.0, 50.0)
		_snare(b, t0 + beat, 0.16 * lift)
		_snare(b, t0 + 3.0 * beat, 0.16 * lift)
		if i % 4 == 3:
			for r in 8:
				_snare(b, t0 + (2.0 + r * 0.25) * beat, 0.05 + 0.015 * r)
			for r in 4:
				_drum(b, t0 + (3.0 + r * 0.25) * beat, 0.18 + 0.05 * r, 120.0, 60.0, 0.25)
		for e in 8:
			_noise_hit(b, t0 + e * beat * 0.5, 0.03 * lift)
		if i == 0 or i == 8:
			_noise_hit(b, t0, 0.35, 1.6, 3.0)   # cymbal crash at the start of each half
	_lowpass(brass, 0.3)
	_echo(brass, beat * 0.75, 0.18)
	for i in size:
		b[i] += brass[i]
	if bars == 16:
		_rotate(b, int(7 * bar * RATE))   # v1.5b: start on the drum roll into the big half (horns, bells)
	return b

# ------------------------------------------------------------------ shop: "Moonlit Market"
const CALM_BEAT := 0.75   # 80 BPM
const CALM_CHORDS := [
	[38, [62, 65, 69]], [34, [58, 62, 65]], [41, [57, 60, 65]], [36, [55, 60, 64]],
	[38, [62, 65, 69]], [34, [58, 62, 65]], [36, [55, 60, 64]], [33, [57, 61, 64]],
	[34, [58, 62, 65]], [41, [57, 60, 65]], [31, [55, 58, 62]], [38, [57, 62, 65]],
	[34, [58, 62, 65]], [41, [57, 60, 65]], [33, [57, 61, 64]], [38, [57, 62, 65]]]
const CALM_MELODY := [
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

static func _calm(bars: int) -> PackedFloat32Array:
	var bar := CALM_BEAT * 4.0
	var b := PackedFloat32Array()
	b.resize(int(bars * bar * RATE))
	var mel := PackedFloat32Array()
	mel.resize(b.size())
	for i in bars:
		if _abort:
			break
		var t0 := i * bar
		var ch: Array = CALM_CHORDS[i]
		var lift := 1.0 if i >= 8 else 0.75
		for m in ch[1]:
			_note(b, t0, bar - 0.1, m, 0.045 * lift, 3, 0.5, 0.6, 0.0, 0.0, 0.004)
		for k in 2:
			_note(b, t0 + k * 2.0 * CALM_BEAT, CALM_BEAT * 1.8, ch[0], 0.22, 0, 0.01, 0.2, 1.2)
		var tones: Array = ch[1]
		var pat := [0, 1, 2, 1, 0, 1, 2, 1] if i % 2 == 0 else [0, 2, 1, 2, 0, 2, 1, 2]
		for e in 8:
			_note(b, t0 + e * CALM_BEAT * 0.5, 0.3, tones[pat[e]] + 12, 0.05 * lift, 3, 0.004, 0.2, 5.5)
		for nt in CALM_MELODY[i]:
			var st: float = t0 + float(nt[0]) * CALM_BEAT
			var ln: float = float(nt[2]) * CALM_BEAT
			_note(mel, st, ln * 0.92, nt[1], 0.13, 0, 0.04, 0.25, 0.25, 0.004)
			_note(mel, st, ln * 0.92, nt[1], 0.05, 3, 0.04, 0.25, 0.4)
		if i >= 7:
			_drum(b, t0, 0.32)
			_drum(b, t0 + 2.5 * CALM_BEAT, 0.22)
			_drum(b, t0 + 3.0 * CALM_BEAT, 0.18, 140.0, 70.0)
		for e in 8:
			_noise_hit(b, t0 + e * CALM_BEAT * 0.5, (0.05 if e % 2 == 0 else 0.03) * lift)
	_echo(mel, CALM_BEAT * 0.75, 0.28)
	for i in b.size():
		b[i] += mel[i]
	if bars == 16:
		_rotate(b, int(7 * bar * RATE))   # v1.5b: start where the drums come in, just before the fuller half
	return b

# ------------------------------------------------------------------ menu: "Heart of the Realm"
## An emotional anthem: 72 BPM half-time, B minor / D major, vi-IV-I-V (Bm G D A) one chord per bar.
## 16 bars (53 s): piano verse (4), build with riser and snare roll (2), big chorus with wide synth
## chords, pumping bass and half-time drums (8), piano outro (2). Playback starts at the build.
const ANTHEM_BEAT := 60.0 / 72.0
const ANTHEM_CHORDS := [[35, [59, 62, 66]], [31, [59, 62, 67]], [38, [57, 62, 66]], [33, [57, 61, 64]]]
const ANTHEM_MELODY := [
	# verse
	[[1, 66, 0.5], [1.5, 69, 0.5], [2, 71, 1.5]],
	[[0, 69, 0.5], [0.5, 67, 0.5], [1, 66, 1], [2, 62, 2]],
	[[1, 66, 0.5], [1.5, 69, 0.5], [2, 74, 1], [3, 73, 1]],
	[[0, 71, 1], [1, 69, 3]],
	[[1, 66, 0.5], [1.5, 69, 0.5], [2, 71, 1.5], [3.5, 74, 0.5]],
	[[0, 74, 1], [1, 71, 1], [2, 69, 2]],
	[[0, 66, 1], [1, 69, 1], [2, 71, 1], [3, 73, 1]],
	[[0, 76, 2], [2, 73, 2]],
	# build
	[[0, 71, 2], [2, 74, 2]],
	[[0, 74, 2], [2, 76, 2]],
	[[0, 78, 2], [2, 76, 2]],
	[[0, 76, 3]],
	# chorus
	[[0, 78, 1.5], [1.5, 81, 0.5], [2, 78, 1], [3, 76, 1]],
	[[0, 74, 1.5], [1.5, 76, 0.5], [2, 79, 2]],
	[[0, 78, 1.5], [1.5, 74, 0.5], [2, 74, 1], [3, 73, 1]],
	[[0, 73, 1], [1, 76, 1], [2, 69, 2]],
	[[0, 78, 1.5], [1.5, 81, 0.5], [2, 83, 1], [3, 81, 1]],
	[[0, 79, 1.5], [1.5, 78, 0.5], [2, 76, 2]],
	[[0, 74, 1], [1, 76, 1], [2, 78, 1], [3, 81, 1]],
	[[0, 76, 4]],
	# outro
	[[1, 78, 0.5], [1.5, 76, 0.5], [2, 74, 2]],
	[[0, 71, 4]],
	[[1, 69, 0.5], [1.5, 71, 0.5], [2, 74, 2]],
	[[0, 73, 2]]]

## Soft piano: a decaying sine with a little octave and a bright attack.
static func _piano(b: PackedFloat32Array, t0: float, midi: float, vol: float, len := 1.2) -> void:
	_note(b, t0, len, midi, vol, 0, 0.003, 0.15, 2.2)
	_note(b, t0, len * 0.6, midi + 12, vol * 0.22, 0, 0.002, 0.1, 3.5)
	_note(b, t0, 0.15, midi, vol * 0.25, 3, 0.001, 0.05, 18.0)

## Rising noise sweep into the chorus (brighter and louder as it goes).
static func _riser(b: PackedFloat32Array, t0: float, dur: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int(dur * RATE)
	var last := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := randf_range(-1.0, 1.0)
		var hp := w - last
		last = w
		lp += (hp - lp) * (0.05 + 0.6 * k)
		b[(s0 + i) % b.size()] += lp * k * k * vol

static func _anthem(bars: int) -> PackedFloat32Array:
	# v1.5b: shorter and quicker to the chorus - verse 4 bars, build 2, chorus 8, outro 2 (16 bars,
	# 53 s), and playback starts at the build, so the chorus hits after ~7 s.
	var plan := []   # [section, chord index, melody]
	var M: Array = ANTHEM_MELODY
	for k in 4:
		plan.append(["verse", k, M[[0, 1, 2, 7][k]]])
	plan.append(["build", 2, M[10]])
	plan.append(["build", 3, M[11]])
	for k in 8:
		plan.append(["chorus", k % 4, M[12 + k]])
	plan.append(["outro", 0, M[20]])
	plan.append(["outro", 1, M[21]])
	bars = mini(bars, plan.size())
	var beat := ANTHEM_BEAT
	var bar := beat * 4.0
	var size := int(bars * bar * RATE)
	var b := PackedFloat32Array()     # piano, drums, lead
	b.resize(size)
	var syn := PackedFloat32Array()   # chorus synths and bass: low-passed and pumped by the kick
	syn.resize(size)
	var lead := PackedFloat32Array()
	lead.resize(size)
	var build_n := 0
	for i in bars:
		if _abort:
			break
		var t0 := i * bar
		var sec: String = plan[i][0]
		var ch: Array = ANTHEM_CHORDS[plan[i][1]]
		var root: int = ch[0]
		var tones: Array = ch[1]
		var chorus := sec == "chorus"
		var build := sec == "build"
		# piano: arpeggio in eighths (verse, build, outro); chords on the beat in the chorus
		if not chorus:
			var arp := [root + 24, tones[0], tones[1], tones[2], tones[1] + 12, tones[2], tones[1], tones[0]]
			for e in 8:
				_piano(b, t0 + e * beat * 0.5, arp[e], 0.09 * (1.0 if e % 2 == 0 else 0.8))
			_piano(b, t0, root + 12, 0.12, 2.5)
			for m in tones:
				_note(b, t0, bar, m - 12, 0.025, 3, 0.4, 0.6, 0.0, 0.0, 0.005)
			_note(b, t0, bar * 0.95, root, 0.16, 0, 0.05, 0.3)
			# a light kick and shaker even in the verse, so it never feels empty
			_drum(b, t0, 0.22, 100.0, 45.0, 0.35)
			_drum(b, t0 + 2.5 * beat, 0.14, 100.0, 45.0, 0.35)
			for e in 8:
				_noise_hit(b, t0 + e * beat * 0.5, 0.025)
		else:
			for k in 4:
				for m in tones:
					_piano(b, t0 + k * beat, m + 12, 0.035, 0.6)
		# build: rising synth chords, busier kick, riser and snare roll
		if build:
			for m in tones:
				_note(syn, t0, bar, m, 0.03 + 0.015 * build_n, 2, 0.3, 0.1, 0.0, 0.0, 0.006)
			for k in 4:
				_drum(b, t0 + k * beat, 0.25 + 0.08 * build_n, 100.0, 45.0, 0.35)
			if build_n == 1:
				for r in 16:
					_snare(b, t0 + r * beat * 0.25, 0.05 + 0.014 * r)
				_riser(b, t0 - bar, bar * 2.0, 0.5)
			build_n += 1
		# chorus: wide detuned saw chords (+ octave), pumping 8th-note bass, half-time drums
		if chorus:
			for m in tones:
				_note(syn, t0, bar, m, 0.05, 2, 0.02, 0.05, 0.0, 0.0, 0.007)
				_note(syn, t0, bar, m + 12, 0.03, 2, 0.02, 0.05, 0.0, 0.0, 0.009)
			for e in 8:
				_note(syn, t0 + e * beat * 0.5, beat * 0.45, root + 12, 0.11, 2, 0.005, 0.03, 0.0, 0.0, 0.004)
				_note(syn, t0 + e * beat * 0.5, beat * 0.45, root, 0.12, 0, 0.005, 0.03)
			_drum(b, t0, 0.5, 120.0, 45.0)
			_drum(b, t0 + 2.5 * beat, 0.4, 120.0, 45.0)
			_snare(b, t0 + 2.0 * beat, 0.32)
			_noise_hit(b, t0 + 2.0 * beat, 0.08, 0.6, 4.0)   # snare tail (room)
			for e in 16:
				_noise_hit(b, t0 + e * beat * 0.25, 0.035 if e % 2 == 0 else 0.02)
			if i == 6 or i == 10:
				_noise_hit(b, t0, 0.4, 2.0, 2.5)                # crash
				_drum(b, t0, 0.35, 60.0, 28.0, 1.2)             # sub drop
		# lead melody (a soft "voice": sine + triangle, vibrato), louder and doubled in the chorus
		for nt in plan[i][2]:
			var st: float = t0 + float(nt[0]) * beat
			var ln: float = float(nt[2]) * beat
			var lv := 0.15 if chorus else 0.11
			_note(lead, st, ln * 0.92, nt[1], lv, 0, 0.05, 0.3, 0.15, 0.006)
			_note(lead, st, ln * 0.92, nt[1], lv * 0.35, 3, 0.05, 0.3, 0.3, 0.006)
			if chorus:
				_note(lead, st, ln * 0.92, nt[1] - 12, lv * 0.4, 2, 0.05, 0.2, 0.3, 0.005, 0.004)
	# sidechain pump on the synth bus: duck on every beat
	var bs := int(beat * RATE)
	for i in size:
		var since := float(i % bs) / RATE
		syn[i] *= 1.0 - 0.65 * exp(-since * 9.0)
	_lowpass(syn, 0.35)
	_echo(lead, beat * 0.75, 0.25)
	for i in size:
		b[i] += syn[i] + lead[i]
	# dynamics like the reference: verse, rising build, full chorus, outro easing back to the verse
	var shape := []
	for i in bars:
		match str(plan[i][0]):
			"verse": shape.append([0.5, 0.5])
			"build": shape.append([0.55, 0.75] if shape.size() == 4 else [0.75, 0.95])
			"chorus": shape.append([1.0, 1.0])
			_: shape.append([0.7, 0.6] if plan[i][1] == 0 else [0.6, 0.5])
	var bn := int(bar * RATE)
	for i in size:
		var bi := mini(i / bn, bars - 1)
		var k := float(i - bi * bn) / bn
		b[i] *= lerpf(shape[bi][0], shape[bi][1], smoothstep(0.0, 1.0, k))
	if bars == plan.size():
		_rotate(b, 4 * bn)   # start at the build
	return b

## Start the loop `n` samples in (seamless: every note already wraps around the end).
static func _rotate(b: PackedFloat32Array, n: int) -> void:
	var c := b.duplicate()
	for i in b.size():
		b[i] = c[(i + n) % c.size()]
