## Research node in the tech tree.
class_name ResearchData
extends Resource

@export var id := ""
@export var nombre := ""
@export var description := ""
@export var branch := ""  # weapons, defense, engineering, exploration, science
@export var tier := 1  # 1-5
@export var prerequisites: Array[String] = []
@export var cost_credits := 500
@export var cost_materials: Dictionary = {}  # item_id -> quantity
@export var research_time := 60.0  # seconds
@export var unlocks: Array[String] = []  # blueprint_ids or upgrade_ids
@export var passive_bonus: Dictionary = {}  # stat_name -> bonus value
@export var is_researched := false
