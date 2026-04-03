## Global event bus for decoupled communication between systems.
## All game-wide signals are defined here.
extends Node

# --- Player signals ---
signal player_died
signal player_docked(station_data: Resource)
signal player_undocked
signal player_entered_system(system_id: String)
signal player_left_system
signal player_landed(planet_data: Resource)
signal player_took_off
signal player_level_up(new_level: int)
signal player_credits_changed(new_amount: int)
signal player_fuel_changed(new_amount: float)

# --- Combat signals ---
signal combat_started(enemies: Array)
signal combat_ended(result: String) # "victory", "defeat", "fled"
signal enemy_destroyed(enemy_data: Resource)
signal player_ship_damaged(amount: float, source: String)
signal player_ship_healed(amount: float)
signal energy_redistributed(shields: float, weapons: float, engines: float)
signal weapon_fired(weapon_data: Resource, position: Vector2, direction: Vector2)
signal projectile_hit(target: Node, damage: float, type: String)

# --- Crew signals ---
signal crew_hired(crew_member: Resource)
signal crew_fired(crew_member: Resource)
signal crew_died(crew_member: Resource)
signal crew_morale_changed(crew_member: Resource, new_morale: float)
signal crew_assigned(crew_member: Resource, station: String)

# --- Economy signals ---
signal item_bought(item: Resource, quantity: int, price: int)
signal item_sold(item: Resource, quantity: int, price: int)
signal cargo_changed
signal trade_completed

# --- Mission signals ---
signal mission_accepted(mission: Resource)
signal mission_completed(mission: Resource)
signal mission_failed(mission: Resource)
signal mission_updated(mission: Resource, update: String)

# --- Faction signals ---
signal reputation_changed(faction_id: String, new_value: int, delta: int)
signal faction_rank_changed(faction_id: String, new_rank: String)
signal faction_war_started(faction_a: String, faction_b: String)
signal faction_war_ended(faction_a: String, faction_b: String)

# --- Galaxy/World signals ---
signal system_discovered(system_id: String)
signal anomaly_found(anomaly_data: Dictionary)
signal random_event(event_data: Dictionary)
signal time_advanced(hours: int)

# --- UI signals ---
signal notification_requested(text: String, type: String)
signal dialog_requested(dialog_data: Dictionary)
signal screen_fade_requested(fade_in: bool, duration: float)

# --- Save/Load signals ---
signal game_saved
signal game_loaded
signal new_game_started
