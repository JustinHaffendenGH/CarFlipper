class_name EngineSynth
extends Node
## Real-time multi-layer engine audio controller backed by real recorded
## 44.1 kHz 16-bit mono WAV stems (see res://sounds/engines/CREDITS.txt).
##
## Features:
##   - Equal-power 4-band RPM crossfade (idle / rpm_low / rpm_mid / rpm_high)
##     keeping pitch-shift tight so authentic engine formants stay natural.
##   - Sequential crank_start -> crank_loop crossfade (no double-starter phasing)
##     -> catch_flare -> running state machine.
##   - Optional mech_clatter / turbo_whine overlays only if present in audio bank.
##   - Correct idle RPM mapping (ignition_minigame sends _rpm_norm = 0.13 for idle).
##   - Fault audio integration (exhaust_backbox blow, glow_plug slow crank, misfires).
##   - Every .wav stem in res://sounds/engines/<vehicle>/ is 1:1 swappable.

const IDLE_NORM_REF := 0.13
const SILENT_DB := -80.0
const CRANK_XFADE_SEC := 0.08

const PROFILES := {
	"van": {
		"name": "2.8L Turbo-Diesel Panel Van",
		"idle_rpm": 860.0,
		"max_rpm": 4400.0,
		"anchors": [860.0, 1580.0, 1971.0, 3068.0],
		"exhaust_base_db": -1.5,
		"mech_idle_db": SILENT_DB,
		"mech_high_db": SILENT_DB,
		"turbo_max_db": SILENT_DB,
		"crank_db": -1.5,
		"flare_db": -1.0,
	},
	"hatchback": {
		"name": "1.0L Petrol City Car",
		"idle_rpm": 850.0,
		"max_rpm": 6000.0,
		"anchors": [850.0, 1800.0, 3300.0, 4800.0],
		"exhaust_base_db": -3.0,
		"mech_idle_db": SILENT_DB,
		"mech_high_db": SILENT_DB,
		"turbo_max_db": SILENT_DB,
		"crank_db": -2.5,
		"flare_db": -1.5,
	},
	"sedan": {
		"name": "2.0L Petrol Saloon",
		"idle_rpm": 860.0,
		"max_rpm": 5800.0,
		"anchors": [860.0, 2015.0, 2932.0, 4163.0],
		"exhaust_base_db": -2.5,
		"mech_idle_db": SILENT_DB,
		"mech_high_db": SILENT_DB,
		"turbo_max_db": SILENT_DB,
		"crank_db": -3.5,
		"flare_db": -3.0,
	},
	"coupe": {
		"name": "2.4L Sport Coupe",
		"idle_rpm": 750.0,
		"max_rpm": 6800.0,
		"anchors": [750.0, 1800.0, 3400.0, 4600.0],
		"exhaust_base_db": -1.5,
		"mech_idle_db": SILENT_DB,
		"mech_high_db": SILENT_DB,
		"turbo_max_db": SILENT_DB,
		"crank_db": -2.0,
		"flare_db": -1.0,
	},
}

const BAND_KEYS := ["idle", "rpm_low", "rpm_mid", "rpm_high"]

# Players
var _band_players: Array[AudioStreamPlayer] = []
var _mech_player: AudioStreamPlayer = null
var _turbo_player: AudioStreamPlayer = null
var _crank_start_player: AudioStreamPlayer = null
var _crank_loop_player: AudioStreamPlayer = null
var _flare_player: AudioStreamPlayer = null
var _shutoff_player: AudioStreamPlayer = null
var _ev_player: AudioStreamPlayer = null

# State
var _profile_key: String = "hatchback"
var _prof: Dictionary = PROFILES["hatchback"]
var _is_ev: bool = false
var _bank: Dictionary = {}

var _mode: String = "off" # "off", "cranking", "running", "dyno"
var _rpm: float = 0.0
var _rpm_norm: float = 0.0
var _throttle: float = 0.0
var _rough: bool = false
var _hard_start: bool = false
var _exhaust_fault: bool = false
var _glow_plug_fault: bool = false

var _crank_fade: float = 0.0
var _crank_elapsed: float = 0.0
var _crank_loop_started: bool = false
var _run_fade: float = 0.0
var _misfire_t: float = 0.0
var _misfire_dip: float = 0.0
var _flare_active: bool = false

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = SILENT_DB
	add_child(p)
	return p

