## Crafting system — manages blueprints and crafting operations.
## Consumes materials from player cargo, produces items over time.
extends Node

# Database of blueprints: id -> BlueprintData
var blueprints: Dictionary = {}
# Player's known blueprints
var known_blueprints: Array[String] = []
# Currently crafting: {blueprint_id, time_remaining}
var _crafting_queue: Array[Dictionary] = []


func _ready() -> void:
	_init_blueprints()


func _process(delta: float) -> void:
	_process_queue(delta)


# ---------- Public API ----------


func can_craft(blueprint_id: String) -> bool:
	if blueprint_id not in known_blueprints:
		return false
	var bp: BlueprintData = blueprints.get(blueprint_id) as BlueprintData
	if bp == null:
		return false
	# Check required tech
	if bp.required_tech != "":
		var research_sys: Node = get_tree().root.get_node_or_null("ResearchSystem")
		if research_sys and research_sys.has_method("is_researched"):
			var researched: bool = research_sys.is_researched(bp.required_tech)
			if not researched:
				return false
	# Check materials
	var player: PlayerData = GameManager.player_data
	if player == null:
		return false
	for mat_id: String in bp.ingredients:
		var needed: int = int(bp.ingredients[mat_id])
		if not player.has_cargo(mat_id, needed):
			return false
	return true


func craft(blueprint_id: String) -> bool:
	if not can_craft(blueprint_id):
		return false
	var bp: BlueprintData = blueprints.get(blueprint_id) as BlueprintData
	if bp == null:
		return false
	var player: PlayerData = GameManager.player_data
	if player == null:
		return false

	# Consume materials
	for mat_id: String in bp.ingredients:
		var needed: int = int(bp.ingredients[mat_id])
		player.remove_cargo(mat_id, needed)
	EventBus.cargo_changed.emit()

	# Add to queue
	var entry: Dictionary = {
		"blueprint_id": blueprint_id,
		"time_remaining": bp.crafting_time,
	}
	_crafting_queue.append(entry)
	EventBus.notification_requested.emit(
		"Fabricando: %s (%.0fs)" % [bp.nombre, bp.crafting_time], "info"
	)
	return true


func learn_blueprint(blueprint_id: String) -> void:
	if blueprint_id in known_blueprints:
		return
	if blueprint_id not in blueprints:
		return
	known_blueprints.append(blueprint_id)
	var bp: BlueprintData = blueprints.get(blueprint_id) as BlueprintData
	if bp:
		EventBus.notification_requested.emit(
			"Plano aprendido: %s" % bp.nombre, "info"
		)


func get_known_blueprints() -> Array[BlueprintData]:
	var result: Array[BlueprintData] = []
	for bp_id: String in known_blueprints:
		var bp: BlueprintData = blueprints.get(bp_id) as BlueprintData
		if bp:
			result.append(bp)
	return result


func get_queue() -> Array[Dictionary]:
	return _crafting_queue


# ---------- Internal ----------


func _process_queue(delta: float) -> void:
	if _crafting_queue.is_empty():
		return

	var completed: Array[int] = []
	for i: int in range(_crafting_queue.size()):
		_crafting_queue[i]["time_remaining"] = float(_crafting_queue[i]["time_remaining"]) - delta
		if float(_crafting_queue[i]["time_remaining"]) <= 0.0:
			completed.append(i)

	# Complete in reverse order so indices stay valid
	completed.reverse()
	for idx: int in completed:
		var entry: Dictionary = _crafting_queue[idx]
		var bp_id: String = str(entry["blueprint_id"])
		_crafting_queue.remove_at(idx)
		_complete_craft(bp_id)


func _complete_craft(blueprint_id: String) -> void:
	var bp: BlueprintData = blueprints.get(blueprint_id) as BlueprintData
	if bp == null:
		return
	var player: PlayerData = GameManager.player_data
	if player == null:
		return

	if bp.category == "weapon":
		# Weapon blueprints unlock the weapon — nothing goes to cargo
		EventBus.notification_requested.emit(
			"Arma fabricada: %s" % bp.nombre, "info"
		)
	else:
		# Add result items to cargo
		var added: bool = player.add_cargo(bp.result_item_id, bp.result_quantity)
		if not added:
			# Cargo full — drop on the ground conceptually; notify player
			EventBus.notification_requested.emit(
				"Sin espacio en bodega para %s!" % bp.nombre, "warning"
			)
			return
		EventBus.cargo_changed.emit()

	EventBus.notification_requested.emit(
		"Fabricación completa: %s x%d" % [bp.nombre, bp.result_quantity], "info"
	)


