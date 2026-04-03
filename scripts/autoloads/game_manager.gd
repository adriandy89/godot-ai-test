## Central game state manager. Holds player data, handles save/load.
extends Node

const SAVE_DIR := "user://saves/"
const SAVE_FILE := "save_%d.tres"
const MAX_SAVES := 10

var player_data: PlayerData
var current_system_id := ""
var current_station_id := ""
var game_time_hours := 0
var is_paused := false
var difficulty := 1  # 0=easy, 1=normal, 2=hard

# Settings
var settings := {
	"master_volume": 0.8,
	"sfx_volume": 0.8,
	"music_volume": 0.6,
	"fullscreen": false,
	"vsync": true,
	"screen_shake": true,
	"show_damage_numbers": true,
	"auto_save": true,
}

signal settings_changed


func _ready() -> void:
	_load_settings()
	_ensure_save_dir()


func new_game() -> void:
	player_data = PlayerData.new()
	player_data.initialize_defaults()
	current_system_id = "sol"
	current_station_id = ""
	game_time_hours = 0
	EventBus.new_game_started.emit()


func advance_time(hours: int) -> void:
	game_time_hours += hours
	EventBus.time_advanced.emit(hours)


func add_credits(amount: int) -> void:
	if player_data:
		player_data.credits += amount
		EventBus.player_credits_changed.emit(player_data.credits)


func spend_credits(amount: int) -> bool:
	if not player_data or player_data.credits < amount:
		return false
	player_data.credits -= amount
	EventBus.player_credits_changed.emit(player_data.credits)
	return true


func add_fuel(amount: float) -> void:
	if player_data and player_data.ship:
		player_data.ship.fuel = minf(player_data.ship.fuel + amount, player_data.ship.fuel_max)
		EventBus.player_fuel_changed.emit(player_data.ship.fuel)


func consume_fuel(amount: float) -> bool:
	if not player_data or not player_data.ship:
		return false
	if player_data.ship.fuel < amount:
		return false
	player_data.ship.fuel -= amount
	EventBus.player_fuel_changed.emit(player_data.ship.fuel)
	return true


# --- Save/Load ---

func save_game(slot: int) -> bool:
	if not player_data:
		return false

	var save_data := {
		"player_data": player_data.serialize(),
		"current_system_id": current_system_id,
		"current_station_id": current_station_id,
		"game_time_hours": game_time_hours,
		"difficulty": difficulty,
		"version": ProjectSettings.get_setting("application/config/version", "0.1.0"),
	}

	var path := SAVE_DIR + SAVE_FILE % slot
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("GameManager: Failed to save: " + str(FileAccess.get_open_error()))
		return false

	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()
	EventBus.game_saved.emit()
	return true


func load_game(slot: int) -> bool:
	var path := SAVE_DIR + SAVE_FILE % slot
	if not FileAccess.file_exists(path):
		push_error("GameManager: Save file not found: " + path)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return false

	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error("GameManager: Failed to parse save file")
		return false

	var save_data: Dictionary = json.data

	player_data = PlayerData.new()
	player_data.deserialize(save_data.get("player_data", {}))
	current_system_id = save_data.get("current_system_id", "sol")
	current_station_id = save_data.get("current_station_id", "")
	game_time_hours = save_data.get("game_time_hours", 0)
	difficulty = save_data.get("difficulty", 1)

	EventBus.game_loaded.emit()
	return true


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(SAVE_DIR + SAVE_FILE % slot)


func get_save_info(slot: int) -> Dictionary:
	var path := SAVE_DIR + SAVE_FILE % slot
	if not FileAccess.file_exists(path):
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}

	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}

	var data: Dictionary = json.data
	return {
		"slot": slot,
		"system": data.get("current_system_id", "???"),
		"time": data.get("game_time_hours", 0),
		"version": data.get("version", "???"),
	}


func delete_save(slot: int) -> void:
	var path := SAVE_DIR + SAVE_FILE % slot
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# --- Settings ---

func apply_setting(key: String, value: Variant) -> void:
	settings[key] = value
	match key:
		"master_volume":
			AudioServer.set_bus_volume_db(0, linear_to_db(value))
		"sfx_volume":
			AudioManager.set_sfx_volume(linear_to_db(value))
		"music_volume":
			AudioManager.set_music_volume(linear_to_db(value))
		"fullscreen":
			if value:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			DisplayServer.window_set_vsync_mode(
				DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED
			)
	settings_changed.emit()
	_save_settings()


func _save_settings() -> void:
	var file := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(settings, "\t"))


func _load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var file := FileAccess.open("user://settings.json", FileAccess.READ)
	if not file:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) == OK:
		var data: Dictionary = json.data
		for key in data:
			if key in settings:
				settings[key] = data[key]
		# Apply loaded settings
		for key in settings:
			apply_setting(key, settings[key])


func _ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
