class_name AudioManagerClass
extends Node

## Global Audio Manager for Homebound
## Controls BGM, Ambience, 2D/3D SFX, and dynamic horror layers (chase, heartbeat, reality shift).

# Sound Paths
const SFX_STEP_WOOD: String = "res://assets/audio/06_pemain_stealth/langkah_kayu_walk.mp3"
const SFX_STEP_CONCRETE: String = "res://assets/audio/06_pemain_stealth/langkah_concrete.mp3"
const SFX_STEP_DIRT: String = "res://assets/audio/06_pemain_stealth/langkah_kerikil.mp3"
const SFX_JUMP: String = "res://assets/audio/06_pemain_stealth/lompat_jatuh.mp3"
const SFX_BREATH_SCARED: String = "res://assets/audio/06_pemain_stealth/napas_takut.mp3"
const SFX_HEARTBEAT_SLOW: String = "res://assets/audio/06_pemain_stealth/heartbeat_slow.mp3"
const SFX_HEARTBEAT_FAST: String = "res://assets/audio/06_pemain_stealth/heartbeat_ambience.mp3"

const SFX_KEY_PICKUP: String = "res://assets/audio/04_fragment/fragment_pickup_item_chirp.mp3"
const SFX_DOOR_CREAK_OPEN: String = "res://assets/audio/07_interaksi_puzzle/pintu_creak_open.mp3"
const SFX_DOOR_CREAK_CLOSE: String = "res://assets/audio/07_interaksi_puzzle/pintu_creak_close.mp3"
const SFX_DOOR_KNOCK: String = "res://assets/audio/07_interaksi_puzzle/pintu_knock.mp3"
const SFX_DOOR_SLAM: String = "res://assets/audio/07_interaksi_puzzle/pintu_slam.mp3"
const SFX_DOOR_SLIDING_HEAVY: String = "res://assets/audio/07_interaksi_puzzle/pintu_sliding_heavy.mp3"
const SFX_KAYU_HIT: String = "res://assets/audio/07_interaksi_puzzle/kayu_hit.mp3"
const SFX_CLOCK_MUTER: String = "res://assets/audio/07_interaksi_puzzle/clock_muter.mp3"

const SFX_SHIFT_TO_FORGOTTEN: String = "res://assets/audio/03_memory_shift/shift_ke_forgotten_sweep_darkness.mp3"
const SFX_SHIFT_TO_REMEMBERED: String = "res://assets/audio/03_memory_shift/shift_ke_remembered_fairy_sparkle.mp3"
const SFX_SHIFT_FAIL: String = "res://assets/audio/03_memory_shift/shift_gagal_wrong_bass_buzzer.mp3"
const SFX_SHIFT_PULSE: String = "res://assets/audio/03_memory_shift/shift_denyut_horror_heartbeat.mp3"

const SFX_JUMPSCARE: String = "res://assets/audio/05_eraser/eraser_appear_big_impact.mp3"
const SFX_ERASER_CAUGHT: String = "res://assets/audio/05_eraser/eraser_caught_broken_signal.mp3"
const SFX_ERASER_DRONE: String = "res://assets/audio/05_eraser/eraser_hadir_drone_terror.mp3"
const SFX_ERASER_EXPOSE_HIT: String = "res://assets/audio/05_eraser/eraser_expose_glitch_hit.mp3"
const SFX_ERASER_STOMP: String = "res://assets/audio/05_eraser/eraser_move_golem_stomp.mp3"
const SFX_ERASER_BREATHE: String = "res://assets/audio/05_eraser/eraser_move_demon_breathing.mp3"
const SFX_PORTAL_SOLVED: String = "res://assets/audio/04_fragment/fragment_solved_chime.mp3"

const SFX_UI_CLICK: String = "res://assets/audio/08_ui_menu/ui_select_click.mp3"
const SFX_UI_UNLOCK: String = "res://assets/audio/08_ui_menu/ui_unlock_notification.mp3"
const SFX_UI_CORRECT: String = "res://assets/audio/08_ui_menu/ui_correct_answer.mp3"