# ---------- Blueprint database ----------


func _init_blueprints() -> void:
	# ===== CONSUMABLES =====

	_add_bp("repair_kit_adv", "Kit Reparación Avanzado",
		"Tres kits de reparación a partir de hierro y nanobots.",
		"repair_kit", 3, {"hierro": 3, "nanobots": 1}, "", 8.0, "consumable")

	_add_bp("shield_booster_craft", "Amplificador de Escudo",
		"Restauradores de escudo hechos con cristales y titanio.",
		"shield_booster", 2, {"cristal_energia": 2, "titanio": 1}, "", 10.0, "consumable")

	_add_bp("emp_grenade_craft", "Granada EMP",
		"Granadas electromagnéticas improvisadas.",
		"emp_grenade", 2, {"cobre": 3, "electronicos": 1}, "", 7.0, "consumable")

	_add_bp("fuel_cell_craft", "Celda de Combustible",
		"Celdas de combustible refinadas de gases y agua.",
		"fuel_cell", 5, {"gases_nobles": 2, "agua": 1}, "", 6.0, "consumable")

	_add_bp("medkit_craft", "Botiquín de Campo",
		"Botiquines fabricados con polímeros y medicinas.",
		"medkit", 3, {"polimeros": 2, "medicinas": 1}, "", 5.0, "consumable")

	_add_bp("repair_kit_elite", "Kit Reparación Elite",
		"Kit de reparación de máxima calidad con nanobots.",
		"repair_kit", 5, {"titanio": 2, "nanobots": 2, "hierro": 1}, "ing_3", 12.0, "consumable")

	_add_bp("fuel_cell_bulk", "Celdas de Combustible a Granel",
		"Producción en masa de celdas de combustible.",
		"fuel_cell", 10, {"gases_nobles": 4, "agua": 3, "polimeros": 1}, "ing_2", 15.0, "consumable")

	_add_bp("shield_overcharge", "Sobrecarga de Escudo",
		"Amplificadores de escudo con materia oscura.",
		"shield_booster", 4, {"cristal_energia": 3, "materia_oscura": 1}, "def_4", 18.0, "consumable")

	_add_bp("medkit_nano", "Nano-Botiquín",
		"Botiquín con nanobots para curación acelerada.",
		"medkit", 5, {"nanobots": 2, "medicinas": 2, "agua": 1}, "cie_3", 14.0, "consumable")

	# ===== AMMO =====

	_add_bp("misil_ammo_craft", "Munición de Misiles",
		"Cabezas de misil estándar.",
		"misil_basico", 5, {"hierro": 2, "electronicos": 1, "gases_nobles": 1}, "", 10.0, "ammo")

	_add_bp("misil_guiado_ammo", "Munición de Misiles Guiados",
		"Misiles con sistema de guiado avanzado.",
		"misil_guiado", 3, {"electronicos": 2, "cristal_energia": 1, "cobre": 2}, "arm_2", 12.0, "ammo")

	# ===== WEAPONS =====

	_add_bp("laser_verde_craft", "Láser Tóxico",
		"Un láser corrosivo construido con cristales de energía.",
		"laser_verde", 1, {"cristal_energia": 3, "cobre": 2}, "arm_1", 20.0, "weapon")

	_add_bp("laser_rojo_craft", "Láser de Combate",
		"Láser militar de alta potencia.",
		"laser_rojo", 1, {"cristal_energia": 5, "titanio": 3, "electronicos": 2}, "arm_3", 30.0, "weapon")

	_add_bp("metralleta_craft", "Ametralladora Cinética",
		"Cañón de proyectiles de alta cadencia.",
		"metralleta", 1, {"hierro": 4, "cobre": 3}, "", 15.0, "weapon")

	_add_bp("canon_pesado_craft", "Cañón Pesado",
		"Artillería de calibre grueso.",
		"canon_pesado", 1, {"titanio": 5, "hierro": 4, "electronicos": 3}, "arm_4", 35.0, "weapon")

	_add_bp("misil_basico_craft", "Lanzamisiles Estándar",
		"Sistema lanzamisiles montable.",
		"misil_basico", 1, {"hierro": 3, "electronicos": 2, "gases_nobles": 1}, "arm_2", 25.0, "weapon")

	_add_bp("misil_guiado_craft", "Lanzamisiles Guiado",
		"Sistema de misiles con rastreo térmico.",
		"misil_guiado", 1, {"electronicos": 4, "cristal_energia": 2, "titanio": 2}, "arm_4", 40.0, "weapon")

	# ===== MODULES =====

	_add_bp("blindaje_extra", "Blindaje Reforzado",
		"Placas de blindaje adicional para el casco.",
		"blindaje_extra", 1, {"titanio": 4, "hierro": 3}, "def_1", 20.0, "module")

	_add_bp("generador_escudo", "Generador de Escudo Mk2",
		"Generador de escudo mejorado.",
		"generador_escudo", 1, {"cristal_energia": 4, "electronicos": 2, "cobre": 2}, "def_2", 25.0, "module")

	_add_bp("reactor_mejorado", "Reactor Mejorado",
		"Reactor de energía de mayor rendimiento.",
		"reactor_mejorado", 1, {"cristal_energia": 3, "gases_nobles": 2, "titanio": 1}, "ing_2", 22.0, "module")

	_add_bp("sensor_avanzado", "Sensor Avanzado",
		"Mejora la detección y el alcance de sensores.",
		"sensor_avanzado", 1, {"electronicos": 3, "cristal_energia": 2}, "exp_2", 18.0, "module")

	_add_bp("propulsor_ionico", "Propulsor Iónico",
		"Motor de iones para mayor velocidad y eficiencia.",
		"propulsor_ionico", 1, {"gases_nobles": 3, "titanio": 2, "electronicos": 1}, "ing_3", 28.0, "module")

	_add_bp("modulo_sigilo", "Módulo de Sigilo",
		"Reduce la firma del sensor de la nave.",
		"modulo_sigilo", 1, {"materia_oscura": 1, "electronicos": 3, "polimeros": 2}, "exp_4", 35.0, "module")

	_add_bp("contenedor_cargo", "Contenedor de Carga Extra",
		"Amplía la capacidad de carga de la nave.",
		"contenedor_cargo", 1, {"hierro": 5, "polimeros": 3}, "ing_1", 15.0, "module")

	# ===== RARE / SPECIAL =====

	_add_bp("cristal_sintetico", "Cristal de Energía Sintético",
		"Cristal de energía artificial, inferior pero funcional.",
		"cristal_energia", 2, {"cobre": 3, "gases_nobles": 2, "agua": 1}, "cie_2", 20.0, "consumable")

	_add_bp("nanobots_synth", "Nanobots Sintéticos",
		"Nanobots básicos producidos artificialmente.",
		"nanobots", 1, {"electronicos": 3, "titanio": 1, "polimeros": 2}, "cie_4", 30.0, "consumable")

	_add_bp("antimateria_craft", "Antimateria Estabilizada",
		"Producción controlada de antimateria. Extremadamente peligroso.",
		"antimateria", 1, {"materia_oscura": 2, "cristal_energia": 3, "gases_nobles": 2}, "cie_5", 60.0, "consumable")

	# Default known blueprints — basic ones the player starts with
	learn_blueprint("repair_kit_adv")
	learn_blueprint("fuel_cell_craft")
	learn_blueprint("medkit_craft")
	learn_blueprint("metralleta_craft")
	learn_blueprint("misil_ammo_craft")


func _add_bp(id: String, nombre: String, description: String,
		result_item_id: String, result_quantity: int,
		ingredients: Dictionary, required_tech: String,
		crafting_time: float, category: String) -> void:
	var bp := BlueprintData.new()
	bp.id = id
	bp.nombre = nombre
	bp.description = description
	bp.result_item_id = result_item_id
	bp.result_quantity = result_quantity
	bp.ingredients = ingredients
	bp.required_tech = required_tech
	bp.crafting_time = crafting_time
	bp.category = category
	blueprints[id] = bp
