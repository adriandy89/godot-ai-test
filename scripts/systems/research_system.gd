## Research / tech-tree system.
## 5 branches x 5 tiers = 25 nodes. Each tier requires the previous tier
## in the same branch. Completing research unlocks blueprints or passive bonuses.
extends Node

var research_nodes: Dictionary = {}  # id -> ResearchData
var _current_research: String = ""
var _research_time_left := 0.0


func _ready() -> void:
	_init_research_tree()


func _process(delta: float) -> void:
	if _current_research == "":
		return
	_research_time_left -= delta
	if _research_time_left <= 0.0:
		_complete_research()


# ---------- Public API ----------


func can_research(id: String) -> bool:
	var node: ResearchData = research_nodes.get(id) as ResearchData
	if node == null:
		return false
	if node.is_researched:
		return false
	# Already researching something
	if _current_research != "":
		return false
	# Prerequisites
	for prereq_id: String in node.prerequisites:
		var prereq: ResearchData = research_nodes.get(prereq_id) as ResearchData
		if prereq == null or not prereq.is_researched:
			return false
	# Credits
	var player: PlayerData = GameManager.player_data
	if player == null:
		return false
	if player.credits < node.cost_credits:
		return false
	# Materials
	for mat_id: String in node.cost_materials:
		var needed: int = int(node.cost_materials[mat_id])
		if not player.has_cargo(mat_id, needed):
			return false
	return true


func start_research(id: String) -> bool:
	if not can_research(id):
		return false
	var node: ResearchData = research_nodes.get(id) as ResearchData
	if node == null:
		return false
	var player: PlayerData = GameManager.player_data
	if player == null:
		return false

	# Spend credits
	GameManager.spend_credits(node.cost_credits)

	# Consume materials
	for mat_id: String in node.cost_materials:
		var needed: int = int(node.cost_materials[mat_id])
		player.remove_cargo(mat_id, needed)
	EventBus.cargo_changed.emit()

	_current_research = id
	_research_time_left = node.research_time
	EventBus.notification_requested.emit(
		"Investigando: %s (%.0fs)" % [node.nombre, node.research_time], "info"
	)
	return true


func is_researched(id: String) -> bool:
	var node: ResearchData = research_nodes.get(id) as ResearchData
	if node == null:
		return false
	return node.is_researched


func get_branch(branch: String) -> Array[ResearchData]:
	var result: Array[ResearchData] = []
	for node_id: String in research_nodes:
		var node: ResearchData = research_nodes[node_id] as ResearchData
		if node and node.branch == branch:
			result.append(node)
	# Sort by tier
	result.sort_custom(func(a: ResearchData, b: ResearchData) -> bool:
		return a.tier < b.tier
	)
	return result


func get_current_research() -> String:
	return _current_research


func get_current_time_left() -> float:
	return _research_time_left


func get_all_branches() -> Array[String]:
	var branches: Array[String] = ["armas", "defensa", "ingenieria", "exploracion", "ciencia"]
	return branches


func get_branch_display_name(branch: String) -> String:
	match branch:
		"armas": return "Armas"
		"defensa": return "Defensa"
		"ingenieria": return "Ingenieria"
		"exploracion": return "Exploracion"
		"ciencia": return "Ciencia"
	return branch.capitalize()


# ---------- Internal ----------


func _complete_research() -> void:
	var node: ResearchData = research_nodes.get(_current_research) as ResearchData
	if node == null:
		_current_research = ""
		return

	node.is_researched = true
	var finished_id: String = _current_research
	_current_research = ""
	_research_time_left = 0.0

	# Unlock blueprints in crafting system
	var crafting_sys: Node = get_tree().root.get_node_or_null("CraftingSystem")
	if crafting_sys and crafting_sys.has_method("learn_blueprint"):
		for unlock_id: String in node.unlocks:
			crafting_sys.learn_blueprint(unlock_id)

	EventBus.notification_requested.emit(
		"Investigacion completa: %s" % node.nombre, "info"
	)
	# Passive bonuses are read by other systems via passive_bonus dictionary


# ---------- Tech tree data ----------


