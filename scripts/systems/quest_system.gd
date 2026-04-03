## Manages scripted questlines with multi-stage progression.
extends Node

var questlines: Dictionary = {}  # questline_id -> Array[MissionData]
var active_questline := ""
var quest_step := 0
var quest_flags: Dictionary = {}  # arbitrary flags for quest logic


func _ready() -> void:
	_init_questlines()
	EventBus.mission_completed.connect(_on_mission_completed)
	EventBus.player_entered_system.connect(_on_entered_system)


func _init_questlines() -> void:
	# === La Señal Ancestral (5 key missions) ===
	questlines["senal_ancestral"] = [
		_make_quest("sa_01", "La Señal Misteriosa",
			"Una señal desconocida se detecta desde el borde de la galaxia. Viaja a Deneb para investigar.",
			MissionData.MissionType.EXPLORACION, "deneb", 300, 100),
		_make_quest("sa_02", "Ruinas Pre-Ancestrales",
			"En Deneb encontraste coordenadas a ruinas antiguas en Epsilon Eridani. Explóralas.",
			MissionData.MissionType.EXPLORACION, "epsilon_eridani", 500, 200),
		_make_quest("sa_03", "El Artefacto Dormido",
			"Las ruinas contenían un artefacto que responde a cristales de energía. Consigue 5 cristales.",
			MissionData.MissionType.MINERIA, "", 800, 300),
		_make_quest("sa_04", "La Amenaza Despierta",
			"El artefacto activó algo. Una señal masiva se detecta en Luyten. Investiga con precaución.",
			MissionData.MissionType.EXPLORACION, "luyten", 1500, 500),
		_make_quest("sa_05", "Confrontación Ancestral",
			"El Titán Ancestral ha despertado. Derrótalo para salvar la galaxia.",
			MissionData.MissionType.ESPECIAL, "epsilon_eridani", 5000, 2000),
	]

	# === Guerra Civil Confederada (4 missions) ===
	questlines["guerra_civil"] = [
		_make_quest("gc_01", "Rumores de Golpe",
			"Hay rumores de un golpe de estado en la Confederación. Viaja a Sirius para informarte.",
			MissionData.MissionType.ESPIONAJE, "sirius", 400, 150),
		_make_quest("gc_02", "Elegir Bando",
			"El golpe ha comenzado. La base de Sirius necesita suministros. Lleva 10 unidades de armas.",
			MissionData.MissionType.TRANSPORTE, "sirius", 800, 300),
		_make_quest("gc_03", "Batalla por Procyon",
			"Las fuerzas rebeldes atacan Procyon. Defiende la estación eliminando 10 atacantes.",
			MissionData.MissionType.DEFENSA, "procyon", 1200, 500),
		_make_quest("gc_04", "Resolución",
			"Viaja a Sol para el acto final de la guerra civil.",
			MissionData.MissionType.ESPECIAL, "sol", 3000, 1000),
	]

	# === El Último Vuelo del Prometheus (4 missions) ===
	questlines["prometheus"] = [
		_make_quest("pr_01", "Leyenda del Prometheus",
			"Un viejo piloto en la cantina menciona el Prometheus. Viaja a Barnard para buscar pistas.",
			MissionData.MissionType.EXPLORACION, "barnard", 300, 100),
		_make_quest("pr_02", "La Caja Negra",
			"En Barnard encontraste parte de la caja negra. La otra mitad está en Ross 128.",
			MissionData.MissionType.EXPLORACION, "ross", 500, 200),
		_make_quest("pr_03", "Coordenadas Descifradas",
			"La caja negra revela coordenadas en Epsilon Eridani. El Prometheus está allí.",
			MissionData.MissionType.EXPLORACION, "epsilon_eridani", 1000, 400),
		_make_quest("pr_04", "Salvamento del Prometheus",
			"Has encontrado el Prometheus. Recupera su tecnología legendaria.",
			MissionData.MissionType.ESPECIAL, "epsilon_eridani", 5000, 1500),
	]

	# === Plaga Estelar (4 missions) ===
	questlines["plaga_estelar"] = [
		_make_quest("pe_01", "Paciente Cero",
			"Reportes de una enfermedad extraña en Altair. Investiga la estación.",
			MissionData.MissionType.EXPLORACION, "altair", 400, 150),
		_make_quest("pe_02", "Buscar la Cura",
			"Necesitas muestras de 3 sistemas: Vega (agua especial), Barnard (datos científicos), Deneb (tecnología ancestral).",
			MissionData.MissionType.EXPLORACION, "vega", 800, 300),
		_make_quest("pe_03", "Sintetizar Antídoto",
			"Tienes los componentes. Viaja a Alpha Centauri donde hay un laboratorio capaz de sintetizar la cura.",
			MissionData.MissionType.TRANSPORTE, "alpha_centauri", 1200, 500),
		_make_quest("pe_04", "Distribuir la Cura",
			"La cura está lista. Distribúyela en Altair antes de que sea tarde.",
			MissionData.MissionType.TRANSPORTE, "altair", 3000, 1000),
	]