func _ensure_players() -> void:
	if _band_players.is_empty():
		for _i in range(4):
			_band_players.append(_make_player())
	if not is_instance_valid(_mech_player):
		_mech_player = _make_player()
	if not is_instance_valid(_turbo_player):
		_turbo_player = _make_player()
	if not is_instance_valid(_crank_start_player):
		_crank_start_player = _make_player()
	if not is_instance_valid(_crank_loop_player):
		_crank_loop_player = _make_player()
	if not is_instance_valid(_flare_player):
		_flare_player = _make_player()
	if not is_instance_valid(_shutoff_player):
		_shutoff_player = _make_player()
	if not is_instance_valid(_ev_player):
		_ev_player = _make_player()

func _ready() -> void:
	_ensure_players()
	_apply_bank_streams()

func configure(profile: String, is_ev: bool, audio_bank: Dictionary = {}) -> void:
	_ensure_players()
	stop_all()
	_is_ev = is_ev
	_profile_key = profile if PROFILES.has(profile) else "hatchback"
	_prof = PROFILES[_profile_key]
	if audio_bank.is_empty():
		_bank = Global.load_engine_audio("ev" if is_ev else _profile_key)
	else:
		_bank = audio_bank
	_apply_bank_streams()

func set_faults(faults: Dictionary) -> void:
	_exhaust_fault = bool(faults.get("exhaust_fault", false))
	_glow_plug_fault = bool(faults.get("glow_plug_fault", false))

func _apply_bank_streams() -> void:
	if _is_ev:
		_ev_player.stream = _bank.get("drive", null)
		return
	for i in range(4):
		_band_players[i].stream = _bank.get(BAND_KEYS[i], null)
	_mech_player.stream = _bank.get("mech_clatter", null)
	_turbo_player.stream = _bank.get("turbo_whine", null)
	_crank_start_player.stream = _bank.get("crank_start", null)
	_crank_loop_player.stream = _bank.get("crank_loop", null)
	_flare_player.stream = _bank.get("catch_flare", null)
	_shutoff_player.stream = _bank.get("shutoff", null)

func trigger_solenoid() -> void:
	if Global.mute_sfx or _is_ev:
		return
	_ensure_players()
	_crank_elapsed = 0.0
	_crank_fade = 0.0
	_crank_loop_started = false
	if _crank_start_player.stream:
		_crank_start_player.volume_db = float(_prof["crank_db"])
		_crank_start_player.pitch_scale = 0.85 if _glow_plug_fault else (0.88 if _hard_start else 1.0)
		_crank_start_player.play()

func trigger_catch_flare() -> void:
	if Global.mute_sfx or _is_ev:
		return
	_ensure_players()
	_crank_fade = 0.0
	_crank_elapsed = 0.0
	_crank_loop_started = false
	_crank_start_player.stop()
	_crank_loop_player.stop()
	_flare_active = true
	_run_fade = 0.05
	if _flare_player.stream:
		_flare_player.volume_db = float(_prof["flare_db"]) + (3.0 if _exhaust_fault else 0.0)
		_flare_player.pitch_scale = 1.0
		_flare_player.play()

func trigger_shutoff() -> void:
	_ensure_players()
	_mode = "off"
	_crank_fade = 0.0
	_crank_elapsed = 0.0
	_crank_loop_started = false
	_run_fade = 0.0
	_flare_active = false
	_misfire_dip = 0.0
	_stop_running_players()
	if is_instance_valid(_crank_start_player) and _crank_start_player.playing:
		_crank_start_player.stop()
	if is_instance_valid(_crank_loop_player) and _crank_loop_player.playing:
		_crank_loop_player.stop()
	if is_instance_valid(_flare_player) and _flare_player.playing:
		_flare_player.stop()
	if Global.mute_sfx or _is_ev:
		return
	if is_instance_valid(_shutoff_player) and _shutoff_player.stream:
		_shutoff_player.volume_db = float(_prof["exhaust_base_db"]) + (2.5 if _exhaust_fault else 0.0)
		_shutoff_player.pitch_scale = 1.0
		_shutoff_player.play()