func _init_research_tree() -> void:
	# =====================================================================
	#  BRANCH: ARMAS  (arm_1 .. arm_5)
	# =====================================================================

	_add_node("arm_1", "Balistica Basica", "Desbloquea fabricacion de armas balisticas.",
		"armas", 1, [], 300, {},
		30.0, ["metralleta_craft", "laser_verde_craft"],
		{"weapon_damage": 0.05})

	_add_node("arm_2", "Sistemas de Misiles", "Permite construir lanzamisiles y municion guiada.",
		"armas", 2, ["arm_1"], 600, {"cobre": 2},
		60.0, ["misil_basico_craft", "misil_guiado_ammo"],
		{"missile_damage": 0.10})

	_add_node("arm_3", "Laser de Combate", "Tecnologia de laser rojo de alta potencia.",
		"armas", 3, ["arm_2"], 1200, {"cristal_energia": 3},
		90.0, ["laser_rojo_craft"],
		{"energy_weapon_damage": 0.10})

	_add_node("arm_4", "Armamento Pesado", "Canones pesados y misiles guiados avanzados.",
		"armas", 4, ["arm_3"], 2500, {"titanio": 3, "electronicos": 2},
		120.0, ["canon_pesado_craft", "misil_guiado_craft"],
		{"weapon_damage": 0.10, "fire_rate": 0.05})

	_add_node("arm_5", "Maestria en Armas", "Dominio total de todos los sistemas de armamento.",
		"armas", 5, ["arm_4"], 5000, {"neutronium": 1, "cristal_energia": 5},
		180.0, [],
		{"weapon_damage": 0.15, "accuracy": 0.10})

	# =====================================================================
	#  BRANCH: DEFENSA  (def_1 .. def_5)
	# =====================================================================

	_add_node("def_1", "Blindaje Reforzado", "Permite fabricar placas de blindaje extra.",
		"defensa", 1, [], 300, {},
		30.0, ["blindaje_extra"],
		{"armor": 5.0})

	_add_node("def_2", "Escudos Mejorados", "Mejora los generadores de escudo.",
		"defensa", 2, ["def_1"], 600, {"cristal_energia": 2},
		60.0, ["generador_escudo"],
		{"shield_regen": 0.10})

	_add_node("def_3", "Absorcion de Dano", "Escudos absorben mas dano balistico.",
		"defensa", 3, ["def_2"], 1200, {"titanio": 3, "cobre": 2},
		90.0, [],
		{"shield_max": 0.15, "armor": 5.0})

	_add_node("def_4", "Sobrecarga Defensiva", "Permite sobrecargar escudos temporalmente.",
		"defensa", 4, ["def_3"], 2500, {"cristal_energia": 4, "electronicos": 2},
		120.0, ["shield_overcharge"],
		{"shield_max": 0.10, "shield_regen": 0.10})

	_add_node("def_5", "Fortaleza Movil", "La nave se convierte en una fortaleza.",
		"defensa", 5, ["def_4"], 5000, {"neutronium": 1, "materia_oscura": 1},
		180.0, [],
		{"armor": 15.0, "shield_max": 0.20, "hull_max": 0.10})

	# =====================================================================
	#  BRANCH: INGENIERIA  (ing_1 .. ing_5)
	# =====================================================================

	_add_node("ing_1", "Ampliacion de Carga", "Permite fabricar contenedores de carga extra.",
		"ingenieria", 1, [], 300, {},
		30.0, ["contenedor_cargo"],
		{"cargo_capacity": 10})

	_add_node("ing_2", "Reactores Eficientes", "Mejora la generacion de energia.",
		"ingenieria", 2, ["ing_1"], 600, {"gases_nobles": 2},
		60.0, ["reactor_mejorado", "fuel_cell_bulk"],
		{"energy_regen": 0.10})

	_add_node("ing_3", "Propulsion Ionica", "Motores ionicos para mayor velocidad.",
		"ingenieria", 3, ["ing_2"], 1200, {"gases_nobles": 3, "titanio": 2},
		90.0, ["propulsor_ionico", "repair_kit_elite"],
		{"speed": 0.10, "fuel_efficiency": 0.10})

	_add_node("ing_4", "Ingenieria Avanzada", "Mejoras estructurales a la nave.",
		"ingenieria", 4, ["ing_3"], 2500, {"titanio": 4, "electronicos": 3},
		120.0, [],
		{"repair_efficiency": 0.20, "subsystem_durability": 0.15})

	_add_node("ing_5", "Maestria en Ingenieria", "Dominio total de sistemas mecanicos.",
		"ingenieria", 5, ["ing_4"], 5000, {"neutronium": 2, "nanobots": 2},
		180.0, [],
		{"crafting_speed": 0.25, "energy_regen": 0.15, "fuel_efficiency": 0.15})

	# =====================================================================
	#  BRANCH: EXPLORACION  (exp_1 .. exp_5)
	# =====================================================================

	_add_node("exp_1", "Cartografia Estelar", "Mejores mapas y deteccion de anomalias.",
		"exploracion", 1, [], 300, {},
		30.0, [],
		{"scan_range": 0.15})

	_add_node("exp_2", "Sensores Avanzados", "Permite fabricar sensores de largo alcance.",
		"exploracion", 2, ["exp_1"], 600, {"electronicos": 2},
		60.0, ["sensor_avanzado"],
		{"scan_range": 0.15, "detect_hidden": 0.10})

	_add_node("exp_3", "Navegacion Estelar", "Reduce el coste de combustible al viajar.",
		"exploracion", 3, ["exp_2"], 1200, {"gases_nobles": 3, "electronicos": 2},
		90.0, [],
		{"fuel_efficiency": 0.15, "travel_speed": 0.10})

	_add_node("exp_4", "Tecnologia Furtiva", "Permite fabricar modulos de sigilo.",
		"exploracion", 4, ["exp_3"], 2500, {"materia_oscura": 1, "electronicos": 3},
		120.0, ["modulo_sigilo"],
		{"stealth": 0.20, "evasion": 0.10})

	_add_node("exp_5", "Pionero Galactico", "Maestria en exploracion del cosmos.",
		"exploracion", 5, ["exp_4"], 5000, {"materia_oscura": 2, "cristal_vivo": 1},
		180.0, [],
		{"scan_range": 0.25, "fuel_efficiency": 0.20, "discovery_bonus": 0.30})

	# =====================================================================
	#  BRANCH: CIENCIA  (cie_1 .. cie_5)
	# =====================================================================

	_add_node("cie_1", "Quimica Basica", "Conocimientos quimicos para mezclas simples.",
		"ciencia", 1, [], 300, {},
		30.0, [],
		{"crafting_yield": 0.05})

	_add_node("cie_2", "Cristalografia", "Permite sintetizar cristales de energia.",
		"ciencia", 2, ["cie_1"], 600, {"cristal_energia": 2, "agua": 2},
		60.0, ["cristal_sintetico"],
		{"crafting_yield": 0.05})

	_add_node("cie_3", "Nanomedicina", "Nano-bots aplicados a la medicina.",
		"ciencia", 3, ["cie_2"], 1200, {"nanobots": 1, "medicinas": 3},
		90.0, ["medkit_nano"],
		{"crew_heal_rate": 0.15})

	_add_node("cie_4", "Nanotecnologia", "Produccion artificial de nanobots.",
		"ciencia", 4, ["cie_3"], 2500, {"nanobots": 2, "electronicos": 3},
		120.0, ["nanobots_synth"],
		{"crafting_speed": 0.15, "repair_efficiency": 0.10})

	_add_node("cie_5", "Fisica de Antimateria", "Produccion controlada de antimateria.",
		"ciencia", 5, ["cie_4"], 5000, {"antimateria": 1, "materia_oscura": 2},
		180.0, ["antimateria_craft"],
		{"energy_max": 0.20, "weapon_damage": 0.10, "xp_bonus": 0.15})


func _add_node(id: String, nombre: String, description: String,
		branch: String, tier: int, prerequisites: Array,
		cost_credits: int, cost_materials: Dictionary,
		research_time: float, unlocks: Array,
		passive_bonus: Dictionary) -> void:
	var node := ResearchData.new()
	node.id = id
	node.nombre = nombre
	node.description = description
	node.branch = branch
	node.tier = tier
	node.prerequisites.assign(prerequisites)
	node.cost_credits = cost_credits
	node.cost_materials = cost_materials
	node.research_time = research_time
	node.unlocks.assign(unlocks)
	node.passive_bonus = passive_bonus
	node.is_researched = false
	research_nodes[id] = node
