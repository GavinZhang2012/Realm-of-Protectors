class_name VfxTex
extends RefCounted
## v1.2: procedural textures for the HoK-style effects, generated once and cached:
##   rune()   magic circle (rings, ticks, glyph band and a hexagram) for cast circles and ult zones
##   flare()  star-shaped lens flare for impacts
##   noise()  seamless noise that the energy shader scrolls through

static var _cache: Dictionary = {}

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _line(d: float, w: float) -> float:
	return clampf(1.0 - absf(d) / w, 0.0, 1.0)

static func rune() -> Texture2D:
	if _cache.has("rune"):
		return _cache["rune"]
	var n := 256
	var data := PackedByteArray()
	data.resize(n * n * 2)
	# hexagram corners
	var tri: Array = []
	for k in 6:
		var a := k * TAU / 6.0 + PI / 2.0
		tri.append(Vector2(cos(a), sin(a)) * 0.55)
	var segs: Array = []
	for k in 6:
		segs.append([tri[k], tri[(k + 2) % 6]])
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var r := p.length()
			var v := 0.0
			if r < 1.0:
				var ang := atan2(p.y, p.x)
				var f := fposmod(ang / TAU, 1.0)
				v = maxf(v, _line(r - 0.95, 0.028))
				v = maxf(v, _line(r - 0.865, 0.012))
				v = maxf(v, _line(r - 0.6, 0.014))
				v = maxf(v, _line(r - 0.3, 0.01))
				# ticks between the outer rings
				if r > 0.87 and r < 0.94 and fposmod(f * 48.0, 1.0) < 0.14:
					v = maxf(v, 0.9)
				# glyph band: dashes and dots of different lengths
				if r > 0.66 and r < 0.8:
					var cell := floori(f * 18.0)
					var cf := fposmod(f * 18.0, 1.0)
					var row := 0.7 if cell % 2 == 0 else 0.76
					if absf(r - row) < 0.018 and cf > 0.15 and cf < 0.15 + 0.3 + 0.4 * float((cell * 7) % 3) / 2.0:
						v = maxf(v, 0.85)
					if cf > 0.45 and cf < 0.55 and r > 0.69 and r < 0.78:
						v = maxf(v, 0.6)
				# hexagram and the dots on its points
				for s in segs:
					v = maxf(v, _line(_seg_dist(p, s[0], s[1]), 0.011) * 0.95)
				for q in tri:
					v = maxf(v, _line(p.distance_to(q) - 0.05, 0.012))
				# spokes in the middle
				if r > 0.06 and r < 0.28 and fposmod(f * 8.0, 1.0) < 0.03:
					v = maxf(v, 0.8)
				# faint fill so the circle reads as a disc
				v = maxf(v, 0.1 * (1.0 - r))
			var i := (y * n + x) * 2
			data[i] = 255
			data[i + 1] = int(clampf(v, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(n, n, false, Image.FORMAT_LA8, data)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["rune"] = tex
	return tex

static func flare() -> Texture2D:
	if _cache.has("flare"):
		return _cache["flare"]
	var n := 128
	var data := PackedByteArray()
	data.resize(n * n * 2)
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var r2 := p.length_squared()
			var v := exp(-r2 * 28.0) + 0.35 * exp(-r2 * 5.0)
			v += exp(-absf(p.y) * 70.0) * exp(-absf(p.x) * 2.6) * 0.9
			v += exp(-absf(p.x) * 70.0) * exp(-absf(p.y) * 2.6) * 0.9
			var d := Vector2(p.x + p.y, p.x - p.y) * 0.7071
			v += exp(-absf(d.y) * 90.0) * exp(-absf(d.x) * 5.0) * 0.45
			v += exp(-absf(d.x) * 90.0) * exp(-absf(d.y) * 5.0) * 0.45
			v *= clampf(1.0 - p.length(), 0.0, 1.0) * 1.4
			var i := (y * n + x) * 2
			data[i] = 255
			data[i + 1] = int(clampf(v, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(n, n, false, Image.FORMAT_LA8, data)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["flare"] = tex
	return tex

static func noise() -> Texture2D:
	if _cache.has("noise"):
		return _cache["noise"]
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	fn.frequency = 0.06
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 3
	var img := fn.get_seamless_image(128, 128)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["noise"] = tex
	return tex

## Build all textures up front (called once when a match loads) so the first cast doesn't stutter.
static func warm_up() -> void:
	rune()
	flare()
	noise()