func set_state(mode: String, rpm_norm: float, throttle: float, rough: bool, hard_start: bool) -> void:
	_ensure_players()
	var prev_mode := _mode
	_mode = mode
	_rough = rough
	_hard_start = hard_start
	_rpm_norm = clampf(rpm_norm, 0.0, 1.0)
	_throttle = clampf(throttle, 0.0, 1.0)

	# Correct mapping: ignition_minigame sends _rpm_norm = 0.13 at idle!
	var idle_rpm: float = float(_prof["idle_rpm"])
	var max_rpm: float = float(_prof["max_rpm"])
	if _rpm_norm >= IDLE_NORM_REF:
		var eff_norm := clampf((_rpm_norm - IDLE_NORM_REF) / (1.0 - IDLE_NORM_REF), 0.0, 1.0)
		_rpm = lerpf(idle_rpm, max_rpm, eff_norm)
	else:
		_rpm = lerpf(idle_rpm * 0.55, idle_rpm, _rpm_norm / IDLE_NORM_REF)

	if Global.mute_sfx or mode == "off":
		if prev_mode != "off":
			stop_all()
		return

	if mode == "cranking" and prev_mode != "cranking":
		_stop_running_players()
		_run_fade = 0.0
		_crank_fade = 0.0
		_crank_elapsed = 0.0
		_crank_loop_started = false
		_flare_active = false
		if not _is_ev:
			var crank_pitch := 0.85 if _glow_plug_fault else (0.88 if _hard_start else 1.0)
			if _crank_start_player.stream:
				if not _crank_start_player.playing:
					_crank_start_player.volume_db = float(_prof["crank_db"])
					_crank_start_player.pitch_scale = crank_pitch
					_crank_start_player.play()
				if _crank_loop_player.playing:
					_crank_loop_player.stop()
			elif _crank_loop_player.stream:
				_crank_loop_started = true
				_crank_fade = 1.0
				_crank_loop_player.pitch_scale = crank_pitch
				_crank_loop_player.volume_db = float(_prof["crank_db"])
				_crank_loop_player.play()
	elif (mode == "running" or mode == "dyno") and prev_mode == "off":
		# Direct transition into running (e.g. EV READY or resuming)
		_run_fade = 0.0
		_crank_fade = 0.0

func _stop_running_players() -> void:
	for p in _band_players:
		if is_instance_valid(p) and p.playing:
			p.stop()
	if is_instance_valid(_mech_player) and _mech_player.playing:
		_mech_player.stop()
	if is_instance_valid(_turbo_player) and _turbo_player.playing:
		_turbo_player.stop()
	if is_instance_valid(_ev_player) and _ev_player.playing:
		_ev_player.stop()

func stop_all() -> void:
	_mode = "off"
	_crank_fade = 0.0
	_crank_elapsed = 0.0
	_crank_loop_started = false
	_run_fade = 0.0
	_flare_active = false
	_misfire_dip = 0.0
	_stop_running_players()
	if is_instance_valid(_crank_start_player) and _crank_start_player.playing:
		_crank_start_player.stop()
	if is_instance_valid(_crank_loop_player) and _crank_loop_player.playing:
		_crank_loop_player.stop()
	if is_instance_valid(_flare_player) and _flare_player.playing:
		_flare_player.stop()
	if is_instance_valid(_shutoff_player) and _shutoff_player.playing:
		_shutoff_player.stop()