const BGM_TITLE: String = "res://assets/audio/01_musik_ambience/title_screen_horror_ambient.mp3"
const BGM_REMEMBERED: String = "res://assets/audio/01_musik_ambience/bgm_remembered_musicbox_cute.mp3"
const BGM_FORGOTTEN: String = "res://assets/audio/01_musik_ambience/bgm_forgotten_musicbox_spooky.mp3"
const BGM_CHASE: String = "res://assets/audio/05_eraser/eraser_chase_haunted_orchestra.mp3"

const AMBIENCE_HOUSE_REMEMBERED: String = "res://assets/audio/02_ambience/rumah_room_tone_loop.mp3"
const AMBIENCE_HOUSE_FORGOTTEN: String = "res://assets/audio/02_ambience/rumah_room_tone_dark.mp3"

# Node Players
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_bgm: AudioStreamPlayer = null
var _current_bgm_path: String = ""

var _ambience_player: AudioStreamPlayer
var _current_ambience_path: String = ""

var _chase_player: AudioStreamPlayer
var _is_chase_active: bool = false
var _saved_bgm_vol_db: float = 0.0

var _heartbeat_player: AudioStreamPlayer
var _concrete_step_player: AudioStreamPlayer

# Cache for AudioStreams
var _cache: Dictionary = {}


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()


func _setup_players() -> void:
	# Music players (for seamless crossfading)
	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmA"
	_bgm_a.bus = &"Music"
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmB"
	_bgm_b.bus = &"Music"
	add_child(_bgm_b)

	# Ambience player
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = &"Ambience"
	add_child(_ambience_player)

	# Chase player
	_chase_player = AudioStreamPlayer.new()
	_chase_player.name = "ChasePlayer"
	_chase_player.bus = &"TheEraser"
	add_child(_chase_player)

	# Heartbeat player
	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "HeartbeatPlayer"
	_heartbeat_player.bus = &"SFX"
	add_child(_heartbeat_player)

	# Continuous concrete footstep loop player (Chapter 2 & Chapter 3)
	_concrete_step_player = AudioStreamPlayer.new()
	_concrete_step_player.name = "ConcreteStepPlayer"
	_concrete_step_player.bus = &"SFX"
	add_child(_concrete_step_player)


func get_stream(stream_or_path: Variant) -> AudioStream:
	if stream_or_path is AudioStream:
		return stream_or_path as AudioStream
	if stream_or_path is String:
		var p: String = stream_or_path as String
		if p.is_empty():
			return null
		if _cache.has(p):
			return _cache[p]
		if ResourceLoader.exists(p):
			var res = load(p)
			if res is AudioStream:
				_cache[p] = res
				return res
	return null


# --- BGM Management ---

func play_bgm(stream_or_path: Variant, fade_sec: float = 1.5, volume_db: float = -14.0) -> void:
	var stream := get_stream(stream_or_path)
	if stream == null:
		return

	var path_str: String = stream_or_path as String if stream_or_path is String else ""
	if _active_bgm != null and _active_bgm.playing and _current_bgm_path == path_str and not path_str.is_empty():
		return

	_current_bgm_path = path_str
	var target_player: AudioStreamPlayer = _bgm_b if _active_bgm == _bgm_a else _bgm_a
	var old_player: AudioStreamPlayer = _active_bgm

	target_player.stream = stream
	target_player.volume_db = -40.0
	target_player.play()

	var tw := create_tween().set_parallel(true)
	tw.tween_property(target_player, "volume_db", volume_db, fade_sec)
	if old_player != null and old_player.playing:
		tw.tween_property(old_player, "volume_db", -40.0, fade_sec)
		tw.chain().tween_callback(old_player.stop)

	_active_bgm = target_player