func _make_quest(id: String, titulo: String, desc: String, type: MissionData.MissionType,
		target: String, credits: int, xp: int) -> MissionData:
	var m := MissionData.new()
	m.id = id
	m.titulo = titulo
	m.description = desc
	m.mission_type = type
	m.target_system = target
	m.reward_credits = credits
	m.reward_xp = xp
	m.is_procedural = false
	m.difficulty = 3
	if not target.is_empty():
		m.objectives = [{"type": "reach", "target": target, "quantity": 1, "current": 0, "done": false}]
	return m


func start_questline(questline_id: String) -> bool:
	if questline_id not in questlines:
		return false
	if not questlines[questline_id].is_empty():
		active_questline = questline_id
		quest_step = 0
		var mission: MissionData = questlines[questline_id][0]
		mission.status = MissionData.MissionStatus.ACTIVE
		mission.questline_id = questline_id
		mission.questline_step = 0
		GameManager.player_data.active_missions.append(mission)
		EventBus.mission_accepted.emit(mission)
		return true
	return false


func _on_mission_completed(mission: Resource) -> void:
	var m: MissionData = mission as MissionData
	if not m or m.questline_id.is_empty():
		return
	if m.questline_id != active_questline:
		return

	quest_step += 1
	var ql: Array = questlines.get(active_questline, [])
	if quest_step < ql.size():
		# Start next mission in questline
		var next: MissionData = ql[quest_step]
		next.status = MissionData.MissionStatus.ACTIVE
		next.questline_id = active_questline
		next.questline_step = quest_step
		GameManager.player_data.active_missions.append(next)
		EventBus.mission_accepted.emit(next)
		EventBus.notification_requested.emit("Questline: siguiente misión desbloqueada", "mission")
	else:
		# Questline complete
		EventBus.notification_requested.emit(
			"¡Questline completada: %s!" % active_questline.replace("_", " ").capitalize(), "success"
		)
		active_questline = ""
		quest_step = 0


func _on_entered_system(system_id: String) -> void:
	# Auto-start questlines based on system visits and conditions
	if system_id == "deneb" and active_questline.is_empty():
		if GameManager.player_data.level >= 3 and "senal_ancestral" not in _get_completed_questlines():
			EventBus.notification_requested.emit(
				"Se detecta una señal ancestral misteriosa...", "explore"
			)
			start_questline("senal_ancestral")

	elif system_id == "sirius" and active_questline.is_empty():
		if GameManager.player_data.level >= 5 and "guerra_civil" not in _get_completed_questlines():
			EventBus.notification_requested.emit(
				"Tensiones en la Confederación... algo se prepara.", "explore"
			)
			start_questline("guerra_civil")

	elif system_id == "barnard" and active_questline.is_empty():
		if GameManager.player_data.level >= 4 and "prometheus" not in _get_completed_questlines():
			EventBus.notification_requested.emit(
				"Un viejo piloto murmura sobre una nave legendaria...", "explore"
			)
			start_questline("prometheus")

	elif system_id == "altair" and active_questline.is_empty():
		if GameManager.player_data.level >= 6 and "plaga_estelar" not in _get_completed_questlines():
			EventBus.notification_requested.emit(
				"Alertas sanitarias en Altair. Algo anda muy mal.", "combat"
			)
			start_questline("plaga_estelar")


func _get_completed_questlines() -> Array[String]:
	var result: Array[String] = []
	for ql_id in questlines:
		var ql: Array = questlines[ql_id]
		if not ql.is_empty():
			var last: MissionData = ql[ql.size() - 1]
			if last.id in GameManager.player_data.completed_missions:
				result.append(ql_id)
	return result
