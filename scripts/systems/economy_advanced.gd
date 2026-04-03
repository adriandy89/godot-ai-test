## Advanced economy — price fluctuation, supply/demand, trade routes.
extends Node

# Price history per station: station_id -> {item_id -> Array[int] (last 10 prices)}
var price_history: Dictionary = {}
# Supply levels per station: station_id -> {item_id -> float (0.5 = abundant, 2.0 = scarce)}
var supply_levels: Dictionary = {}
# Discovered trade routes: [{from_station, to_station, item_id, profit_margin}]
var trade_routes: Array[Dictionary] = []

var _tick_timer := 0.0
const TICK_INTERVAL := 30.0  # Price update every 30 game-seconds


func _ready() -> void:
	_init_supply_levels()


func _process(delta: float) -> void:
	_tick_timer += delta
	if _tick_timer >= TICK_INTERVAL:
		_tick_timer = 0.0
		_update_prices()


func _init_supply_levels() -> void:
	for sys_id in DataManager.galaxy:
		var sys: StarSystemData = DataManager.galaxy[sys_id]
		for station in sys.stations:
			var station_id: String = station.get("id", "")
			if station_id.is_empty():
				continue
			supply_levels[station_id] = {}
			price_history[station_id] = {}
			for item_id in DataManager.items:
				# Base supply based on economy type
				var base_supply := 1.0
				var item: ItemData = DataManager.items[item_id]
				var economy: String = sys.get_economy_name().to_lower()
				if economy in item.common_in:
					base_supply = 0.6
				elif economy in item.rare_in:
					base_supply = 1.6
				supply_levels[station_id][item_id] = base_supply
				price_history[station_id][item_id] = []


func _update_prices() -> void:
	var time := GameManager.game_time_hours
	for station_id in supply_levels:
		for item_id in supply_levels[station_id]:
			# Sine wave fluctuation + random noise
			var base: float = supply_levels[station_id][item_id]
			var wave := sin(time * 0.1 + item_id.hash() * 0.01) * 0.15
			var noise := randf_range(-0.05, 0.05)
			supply_levels[station_id][item_id] = clampf(base + wave + noise, 0.3, 2.5)

			# Record price history
			var item: ItemData = DataManager.get_item(item_id)
			if item:
				var price: int = get_price_at_station(item_id, station_id)
				var history: Array = price_history[station_id].get(item_id, [])
				history.append(price)
				if history.size() > 10:
					history.pop_front()
				price_history[station_id][item_id] = history


func get_price_at_station(item_id: String, station_id: String) -> int:
	var item: ItemData = DataManager.get_item(item_id)
	if not item:
		return 0
	var supply: float = supply_levels.get(station_id, {}).get(item_id, 1.0)
	return maxi(1, int(item.base_price * supply))


func get_sell_price_at_station(item_id: String, station_id: String) -> int:
	return int(get_price_at_station(item_id, station_id) * 0.8)


func discover_trade_route(from_station: String, to_station: String, item_id: String) -> void:
	for route in trade_routes:
		if route.from_station == from_station and route.to_station == to_station and route.item_id == item_id:
			return  # Already known

	var buy_price: int = get_price_at_station(item_id, from_station)
	var sell_price: int = get_sell_price_at_station(item_id, to_station)
	var margin: float = (sell_price - buy_price) / maxf(buy_price, 1.0)

	if margin > 0.2:  # Only track profitable routes
		trade_routes.append({
			"from_station": from_station, "to_station": to_station,
			"item_id": item_id, "profit_margin": margin,
		})
		var item: ItemData = DataManager.get_item(item_id)
		if item:
			EventBus.notification_requested.emit(
				"Ruta comercial descubierta: %s (%.0f%% margen)" % [item.nombre, margin * 100], "loot"
			)


func get_best_routes(limit := 5) -> Array[Dictionary]:
	var sorted := trade_routes.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary): return a.profit_margin > b.profit_margin)
	return sorted.slice(0, limit)
