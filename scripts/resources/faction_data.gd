## Data resource for faction definitions.
class_name FactionData
extends Resource

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var color := Color.WHITE
@export var icon_path := ""

# Disposition toward player
@export var reputation := 0  # -100 to 100

# Faction personality
@export var aggressiveness := 0.5  # 0-1, how likely to attack
@export var trade_willingness := 0.5  # 0-1
@export var territory_control: Array[String] = []  # system_ids

# Relations with other factions: faction_id -> value (-100 to 100)
@export var relations: Dictionary = {}

# Rank thresholds and names
@export var ranks: Array[Dictionary] = [
	{"min": -100, "max": -50, "name": "KOS", "tag": "kos"},
	{"min": -50, "max": -20, "name": "Hostil", "tag": "hostile"},
	{"min": -20, "max": 0, "name": "Desconfiado", "tag": "distrustful"},
	{"min": 0, "max": 20, "name": "Neutral", "tag": "neutral"},
	{"min": 20, "max": 50, "name": "Respetado", "tag": "respected"},
	{"min": 50, "max": 80, "name": "Aliado", "tag": "allied"},
	{"min": 80, "max": 101, "name": "Héroe", "tag": "hero"},
]

# Benefits per rank tag
@export var rank_benefits: Dictionary = {
	"respected": "Descuento 10% en comercio",
	"allied": "Acceso a misiones especiales, descuento 20%",
	"hero": "Tech exclusiva, inmunidad en territorio, descuento 30%",
}

# Penalties
@export var rank_penalties: Dictionary = {
	"hostile": "Patrullas atacan si te detectan",
	"kos": "Kill on sight - todas las naves atacan",
}


func get_rank() -> Dictionary:
	for rank in ranks:
		if reputation >= rank.min and reputation < rank.max:
			return rank
	return ranks[3]  # neutral default


func get_rank_name() -> String:
	return get_rank().get("name", "Neutral")


func get_rank_tag() -> String:
	return get_rank().get("tag", "neutral")


func is_hostile() -> bool:
	return reputation < -20


func is_kos() -> bool:
	return reputation < -50


func is_allied() -> bool:
	return reputation >= 50


## Returns [old_reputation, new_reputation, old_rank_tag, new_rank_tag]
func modify_reputation(delta: int) -> Array:
	var old := reputation
	reputation = clampi(reputation + delta, -100, 100)
	var old_rank := ""
	for rank in ranks:
		if old >= rank.min and old < rank.max:
			old_rank = rank.tag
			break
	return [old, reputation, old_rank, get_rank_tag()]


func get_trade_discount() -> float:
	match get_rank_tag():
		"hero": return 0.30
		"allied": return 0.20
		"respected": return 0.10
		_: return 0.0


func serialize() -> Dictionary:
	return {"id": id, "reputation": reputation}


func deserialize(data: Dictionary) -> void:
	reputation = data.get("reputation", 0)