func stop_bgm(fade_sec: float = 1.0) -> void:
	if _active_bgm != null and _active_bgm.playing:
		var tw := create_tween()
		tw.tween_property(_active_bgm, "volume_db", -40.0, fade_sec)
		tw.tween_callback(_active_bgm.stop)
	_current_bgm_path = ""


# --- Ambience Management ---

func play_ambience(stream_or_path: Variant, fade_sec: float = 2.0, volume_db: float = -16.0) -> void:
	var stream := get_stream(stream_or_path)
	if stream == null:
		return

	var path_str: String = stream_or_path as String if stream_or_path is String else ""
	if _ambience_player.playing and _current_ambience_path == path_str and not path_str.is_empty():
		return

	_current_ambience_path = path_str
	if _ambience_player.playing:
		var tw := create_tween()
		tw.tween_property(_ambience_player, "volume_db", -40.0, fade_sec * 0.5)
		tw.tween_callback(func() -> void:
			_ambience_player.stream = stream
			_ambience_player.volume_db = -40.0
			_ambience_player.play()
			var tw2 := create_tween()
			tw2.tween_property(_ambience_player, "volume_db", volume_db, fade_sec * 0.5)
		)
	else:
		_ambience_player.stream = stream
		_ambience_player.volume_db = -40.0
		_ambience_player.play()
		var tw := create_tween()
		tw.tween_property(_ambience_player, "volume_db", volume_db, fade_sec)


func stop_ambience(fade_sec: float = 1.5) -> void:
	if _ambience_player.playing:
		var tw := create_tween()
		tw.tween_property(_ambience_player, "volume_db", -40.0, fade_sec)
		tw.tween_callback(_ambience_player.stop)
	_current_ambience_path = ""


# --- The Eraser Chase BGM Layer ---

func start_chase(stream_or_path: Variant = BGM_CHASE, fade_sec: float = 0.5) -> void:
	if _is_chase_active:
		return
	_is_chase_active = true

	var stream := get_stream(stream_or_path)
	if stream == null:
		return

	# Duck active BGM
	if _active_bgm != null and _active_bgm.playing:
		_saved_bgm_vol_db = _active_bgm.volume_db
		var tw := create_tween()
		tw.tween_property(_active_bgm, "volume_db", -24.0, fade_sec)

	_chase_player.stream = stream
	_chase_player.volume_db = -30.0
	_chase_player.play()
	var ctw := create_tween()
	ctw.tween_property(_chase_player, "volume_db", -8.0, fade_sec)


func stop_chase(fade_sec: float = 1.5) -> void:
	if not _is_chase_active:
		return
	_is_chase_active = false

	if _chase_player.playing:
		var ctw := create_tween()
		ctw.tween_property(_chase_player, "volume_db", -40.0, fade_sec)
		ctw.tween_callback(_chase_player.stop)

	# Restore active BGM
	if _active_bgm != null and _active_bgm.playing:
		var tw := create_tween()
		tw.tween_property(_active_bgm, "volume_db", _saved_bgm_vol_db, fade_sec)


# --- Heartbeat Effects ---

func play_heartbeat(fast: bool = false) -> void:
	var path := SFX_HEARTBEAT_FAST if fast else SFX_HEARTBEAT_SLOW
	var stream := get_stream(path)
	if stream == null:
		return
	if _heartbeat_player.playing and _heartbeat_player.stream == stream:
		return
	_heartbeat_player.stream = stream
	_heartbeat_player.volume_db = -4.0
	_heartbeat_player.play()


func stop_heartbeat(fade_sec: float = 0.8) -> void:
	if _heartbeat_player.playing:
		var tw := create_tween()
		tw.tween_property(_heartbeat_player, "volume_db", -40.0, fade_sec)
		tw.tween_callback(_heartbeat_player.stop)


# --- One-Shot SFX Emitters ---

