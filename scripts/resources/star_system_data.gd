## Data resource for a star system in the galaxy map.
class_name StarSystemData
extends Resource

enum EconomyType { MINERA, INDUSTRIAL, AGRICOLA, TECH, MILITAR, TURISTICA, PIRATA, CIENTIFICA }
enum DangerLevel { SEGURO, BAJO, MEDIO, ALTO, EXTREMO }

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var position := Vector2.ZERO  # position on galaxy map
@export var star_color := Color.YELLOW

# Properties
@export var economy: EconomyType = EconomyType.INDUSTRIAL
@export var danger: DangerLevel = DangerLevel.BAJO
@export var controlling_faction := ""
@export var population := 1000

# Connections to other systems
@export var connections: Array[String] = []  # system_ids
@export var fuel_cost: Dictionary = {}  # system_id -> fuel cost to travel

# Points of interest
@export var planets: Array[Dictionary] = []
# { "name": "", "type": "habitable/desert/toxic/ice/volcanic/gas_giant", "has_surface": true, "sprite_index": 0 }

@export var stations: Array[Dictionary] = []
# { "name": "", "id": "", "faction": "", "services": ["trade", "repair", "missions", "cantina"] }

@export var asteroid_fields: Array[Dictionary] = []
# { "name": "", "position": Vector2, "richness": 0.5, "danger": 0.3 }

@export var anomalies: Array[Dictionary] = []
# { "name": "", "type": "wormhole/distortion/artifact/signal", "discovered": false }

# State
@export var is_discovered := false
@export var is_visited := false

# Events
@export var active_events: Array[String] = []  # event_ids


func get_economy_name() -> String:
	match economy:
		EconomyType.MINERA: return "Minera"
		EconomyType.INDUSTRIAL: return "Industrial"
		EconomyType.AGRICOLA: return "Agrícola"
		EconomyType.TECH: return "Tecnológica"
		EconomyType.MILITAR: return "Militar"
		EconomyType.TURISTICA: return "Turística"
		EconomyType.PIRATA: return "Pirata"
		EconomyType.CIENTIFICA: return "Científica"
	return "Desconocida"


func get_danger_name() -> String:
	match danger:
		DangerLevel.SEGURO: return "Seguro"
		DangerLevel.BAJO: return "Bajo"
		DangerLevel.MEDIO: return "Medio"
		DangerLevel.ALTO: return "Alto"
		DangerLevel.EXTREMO: return "Extremo"
	return "Desconocido"


func get_danger_color() -> Color:
	match danger:
		DangerLevel.SEGURO: return Color.GREEN
		DangerLevel.BAJO: return Color.CYAN
		DangerLevel.MEDIO: return Color.YELLOW
		DangerLevel.ALTO: return Color.ORANGE
		DangerLevel.EXTREMO: return Color.RED
	return Color.WHITE


func get_fuel_cost_to(system_id: String) -> float:
	return fuel_cost.get(system_id, 999.0)


func serialize() -> Dictionary:
	return {
		"id": id, "is_discovered": is_discovered, "is_visited": is_visited,
		"active_events": active_events,
	}


func deserialize(data: Dictionary) -> void:
	is_discovered = data.get("is_discovered", false)
	is_visited = data.get("is_visited", false)
	active_events = data.get("active_events", [])
