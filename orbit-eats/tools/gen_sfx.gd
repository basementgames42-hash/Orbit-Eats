extends SceneTree
## Synthesises Orbit Eats' sound effects into assets/audio/sfx/*.wav
## (44.1 kHz, 16-bit mono). Replaces the sfx half of tools/gen_audio.py with
## richer, layered sounds: FM bells, filtered noise, pitch envelopes, soft
## saturation and a small room reverb, tuned to a bright, cosy space-diner
## palette (C major / pentatonic, nothing harsh).
##
## Run: godot --headless --path . -s res://tools/gen_sfx.gd

const RATE := 44100
const OUT := "res://assets/audio/sfx/"

var _seed: int = 1


func _init() -> void:
	var sounds := {
		"coin": _coin(),
		"pad_tick": _pad_tick(),
		"pickup": _pickup(),
		"drop": _drop(),
		"unlock": _unlock(),
		"happy": _happy(),
		"sad": _sad(),
		"robot": _robot(),
		"toasty": _toasty(),
		"popup": _popup(),
		"jump": _jump(),
		"thud": _thud(),
		"crate_open": _crate_open(),
	}
	for n: String in sounds:
		var path := ProjectSettings.globalize_path(OUT + n + ".wav")
		_write_wav(path, sounds[n])
		print("wrote ", path)
	quit()


# --- Sounds ------------------------------------------------------------------------

## Bright two-step "ka-ching": E6 then B6 FM bells with a tiny sparkle.
func _coin() -> PackedFloat32Array:
	var b := _buf(0.5)
	_add(b, _bell(1318.5, 0.18, 3.5, 2.2, 0.55), 0.0)
	_add(b, _bell(1975.5, 0.42, 3.5, 2.0, 0.7), 0.055)
	_add(b, _hp(_noise(0.04, 0.012), 0.6), 0.055, 0.12)
	return _finish(b, 0.10, 0.85)


## Soft glassy tick for coins draining into pads and the crate shake.
func _pad_tick() -> PackedFloat32Array:
	var b := _buf(0.09)
	_add(b, _bell(2093.0, 0.06, 2.0, 1.2, 0.5), 0.0)
	_add(b, _hp(_noise(0.015, 0.004), 0.7), 0.0, 0.25)
	return _finish(b, 0.0, 0.5)


## Bubbly upward "bloop" when the captain grabs food.
func _pickup() -> PackedFloat32Array:
	var b := _buf(0.16)
	_add(b, _sweep(380.0, 900.0, 0.12, "sine", 0.002, 0.07, 0.0, 9.0), 0.0)
	_add(b, _sweep(760.0, 1800.0, 0.08, "sine", 0.002, 0.04), 0.0, 0.25)
	_add(b, _hp(_noise(0.01, 0.003), 0.5), 0.0, 0.15)
	return _finish(b, 0.04, 0.75)


## Soft downward "plop" with a little clack when food lands on a shelf.
func _drop() -> PackedFloat32Array:
	var b := _buf(0.16)
	_add(b, _sweep(700.0, 260.0, 0.11, "sine", 0.002, 0.05), 0.0)
	_add(b, _bell(1567.98, 0.05, 1.4, 1.0, 0.25), 0.0, 0.5)
	_add(b, _lp(_noise(0.03, 0.01), 0.25), 0.0, 0.3)
	return _finish(b, 0.03, 0.7)


## Rising C-major arpeggio of bells with a shimmer tail: unlocks, milestones.
func _unlock() -> PackedFloat32Array:
	var b := _buf(1.3)
	var notes := [523.25, 659.25, 783.99, 1046.5, 1318.5]
	for i in notes.size():
		_add(b, _bell(notes[i], 0.6 - i * 0.05, 3.0, 1.8, 0.9), i * 0.07, 0.75)
		_add(b, _osc(notes[i] * 0.5, 0.35, "tri", 0.005, 0.18), i * 0.07, 0.25)
	_add(b, _shimmer(0.7, 2093.0, 12), 0.3, 0.35)
	return _finish(b, 0.28, 0.85)


