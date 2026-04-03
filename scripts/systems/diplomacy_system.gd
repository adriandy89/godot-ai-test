## Diplomacy — dialogue trees, persuasion checks, faction negotiations.
extends Node

const PERSUASION_BASE_CHANCE := 0.4

@warning_ignore("unused_private_class_variable")
var _dialogue_active := false


func attempt_persuasion(crew_diplomacy_skill: int, difficulty: int) -> bool:
	var chance := PERSUASION_BASE_CHANCE + (crew_diplomacy_skill - difficulty * 10) * 0.01
	chance = clampf(chance, 0.05, 0.95)
	return randf() < chance


func get_best_diplomat() -> CrewData:
	var best: CrewData = null
	var best_score := 0
	for member in GameManager.player_data.crew:
		var crew: CrewData = member as CrewData
		if crew and crew.diplomacy > best_score:
			best_score = crew.diplomacy
			best = crew
	return best


func negotiate_faction_peace(faction_a: String, faction_b: String) -> bool:
	var diplomat := get_best_diplomat()
	if not diplomat:
		EventBus.notification_requested.emit("Necesitas un diplomático en tu tripulación.", "combat")
		return false

	var success := attempt_persuasion(diplomat.diplomacy, 5)
	if success:
		var fac_a: FactionData = DataManager.get_faction(faction_a)
		var fac_b: FactionData = DataManager.get_faction(faction_b)
		if fac_a and fac_b:
			fac_a.relations[faction_b] = mini(fac_a.relations.get(faction_b, 0) + 20, 50)
			fac_b.relations[faction_a] = mini(fac_b.relations.get(faction_a, 0) + 20, 50)
		EventBus.notification_requested.emit("Negociación exitosa entre facciones.", "success")
		diplomat.add_xp(50)
	else:
		EventBus.notification_requested.emit("La negociación fracasó.", "combat")
		diplomat.change_morale(-5)
	return success


func bribe_faction(faction_id: String, amount: int) -> bool:
	if not GameManager.spend_credits(amount):
		return false
	var faction: FactionData = DataManager.get_faction(faction_id)
	if faction:
		var rep_gain: int = maxi(1, int(float(amount) / 100.0))
		faction.modify_reputation(rep_gain)
		EventBus.notification_requested.emit(
			"Soborno aceptado. +%d reputación con %s." % [rep_gain, faction.nombre], "rep"
		)
	return true