func _process(delta: float) -> void:
	if Global.mute_sfx or _mode == "off":
		return
	_ensure_players()

	if _is_ev:
		_update_ev_mix(delta)
		return

	if _mode == "cranking":
		# Sequential crank_start -> crank_loop crossfade so two starters never double-layer
		_crank_elapsed += delta
		var crank_pitch := 0.85 if _glow_plug_fault else (0.88 if _hard_start else 1.0)
		var crank_base_db := float(_prof["crank_db"])
		var start_len := (_crank_start_player.stream.get_length() / maxf(0.1, crank_pitch)) if _crank_start_player.stream else 0.0
		var xfade_at := maxf(0.0, start_len - CRANK_XFADE_SEC)

		if not _crank_loop_started and _crank_elapsed >= xfade_at and _crank_loop_player.stream:
			_crank_loop_started = true
			_crank_fade = 0.0
			_crank_loop_player.pitch_scale = crank_pitch
			_crank_loop_player.volume_db = SILENT_DB
			_crank_loop_player.play()

		if _crank_loop_started:
			_crank_fade = minf(1.0, _crank_fade + delta / CRANK_XFADE_SEC)
			var g_in := sin(_crank_fade * PI * 0.5)
			var g_out := cos(_crank_fade * PI * 0.5)
			if _crank_loop_player.stream:
				if not _crank_loop_player.playing:
					_crank_loop_player.play()
				_crank_loop_player.pitch_scale = crank_pitch
				_crank_loop_player.volume_db = linear_to_db(maxf(0.0001, g_in)) + crank_base_db
			if _crank_start_player.playing:
				if g_out <= 0.01:
					_crank_start_player.stop()
				else:
					_crank_start_player.volume_db = linear_to_db(maxf(0.0001, g_out)) + crank_base_db
		elif _crank_start_player.stream:
			_crank_start_player.pitch_scale = crank_pitch
			_crank_start_player.volume_db = crank_base_db
		return

	# Running / dyno mode
	_run_fade = minf(1.0, _run_fade + delta / 0.09)
	var fade_db := linear_to_db(maxf(0.0001, _run_fade))

	# Rough-idle periodic cylinder misfire stumble
	var wobble_pitch := 1.0
	if _rough:
		_misfire_t += delta
		var wave := sin(_misfire_t * 14.5) * cos(_misfire_t * 5.7)
		var target_dip := -4.5 if wave > 0.62 else 0.0
		_misfire_dip = lerpf(_misfire_dip, target_dip, minf(1.0, delta * 24.0))
		wobble_pitch = 1.0 + sin(_misfire_t * 9.3) * 0.028
	else:
		_misfire_dip = lerpf(_misfire_dip, 0.0, minf(1.0, delta * 12.0))

	var anchors: Array = _prof["anchors"]
	var idle_rpm: float = float(anchors[0])
	var max_rpm: float = float(_prof["max_rpm"])
	var eff_norm := clampf((_rpm - idle_rpm) / maxf(1.0, max_rpm - idle_rpm), 0.0, 1.0)

	# Find the two bracketing anchor bands (i, i+1) for equal-power crossfade
	var low_idx := 0
	var high_idx := 0
	var u := 0.0
	if _rpm <= float(anchors[0]):
		low_idx = 0
		high_idx = 0
		u = 0.0
	elif _rpm >= float(anchors[3]):
		low_idx = 3
		high_idx = 3
		u = 0.0
	else:
		for i in range(3):
			var a0: float = float(anchors[i])
			var a1: float = float(anchors[i + 1])
			if _rpm >= a0 and _rpm <= a1:
				low_idx = i
				high_idx = i + 1
				u = (_rpm - a0) / maxf(1.0, a1 - a0)
				break

	var exhaust_db: float = float(_prof["exhaust_base_db"]) + _throttle * 3.0 + (3.5 if _exhaust_fault else 0.0) + _misfire_dip + fade_db

	for i in range(4):
		var p := _band_players[i]
		if not p.stream:
			continue
		var band_gain := 0.0
		if low_idx == high_idx:
			band_gain = 1.0 if i == low_idx else 0.0
		elif i == low_idx:
			band_gain = cos(u * PI * 0.5)
		elif i == high_idx:
			band_gain = sin(u * PI * 0.5)

		if band_gain > 0.008:
			if not p.playing:
				p.play()
			var anchor_rpm: float = float(anchors[i])
			p.pitch_scale = clampf((_rpm / maxf(1.0, anchor_rpm)) * wobble_pitch, 0.68, 1.42)
			p.volume_db = exhaust_db + linear_to_db(band_gain)
		else:
			p.volume_db = SILENT_DB
			if p.playing:
				p.stop()

	# Optional mechanical/clatter overlay (only plays if a stem exists in the bank)
	var mech_idle_db: float = float(_prof["mech_idle_db"])
	if _mech_player.stream and mech_idle_db > -60.0:
		if not _mech_player.playing:
			_mech_player.play()
		var mech_db := lerpf(mech_idle_db, float(_prof["mech_high_db"]), eff_norm)
		_mech_player.pitch_scale = clampf((_rpm / maxf(1.0, idle_rpm)) * wobble_pitch, 0.72, 2.35)
		_mech_player.volume_db = mech_db + _misfire_dip * 0.65 + fade_db
	elif _mech_player.playing:
		_mech_player.stop()

	# Optional turbocharger compressor whine stem (van under boost/load)
	var turbo_max_db: float = float(_prof["turbo_max_db"])
	if _turbo_player.stream and turbo_max_db > -60.0:
		var spool := clampf((_throttle * 0.55 + eff_norm * 0.75) - 0.12, 0.0, 1.0)
		if spool > 0.02:
			if not _turbo_player.playing:
				_turbo_player.play()
			_turbo_player.pitch_scale = lerpf(0.72, 1.55, spool)
			_turbo_player.volume_db = lerpf(-34.0, turbo_max_db, spool) + fade_db
		else:
			_turbo_player.volume_db = SILENT_DB
			if _turbo_player.playing:
				_turbo_player.stop()

	# Stop flare player cleanly once finished (AudioStreamPlayer auto-stops on non-looped WAV)
	if _flare_active and not _flare_player.playing:
		_flare_active = false

func _update_ev_mix(delta: float) -> void:
	if not _ev_player.stream:
		return
	_run_fade = minf(1.0, _run_fade + delta / 0.08)
	var fade_db := linear_to_db(maxf(0.0001, _run_fade))
	if not _ev_player.playing:
		_ev_player.play()
	var t := clampf(_rpm_norm, 0.0, 1.0)
	_ev_player.pitch_scale = lerpf(0.65, 2.10, t)
	_ev_player.volume_db = lerpf(-26.0, -6.0, clampf(t * 1.15, 0.0, 1.0)) + fade_db