## Cute alien "boo-bip!" of satisfaction when a customer is served.
func _happy() -> PackedFloat32Array:
	var b := _buf(0.32)
	_add(b, _sweep(520.0, 660.0, 0.09, "sine", 0.004, 0.05, 0.0, 22.0), 0.0, 0.9)
	_add(b, _sweep(880.0, 1100.0, 0.14, "sine", 0.004, 0.07, 0.0, 26.0), 0.085, 1.0)
	_add(b, _bell(1760.0, 0.1, 2.0, 0.8, 0.3), 0.085, 0.25)
	return _finish(b, 0.12, 0.7)


## Muted, droopy "wah-waah" when a customer gives up (sad, not harsh).
func _sad() -> PackedFloat32Array:
	var b := _buf(0.6)
	_add(b, _lp(_sweep(392.0, 349.0, 0.2, "saw", 0.02, 0.12, 0.012, 5.0), 0.12), 0.0, 0.8)
	_add(b, _lp(_sweep(349.0, 262.0, 0.36, "saw", 0.02, 0.22, 0.02, 4.5), 0.1), 0.2, 0.9)
	return _finish(b, 0.1, 0.6)


## Retro robot chirps when a robot is hired.
func _robot() -> PackedFloat32Array:
	var b := _buf(0.5)
	var pitches := [880.0, 1318.5, 987.77, 1567.98]
	for i in pitches.size():
		_add(b, _crush(_osc(pitches[i], 0.07, "square", 0.002, 0.05), 6), i * 0.075, 0.35)
	_add(b, _sweep(300.0, 1200.0, 0.2, "tri", 0.01, 0.1), 0.28, 0.3)
	return _finish(b, 0.12, 0.7)


## Sizzle crackle plus a warm chime: a Toasty (hot food) bonus.
func _toasty() -> PackedFloat32Array:
	var b := _buf(0.6)
	var sizzle := _bp(_noise(0.4, 0.2), 0.35, 0.5)
	for i in 14:
		var at := randf_range(0.0, 0.35)
		_add(sizzle, _hp(_noise(0.006, 0.002), 0.7), at, randf_range(0.4, 1.0))
	_add(b, sizzle, 0.0, 0.55)
	_add(b, _bell(783.99, 0.4, 2.0, 1.2, 0.6), 0.05, 0.6)
	_add(b, _bell(1174.66, 0.4, 2.0, 1.2, 0.6), 0.12, 0.5)
	return _finish(b, 0.12, 0.75)


## Bubble "pop" for popups and menus.
func _popup() -> PackedFloat32Array:
	var b := _buf(0.2)
	_add(b, _sweep(1400.0, 520.0, 0.05, "sine", 0.001, 0.035), 0.0, 0.8)
	_add(b, _sweep(520.0, 784.0, 0.12, "sine", 0.002, 0.07), 0.035, 0.9)
	_add(b, _hp(_noise(0.012, 0.004), 0.6), 0.0, 0.2)
	return _finish(b, 0.06, 0.7)


## Springy "boing" for jump pads.
func _jump() -> PackedFloat32Array:
	var b := _buf(0.55)
	_add(b, _sweep(220.0, 880.0, 0.45, "sine", 0.005, 0.25, 0.05, 14.0), 0.0, 0.9)
	_add(b, _sweep(440.0, 1760.0, 0.3, "tri", 0.005, 0.15, 0.04, 14.0), 0.0, 0.25)
	return _finish(b, 0.1, 0.7)


## Deep, soft impact for landings and the crate hitting the floor.
func _thud() -> PackedFloat32Array:
	var b := _buf(0.4)
	_add(b, _sweep(150.0, 45.0, 0.3, "sine", 0.002, 0.12), 0.0, 1.0)
	_add(b, _lp(_noise(0.12, 0.04), 0.08), 0.0, 0.7)
	_add(b, _bell(330.0, 0.08, 1.5, 0.6, 0.2), 0.0, 0.2)
	return _finish(b, 0.08, 0.85)


