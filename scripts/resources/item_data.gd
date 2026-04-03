## Data resource for items, trade goods, and resources.
class_name ItemData
extends Resource

enum ItemCategory {
	RESOURCE_BASIC,    # Hierro, Cobre, etc.
	RESOURCE_RARE,     # Neutronium, Materia oscura, etc.
	TRADE_GOOD,        # Alimentos, medicinas, electrónicos
	CONTRABAND,        # Ilegal
	WEAPON_MOD,        # Modificaciones de armas
	SHIP_MOD,          # Módulos de nave
	CONSUMABLE,        # Kits de reparación, medkits
	BLUEPRINT,         # Planos de crafting
	QUEST_ITEM,        # Items de misión
	ARTIFACT,          # Reliquias alien
}

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var category: ItemCategory = ItemCategory.RESOURCE_BASIC
@export var icon_path := ""
@export var stack_max := 99
@export var weight := 1.0  # per unit

# Economy
@export var base_price := 100
@export var price_variance := 0.2  # ±20%
@export var is_illegal := false

# Where it's common/rare
@export var common_in: Array[String] = []   # economy types: "minera", "industrial", etc.
@export var rare_in: Array[String] = []
@export var forbidden_in: Array[String] = []

# Crafting
@export var crafting_ingredients: Dictionary = {}  # item_id -> quantity
@export var crafting_time := 0.0  # seconds in game time
@export var required_tech := ""  # tech tree id needed


func get_category_name() -> String:
	match category:
		ItemCategory.RESOURCE_BASIC: return "Recurso Básico"
		ItemCategory.RESOURCE_RARE: return "Recurso Raro"
		ItemCategory.TRADE_GOOD: return "Bien Comercial"
		ItemCategory.CONTRABAND: return "Contrabando"
		ItemCategory.WEAPON_MOD: return "Mod de Arma"
		ItemCategory.SHIP_MOD: return "Módulo de Nave"
		ItemCategory.CONSUMABLE: return "Consumible"
		ItemCategory.BLUEPRINT: return "Plano"
		ItemCategory.QUEST_ITEM: return "Item de Misión"
		ItemCategory.ARTIFACT: return "Artefacto"
	return "Desconocido"


func get_price_at(economy_type: String, supply_modifier := 1.0) -> int:
	var price := float(base_price)
	if economy_type in common_in:
		price *= 0.7
	elif economy_type in rare_in:
		price *= 1.5
	price *= supply_modifier
	price *= randf_range(1.0 - price_variance, 1.0 + price_variance)
	return maxi(1, int(price))


func serialize() -> Dictionary:
	return {"id": id, "nombre": nombre, "category": category}


func deserialize(data: Dictionary) -> void:
	for key in data:
		if key in self:
			set(key, data[key])
