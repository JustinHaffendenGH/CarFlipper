class_name ProceduralSfx
extends RefCounted

static func _make_wav(samples: PackedFloat32Array, mix_rate: int = 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav

static func build_all() -> Dictionary:
	var sr := 22050
	var bank: Dictionary = {}
	# Lift hydraulic whir/hum (0.40s)
	var lift_s := PackedFloat32Array()
	lift_s.resize(int(sr * 0.40))
	for i in range(lift_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.40 - t) / 0.08)
		lift_s[i] = (sin(TAU * (105.0 + t * 22.0) * t) * 0.30 + sin(TAU * 210.0 * t) * 0.14) * env
	bank["lift_sound"] = _make_wav(lift_s, sr)

	# Hood metallic latch clunk (0.16s)
	var hood_s := PackedFloat32Array()
	hood_s.resize(int(sr * 0.16))
	for i in range(hood_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(185.0, 72.0, minf(1.0, t / 0.12))
		var env := exp(-t * 24.0)
		hood_s[i] = sin(TAU * freq * t) * 0.45 * env
	bank["hood_sound"] = _make_wav(hood_s, sr)

	# Two-tone notification chime (0.24s)
	var chime_s := PackedFloat32Array()
	chime_s.resize(int(sr * 0.24))
	for i in range(chime_s.size()):
		var t := float(i) / float(sr)
		var freq := 1046.5 if t < 0.10 else 1318.5
		var local_t := t if t < 0.10 else (t - 0.10)
		var env := minf(1.0, local_t / 0.01) * exp(-local_t * 14.0)
		chime_s[i] = sin(TAU * freq * t) * 0.28 * env
	bank["chime_sound"] = _make_wav(chime_s, sr)

	# Soft liquid trickle tick (0.16s)
	var fluid_s := PackedFloat32Array()
	fluid_s.resize(int(sr * 0.16))
	var prev_n := 0.0
	for i in range(fluid_s.size()):
		var t := float(i) / float(sr)
		var raw_n := sin(float(i) * 1.91) * cos(float(i) * 0.73)
		prev_n = lerpf(prev_n, raw_n, 0.22)
		var env := sin((t / 0.16) * PI)
		fluid_s[i] = (prev_n * 0.26 + sin(TAU * (420.0 + sin(t * 48.0) * 110.0) * t) * 0.12) * env
	bank["fluid_sound"] = _make_wav(fluid_s, sr)

	# Short buzz/scrape error (0.18s)
	var err_s := PackedFloat32Array()
	err_s.resize(int(sr * 0.18))
	for i in range(err_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 12.0)
		err_s[i] = (sin(TAU * 155.0 * t) * 0.28 + sin(TAU * 218.0 * t) * 0.22) * env
	bank["error_sound"] = _make_wav(err_s, sr)

	# Crisp ratchet click (0.045s)
	var rat_s := PackedFloat32Array()
	rat_s.resize(int(sr * 0.045))
	for i in range(rat_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 95.0)
		var click := (1.0 if i < 6 else 0.0) * 0.35
		rat_s[i] = (click + sin(TAU * 2400.0 * t) * 0.28 + sin(TAU * 3800.0 * t) * 0.18) * env
	bank["ratchet_sound"] = _make_wav(rat_s, sr)

	# Metallic bolt pop into magnetic tray (0.11s)
	var pop_s := PackedFloat32Array()
	pop_s.resize(int(sr * 0.11))
	for i in range(pop_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(520.0, 980.0, minf(1.0, t / 0.09))
		var env := minf(1.0, t / 0.005) * exp(-t * 28.0)
		pop_s[i] = (sin(TAU * freq * t) * 0.35 + sin(TAU * freq * 1.9 * t) * 0.14) * env
	bank["bolt_pop_sound"] = _make_wav(pop_s, sr)

	# Damped metallic part clunk (0.15s)
	var clunk_s := PackedFloat32Array()
	clunk_s.resize(int(sr * 0.15))
	for i in range(clunk_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(140.0, 58.0, minf(1.0, t / 0.12))
		var env := exp(-t * 22.0)
		clunk_s[i] = (sin(TAU * freq * t) * 0.52 + sin(TAU * (freq * 2.4) * t) * 0.18) * env
	bank["part_clunk_sound"] = _make_wav(clunk_s, sr)

	# Torque wrench double metallic click-click (0.14s)
	var tq_s := PackedFloat32Array()
	tq_s.resize(int(sr * 0.14))
	for i in range(tq_s.size()):
		var t := float(i) / float(sr)
		var e1 := exp(-t * 85.0)
		var e2 := exp(-maxf(0.0, t - 0.055) * 90.0) if t >= 0.055 else 0.0
		tq_s[i] = (sin(TAU * 1950.0 * t) * 0.32 + sin(TAU * 3100.0 * t) * 0.22) * (e1 + e2 * 0.85)
	bank["torque_click_sound"] = _make_wav(tq_s, sr)

	# Plastic connector clip snap (0.08s)
	var clip_s := PackedFloat32Array()
	clip_s.resize(int(sr * 0.08))
	for i in range(clip_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(1600.0, 900.0, minf(1.0, t / 0.06))
		var env := exp(-t * 52.0)
		clip_s[i] = (sin(TAU * freq * t) * 0.34 + sin(TAU * freq * 0.5 * t) * 0.16) * env
	bank["plug_clip_sound"] = _make_wav(clip_s, sr)

	# Electrical spark crackle + buzz (0.16s)
	var spk_s := PackedFloat32Array()
	spk_s.resize(int(sr * 0.16))
	for i in range(spk_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 16.0)
		var noise := sin(float(i) * 12.9898) * cos(float(i) * 78.233)
		spk_s[i] = (noise * 0.34 + sin(TAU * 180.0 * t) * 0.22) * env
	bank["spark_sound"] = _make_wav(spk_s, sr)

	# Starter motor cranking (0.72s)
	var st_s := PackedFloat32Array()
	st_s.resize(int(sr * 0.72))
	for i in range(st_s.size()):
		var t := float(i) / float(sr)
		var pulse := pow(maxf(0.0, sin(TAU * 4.2 * t)), 2.2)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.72 - t) / 0.08)
		st_s[i] = (sin(TAU * (92.0 + pulse * 48.0) * t) * 0.36 + sin(TAU * 230.0 * t) * 0.16) * (0.28 + pulse * 0.72) * env
	bank["starter_sound"] = _make_wav(st_s, sr)

	# Smooth engine idle purr (0.58s)
	var idl_s := PackedFloat32Array()
	idl_s.resize(int(sr * 0.58))
	for i in range(idl_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.05) * minf(1.0, (0.58 - t) / 0.08)
		var chug := 0.72 + 0.28 * sin(TAU * 14.0 * t)
		idl_s[i] = (sin(TAU * 62.0 * t) * 0.34 + sin(TAU * 124.0 * t) * 0.18 + sin(TAU * 186.0 * t) * 0.06) * chug * env
	bank["engine_idle_sound"] = _make_wav(idl_s, sr)

	# Rough/misfiring engine idle (0.56s)
	var rgh_s := PackedFloat32Array()
	rgh_s.resize(int(sr * 0.56))
	for i in range(rgh_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.56 - t) / 0.08)
		var stumble := 0.25 if (t > 0.16 and t < 0.26) else (0.78 + 0.22 * sin(TAU * 11.0 * t))
		rgh_s[i] = (sin(TAU * (52.0 + sin(t * 23.0) * 10.0) * t) * 0.36 + sin(TAU * 145.0 * t) * 0.16) * stumble * env
	bank["engine_rough_sound"] = _make_wav(rgh_s, sr)

	# EV READY modern chime + soft inverter tone (0.48s)
	var ev_s := PackedFloat32Array()
	ev_s.resize(int(sr * 0.48))
	for i in range(ev_s.size()):
		var t := float(i) / float(sr)
		var freq := 587.3 if t < 0.14 else 880.0
		var local_t := t if t < 0.14 else (t - 0.14)
		var chime_env := minf(1.0, local_t / 0.01) * exp(-local_t * 9.0)
		var inv_env := minf(1.0, t / 0.06) * minf(1.0, (0.48 - t) / 0.12)
		ev_s[i] = sin(TAU * freq * t) * 0.20 * chime_env + sin(TAU * (320.0 + t * 180.0) * t) * 0.10 * inv_env
	bank["ev_ready_sound"] = _make_wav(ev_s, sr)
	return bank