## Whoosh, burst and a sparkle cascade with a swelling chord: Mystery Crate.
func _crate_open() -> PackedFloat32Array:
	var b := _buf(1.8)
	# Air whoosh rising into the burst.
	var whoosh := _bp(_noise(0.35, 0.6, 0.06), 0.12, 0.6)
	_add(b, whoosh, 0.0, 0.6)
	_add(b, _lp(_noise(0.25, 0.06), 0.15), 0.05, 0.9)
	_add(b, _sweep(120.0, 50.0, 0.25, "sine", 0.002, 0.1), 0.05, 0.9)
	# Chord swell (C - E - G - C) with bells on top.
	for f: float in [261.63, 329.63, 392.0, 523.25]:
		_add(b, _osc(f, 1.2, "tri", 0.05, 0.6), 0.08, 0.18)
	var notes := [1046.5, 1318.5, 1567.98, 2093.0, 2637.0]
	for i in notes.size():
		_add(b, _bell(notes[i], 0.7, 3.0, 2.0, 1.0), 0.08 + i * 0.05, 0.5)
	_add(b, _shimmer(1.1, 2637.0, 22), 0.15, 0.4)
	return _finish(b, 0.32, 0.9)


# --- Synth building blocks --------------------------------------------------------------

func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Adds `part` into `b` at `at` seconds, scaled by `gain`.
func _add(b: PackedFloat32Array, part: PackedFloat32Array, at: float, gain: float = 1.0) -> void:
	var start := int(at * RATE)
	var n := mini(part.size(), b.size() - start)
	for i in n:
		b[start + i] += part[i] * gain


## Attack then exponential decay (time constant `decay`), with a short fade at the end.
func _env(i: int, n: int, attack: float, decay: float) -> float:
	var t := float(i) / RATE
	var a := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
	var d := exp(-t / maxf(decay, 0.0001))
	var tail := clampf(float(n - i) / (0.004 * RATE), 0.0, 1.0)
	return a * d * tail


func _wave(kind: String, phase: float) -> float:
	var p := fposmod(phase, 1.0)
	match kind:
		"square":
			return 1.0 if p < 0.5 else -1.0
		"saw":
			return 2.0 * p - 1.0
		"tri":
			return 4.0 * absf(p - 0.5) - 1.0
	return sin(TAU * p)


func _osc(freq: float, dur: float, kind: String = "sine", attack: float = 0.005, decay: float = 0.1) -> PackedFloat32Array:
	return _sweep(freq, freq, dur, kind, attack, decay)


## An oscillator gliding exponentially from f0 to f1, with optional vibrato
## (depth as a fraction of the pitch, rate in Hz).
func _sweep(f0: float, f1: float, dur: float, kind: String = "sine", attack: float = 0.005,
		decay: float = 0.1, vib_depth: float = 0.0, vib_rate: float = 0.0) -> PackedFloat32Array:
	var b := _buf(dur)
	var n := b.size()
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := f0 * pow(f1 / f0, t)
		if vib_depth > 0.0:
			f *= 1.0 + vib_depth * sin(TAU * vib_rate * float(i) / RATE)
		elif vib_rate > 0.0:
			f *= 1.0 + 0.015 * sin(TAU * vib_rate * float(i) / RATE)
		phase += f / RATE
		b[i] = _wave(kind, phase) * _env(i, n, attack, decay)
	return b


