## Manages all audio playback: SFX and music with pooling.
extends Node

const SFX_POOL_SIZE := 16
const MUSIC_FADE_DURATION := 1.0

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _music_player: AudioStreamPlayer
var _music_player_fade: AudioStreamPlayer
var _sfx_bus := "SFX"
var _music_bus := "Music"

# Preloaded sound cache
var _sound_cache: Dictionary = {}


func _ready() -> void:
	# Create SFX pool
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = _sfx_bus
		add_child(player)
		_sfx_pool.append(player)

	# Create music players
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = _music_bus
	add_child(_music_player)

	_music_player_fade = AudioStreamPlayer.new()
	_music_player_fade.bus = _music_bus
	add_child(_music_player_fade)


func play_sfx(path: String, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := _get_stream(path)
	if not stream:
		return

	var player := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % SFX_POOL_SIZE

	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func play_sfx_random(paths: Array[String], volume_db := 0.0, pitch_variation := 0.0) -> void:
	if paths.is_empty():
		return
	var path: String = paths[randi() % paths.size()]
	var pitch := 1.0 + randf_range(-pitch_variation, pitch_variation)
	play_sfx(path, volume_db, pitch)


func play_music(path: String, volume_db := 0.0) -> void:
	var stream := _get_stream(path)
	if not stream:
		return

	if _music_player.playing:
		# Crossfade
		_music_player_fade.stream = _music_player.stream
		_music_player_fade.volume_db = _music_player.volume_db
		_music_player_fade.play(_music_player.get_playback_position())

		var tween := create_tween()
		tween.tween_property(_music_player_fade, "volume_db", -40.0, MUSIC_FADE_DURATION)
		tween.tween_callback(_music_player_fade.stop)

	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()


func stop_music(fade := true) -> void:
	if not _music_player.playing:
		return
	if fade:
		var tween := create_tween()
		tween.tween_property(_music_player, "volume_db", -40.0, MUSIC_FADE_DURATION)
		tween.tween_callback(_music_player.stop)
	else:
		_music_player.stop()


func set_sfx_volume(volume_db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_sfx_bus), volume_db)


func set_music_volume(volume_db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_music_bus), volume_db)


func preload_sounds(paths: Array[String]) -> void:
	for path in paths:
		_get_stream(path)


func _get_stream(path: String) -> AudioStream:
	if path in _sound_cache:
		return _sound_cache[path]

	if not ResourceLoader.exists(path):
		push_error("AudioManager: Sound not found: " + path)
		return null

	var stream := load(path) as AudioStream
	_sound_cache[path] = stream
	return stream
