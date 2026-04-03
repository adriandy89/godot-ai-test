## Blueprint for crafting items.
class_name BlueprintData
extends Resource

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var result_item_id := ""
@export var result_quantity := 1
@export var ingredients: Dictionary = {}  # item_id -> quantity needed
@export var required_tech := ""  # research id needed
@export var crafting_time := 5.0  # seconds
@export var category := "consumable"  # weapon, consumable, module, ammo