## FM bell: carrier `freq`, modulator at freq × ratio, modulation index that
## decays faster than the tone (bright strike, mellow ring).
func _bell(freq: float, dur: float, ratio: float, index: float, decay: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var n := b.size()
	for i in n:
		var t := float(i) / RATE
		var idx := index * exp(-t / maxf(decay * 0.35, 0.001))
		var v := sin(TAU * freq * t + idx * sin(TAU * freq * ratio * t))
		v += 0.25 * sin(TAU * freq * 2.0 * t) * exp(-t / maxf(decay * 0.3, 0.001))
		b[i] = v * _env(i, n, 0.001, decay * 0.45)
	return b


## White noise with an exponential decay (and an optional slow attack).
func _noise(dur: float, decay: float, attack: float = 0.001) -> PackedFloat32Array:
	var b := _buf(dur)
	var n := b.size()
	for i in n:
		b[i] = randf_range(-1.0, 1.0) * _env(i, n, attack, decay)
	return b


## One-pole low-pass (0..1 cutoff, higher = brighter).
func _lp(src: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := src.duplicate()
	var y := 0.0
	for i in out.size():
		y += k * (out[i] - y)
		out[i] = y
	return out


func _hp(src: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var low := _lp(src, 1.0 - k)
	var out := src.duplicate()
	for i in out.size():
		out[i] = src[i] - low[i]
	return out


## Band-pass (state-variable filter), centre 0..1, resonance 0..1.
func _bp(src: PackedFloat32Array, centre: float, res: float) -> PackedFloat32Array:
	var out := src.duplicate()
	var low := 0.0
	var band := 0.0
	var f := clampf(centre, 0.01, 0.9)
	var q := 1.0 - clampf(res, 0.0, 0.95)
	for i in out.size():
		var high := src[i] - low - q * band
		band += f * high
		low += f * band
		out[i] = band
	return out


## Bit-crush for retro robot voices.
func _crush(src: PackedFloat32Array, bits: int) -> PackedFloat32Array:
	var steps := float(1 << bits)
	var out := src.duplicate()
	for i in out.size():
		out[i] = round(out[i] * steps) / steps
	return out


## A cascade of tiny high bells at random pentatonic pitches.
func _shimmer(dur: float, top: float, count: int) -> PackedFloat32Array:
	var b := _buf(dur + 0.3)
	var scale := [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0]
	for i in count:
		var f: float = top * float(scale[randi() % scale.size()]) * (0.5 if randf() < 0.4 else 1.0)
		_add(b, _bell(f, 0.25, 2.0, 0.8, 0.22), dur * float(i) / count + randf_range(0.0, 0.03), randf_range(0.15, 0.4))
	return b


## Small Schroeder room reverb, soft saturation and normalising to `peak`.
func _finish(b: PackedFloat32Array, wet: float, peak: float) -> PackedFloat32Array:
	var out := b
	if wet > 0.0:
		out = _reverb(b, wet)
	var m := 0.0
	for v in out:
		m = maxf(m, absf(v))
	if m <= 0.0:
		return out
	for i in out.size():
		out[i] = tanh(out[i] / m * 1.2) / tanh(1.2) * peak
	return out


func _reverb(src: PackedFloat32Array, wet: float) -> PackedFloat32Array:
	var tail := int(0.35 * RATE)
	var dry := src.duplicate()
	dry.resize(src.size() + tail)
	var acc := PackedFloat32Array()
	acc.resize(dry.size())
	for d: int in [1116, 1188, 1277, 1356]:
		var buf := PackedFloat32Array()
		buf.resize(d)
		var idx := 0
		var filt := 0.0
		for i in dry.size():
			var y := buf[idx]
			filt = y * 0.7 + filt * 0.3
			buf[idx] = dry[i] + filt * 0.78
			idx = (idx + 1) % d
			acc[i] += y * 0.25
	for d: int in [556, 441]:
		var buf := PackedFloat32Array()
		buf.resize(d)
		var idx := 0
		for i in acc.size():
			var bv := buf[idx]
			var y := -acc[i] + bv
			buf[idx] = acc[i] + bv * 0.5
			idx = (idx + 1) % d
			acc[i] = y
	for i in dry.size():
		dry[i] = dry[i] + acc[i] * wet
	# Trim silent tail.
	var end := dry.size()
	while end > src.size() and absf(dry[end - 1]) < 0.0005:
		end -= 1
	dry.resize(end)
	return dry


func _write_wav(path: String, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)       # PCM
	f.store_16(1)       # mono
	f.store_32(RATE)
	f.store_32(RATE * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data.size())
	f.store_buffer(data)
	f.close()
