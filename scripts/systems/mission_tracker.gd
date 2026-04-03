## Tracks active mission objectives by listening to game events.
extends Node

func _ready() -> void:
	EventBus.player_entered_system.connect(_on_entered_system)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.cargo_changed.connect(_on_cargo_changed)


func _on_entered_system(system_id: String) -> void:
	for mission in GameManager.player_data.active_missions:
		var m: MissionData = mission
		for i in m.objectives.size():
			var obj: Dictionary = m.objectives[i]
			if obj.get("done", false):
				continue
			if obj.get("type", "") == "reach" and obj.get("target", "") == system_id:
				m.update_objective(i, 1)
				EventBus.mission_updated.emit(m, "Llegaste a %s" % system_id)
		_check_completion(m)


func _on_enemy_destroyed(_data: Resource) -> void:
	for mission in GameManager.player_data.active_missions:
		var m: MissionData = mission
		for i in m.objectives.size():
			var obj: Dictionary = m.objectives[i]
			if obj.get("done", false):
				continue
			if obj.get("type", "") == "kill":
				m.update_objective(i, 1)
				EventBus.mission_updated.emit(m, "Objetivo eliminado")
		_check_completion(m)


func _on_cargo_changed() -> void:
	for mission in GameManager.player_data.active_missions:
		var m: MissionData = mission
		for i in m.objectives.size():
			var obj: Dictionary = m.objectives[i]
			if obj.get("done", false):
				continue
			if obj.get("type", "") == "collect":
				var target_id: String = obj.get("target", "")
				var have: int = GameManager.player_data.cargo.get(target_id, 0)
				obj.current = mini(have, obj.quantity)
				if obj.current >= obj.quantity:
					obj.done = true
					EventBus.mission_updated.emit(m, "Recursos recolectados")
		_check_completion(m)


func _check_completion(mission: MissionData) -> void:
	if mission.status != MissionData.MissionStatus.ACTIVE:
		return
	if mission.is_all_complete():
		mission.status = MissionData.MissionStatus.COMPLETED
		GameManager.add_credits(mission.reward_credits)
		GameManager.player_data.add_xp(mission.reward_xp)
		GameManager.player_data.missions_completed_count += 1
		GameManager.player_data.completed_missions.append(mission.id)
		GameManager.player_data.active_missions.erase(mission)

		# Apply reputation rewards
		for faction_id in mission.reward_reputation:
			var faction: FactionData = DataManager.get_faction(faction_id)
			if faction:
				faction.modify_reputation(mission.reward_reputation[faction_id])

		EventBus.mission_completed.emit(mission)