func play_sfx(stream_or_path: Variant, volume_db: float = 0.0, pitch_var: float = 0.05, bus: StringName = &"SFX") -> AudioStreamPlayer:
	var stream := get_stream(stream_or_path)
	if stream == null:
		return null

	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = bus
	if pitch_var > 0.0:
		p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	add_child(p)
	p.finished.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
	p.play()
	return p


func play_sfx_3d(stream_or_path: Variant, world_pos: Vector3, volume_db: float = 0.0, max_dist: float = 20.0, pitch_var: float = 0.05, bus: StringName = &"SFX") -> AudioStreamPlayer3D:
	var stream := get_stream(stream_or_path)
	if stream == null:
		return null

	var p3 := AudioStreamPlayer3D.new()
	p3.stream = stream
	p3.volume_db = volume_db
	p3.max_distance = max_dist
	p3.bus = bus
	if pitch_var > 0.0:
		p3.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	add_child(p3)
	p3.global_position = world_pos
	p3.finished.connect(func() -> void:
		if is_instance_valid(p3):
			p3.queue_free()
	)
	p3.play()
	return p3


# --- Convenience Helpers for Common Gameplay Events ---

func play_step_wood(world_pos: Vector3, is_running: bool = false) -> void:
	var vol := -4.0 if is_running else -9.0
	var pitch := randf_range(0.92, 1.08)
	var p := play_sfx_3d(SFX_STEP_WOOD, world_pos, vol, 15.0, 0.0)
	if p:
		p.pitch_scale = pitch


func update_concrete_footstep(active: bool, is_running: bool = false, is_crouching: bool = false) -> void:
	update_footstep_loop(SFX_STEP_CONCRETE, active, is_running, is_crouching)


func update_footstep_loop(stream_path: String, active: bool, is_running: bool = false, is_crouching: bool = false) -> void:
	if _concrete_step_player == null:
		return
	if not active:
		if _concrete_step_player.playing:
			_concrete_step_player.stop()
		return
	var stream := get_stream(stream_path)
	if stream == null:
		return
	if _concrete_step_player.stream != stream:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		_concrete_step_player.stream = stream
	var target_pitch := 1.48 if is_running else (0.78 if is_crouching else 1.0)
	var target_vol := -3.0 if is_running else (-13.5 if is_crouching else -7.0)
	_concrete_step_player.pitch_scale = lerpf(_concrete_step_player.pitch_scale, target_pitch, 0.35)
	_concrete_step_player.volume_db = lerpf(_concrete_step_player.volume_db, target_vol, 0.35)
	if not _concrete_step_player.playing:
		_concrete_step_player.pitch_scale = target_pitch
		_concrete_step_player.volume_db = target_vol
		_concrete_step_player.play()


func stop_concrete_footstep() -> void:
	if _concrete_step_player and _concrete_step_player.playing:
		_concrete_step_player.stop()


func play_door_open(world_pos: Vector3) -> void:
	play_sfx_3d(SFX_DOOR_CREAK_OPEN, world_pos, -2.0, 22.0, 0.04)


func play_door_close(world_pos: Vector3) -> void:
	play_sfx_3d(SFX_DOOR_CREAK_CLOSE, world_pos, -3.0, 22.0, 0.04)


func play_door_knock(world_pos: Vector3) -> void:
	play_sfx_3d(SFX_DOOR_KNOCK, world_pos, 0.0, 25.0, 0.03)


func play_door_slam(world_pos: Vector3) -> void:
	play_sfx_3d(SFX_DOOR_SLAM, world_pos, 2.0, 30.0, 0.02)


func play_key_pickup() -> void:
	play_sfx(SFX_KEY_PICKUP, -3.0, 0.05)


func play_clock_turn(volume_db: float = -12.0) -> void:
	play_sfx(SFX_CLOCK_MUTER, volume_db, 0.03)


func play_jumpscare() -> void:
	play_sfx(SFX_JUMPSCARE, 3.0, 0.0)
	play_sfx(SFX_ERASER_CAUGHT, 0.0, 0.0)
