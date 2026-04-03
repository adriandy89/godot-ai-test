## Data resource for mission definitions.
class_name MissionData
extends Resource

enum MissionType {
	TRANSPORTE, ESCOLTA, BOUNTY, EXPLORACION, CONTRABANDO,
	RESCATE, ESPIONAJE, DEFENSA, MINERIA, ESPECIAL
}

enum MissionStatus { AVAILABLE, ACTIVE, COMPLETED, FAILED, EXPIRED }

@export var id := ""
@export var titulo := ""
@export var description := ""
@export var mission_type: MissionType = MissionType.TRANSPORTE
@export var status: MissionStatus = MissionStatus.AVAILABLE

# Requirements
@export var min_level := 1
@export var required_faction := ""
@export var required_reputation := 0
@export var required_ship_class := -1  # -1 = any

# Objectives
@export var objectives: Array[Dictionary] = []
# Each objective: { "type": "deliver/kill/scan/reach/collect", "target": "", "quantity": 1, "current": 0, "done": false }

# Rewards
@export var reward_credits := 500
@export var reward_xp := 100
@export var reward_items: Dictionary = {}  # item_id -> quantity
@export var reward_reputation: Dictionary = {}  # faction_id -> delta

# Location
@export var origin_system := ""
@export var origin_station := ""
@export var target_system := ""
@export var target_station := ""

# Time
@export var time_limit_hours := 0  # 0 = no limit
@export var accepted_at_hour := 0
@export var is_urgent := false

# Difficulty (1-5)
@export var difficulty := 1

# For procedural generation
@export var is_procedural := true
@export var questline_id := ""  # empty = standalone
@export var questline_step := 0

# Dialog/narrative
@export var briefing_text := ""
@export var completion_text := ""
@export var failure_text := ""
@export var npc_name := ""


func get_type_name() -> String:
	match mission_type:
		MissionType.TRANSPORTE: return "Transporte"
		MissionType.ESCOLTA: return "Escolta"
		MissionType.BOUNTY: return "Caza de Recompensas"
		MissionType.EXPLORACION: return "Exploración"
		MissionType.CONTRABANDO: return "Contrabando"
		MissionType.RESCATE: return "Rescate"
		MissionType.ESPIONAJE: return "Espionaje"
		MissionType.DEFENSA: return "Defensa"
		MissionType.MINERIA: return "Minería"
		MissionType.ESPECIAL: return "Especial"
	return "Desconocida"


func update_objective(index: int, progress: int) -> bool:
	if index >= objectives.size():
		return false
	objectives[index].current = mini(
		objectives[index].current + progress,
		objectives[index].quantity
	)
	if objectives[index].current >= objectives[index].quantity:
		objectives[index].done = true
	return is_all_complete()


func is_all_complete() -> bool:
	for obj in objectives:
		if not obj.get("done", false):
			return false
	return true


func is_expired(current_hour: int) -> bool:
	if time_limit_hours <= 0:
		return false
	return (current_hour - accepted_at_hour) >= time_limit_hours


func get_progress_text() -> String:
	var done := 0
	for obj in objectives:
		if obj.get("done", false):
			done += 1
	return "%d/%d objetivos" % [done, objectives.size()]


func serialize() -> Dictionary:
	return {
		"id": id, "titulo": titulo, "mission_type": mission_type,
		"status": status, "objectives": objectives,
		"reward_credits": reward_credits, "reward_xp": reward_xp,
		"origin_system": origin_system, "target_system": target_system,
		"accepted_at_hour": accepted_at_hour,
	}


func deserialize(data: Dictionary) -> void:
	for key in data:
		if key in self:
			set(key, data[key])
