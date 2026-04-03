## Data resource for a crew member.
class_name CrewData
extends Resource

enum Role {
	PILOTO, ARTILLERO, INGENIERO, MEDICO, NAVEGANTE,
	CIENTIFICO, MERCENARIO, HACKER, COCINERO, DIPLOMATICO
}

@export var id := ""
@export var nombre := ""
@export var portrait_index := 0  # index into astronaut sprites
@export var role: Role = Role.PILOTO
@export var level := 1
@export var xp := 0
@export var xp_next := 100

# Core stats (0-100)
@export var combat := 30
@export var engineering := 30
@export var science := 30
@export var diplomacy := 30
@export var stealth := 30
@export var medicine := 30
@export var piloting := 30
@export var navigation := 30

# State
@export var hp := 100.0
@export var hp_max := 100.0
@export var morale := 75.0  # 0-100
@export var loyalty := 50.0  # 0-100
@export var salary := 50  # credits per game-day
@export var assigned_station := ""  # "", "bridge", "engineering", "medbay", etc.

# Personality
@export var traits: Array[String] = []  # "veterano", "paranoico", "optimista", etc.
@export var faction_affinity := ""  # which faction they lean toward
@export var backstory := ""

# Relationships (crew_id -> value -100 to 100)
var relationships: Dictionary = {}

# Hire info
@export var hire_cost := 200
@export var origin_station := ""
@export var is_unique := false


func get_role_name() -> String:
	match role:
		Role.PILOTO: return "Piloto"
		Role.ARTILLERO: return "Artillero"
		Role.INGENIERO: return "Ingeniero"
		Role.MEDICO: return "Médico"
		Role.NAVEGANTE: return "Navegante"
		Role.CIENTIFICO: return "Científico"
		Role.MERCENARIO: return "Mercenario"
		Role.HACKER: return "Hacker"
		Role.COCINERO: return "Cocinero"
		Role.DIPLOMATICO: return "Diplomático"
	return "Desconocido"


func get_role_bonus() -> float:
	match role:
		Role.PILOTO: return piloting / 100.0
		Role.ARTILLERO: return combat / 100.0
		Role.INGENIERO: return engineering / 100.0
		Role.MEDICO: return medicine / 100.0
		Role.NAVEGANTE: return navigation / 100.0
		Role.CIENTIFICO: return science / 100.0
		Role.MERCENARIO: return combat / 100.0
		Role.HACKER: return stealth / 100.0
		Role.COCINERO: return diplomacy / 100.0 * 0.5 + 0.5  # morale bonus
		Role.DIPLOMATICO: return diplomacy / 100.0
	return 0.5


func add_xp(amount: int) -> bool:
	xp += amount
	if xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = int(xp_next * 1.5)
		_level_up_stats()
		return true
	return false


func _level_up_stats() -> void:
	# Boost primary stat for role
	match role:
		Role.PILOTO: piloting = mini(piloting + 5, 100)
		Role.ARTILLERO: combat = mini(combat + 5, 100)
		Role.INGENIERO: engineering = mini(engineering + 5, 100)
		Role.MEDICO: medicine = mini(medicine + 5, 100)
		Role.NAVEGANTE: navigation = mini(navigation + 5, 100)
		Role.CIENTIFICO: science = mini(science + 5, 100)
		Role.MERCENARIO: combat = mini(combat + 5, 100)
		Role.HACKER: stealth = mini(stealth + 5, 100)
		Role.COCINERO: diplomacy = mini(diplomacy + 3, 100)
		Role.DIPLOMATICO: diplomacy = mini(diplomacy + 5, 100)
	hp_max += 5.0
	hp = hp_max


func change_morale(amount: float) -> void:
	morale = clampf(morale + amount, 0, 100)
	if morale < 20 and loyalty < 30:
		# Risk of mutiny / desertion handled elsewhere
		pass


func has_trait(trait_name: String) -> bool:
	return trait_name in traits


func get_portrait_path() -> String:
	return "res://assets/kenney_space-shooter-extension/PNG/Sprites/Astronauts/spaceAstronauts_%03d.png" % clampi(portrait_index, 1, 18)


func serialize() -> Dictionary:
	return {
		"id": id, "nombre": nombre, "portrait_index": portrait_index,
		"role": role, "level": level, "xp": xp, "xp_next": xp_next,
		"combat": combat, "engineering": engineering, "science": science,
		"diplomacy": diplomacy, "stealth": stealth, "medicine": medicine,
		"piloting": piloting, "navigation": navigation,
		"hp": hp, "hp_max": hp_max, "morale": morale, "loyalty": loyalty,
		"salary": salary, "assigned_station": assigned_station,
		"traits": traits, "faction_affinity": faction_affinity,
		"relationships": relationships,
	}


func deserialize(data: Dictionary) -> void:
	for key in data:
		if key == "relationships":
			relationships = data[key]
		elif key == "traits":
			traits.assign(data[key])
		elif key in self:
			set(key, data[key])
