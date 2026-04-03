## Manages all static game data: items, ships, weapons, factions, galaxy.
## Acts as a database you can query by ID.
extends Node

# Databases
var items: Dictionary = {}       # id -> ItemData
var ship_templates: Dictionary = {}  # id -> ShipData
var weapon_templates: Dictionary = {}  # id -> WeaponData
var factions: Dictionary = {}    # id -> FactionData
var galaxy: Dictionary = {}      # id -> StarSystemData
var crew_templates: Dictionary = {} # id -> CrewData (unique named NPCs)

var _initialized := false


func _ready() -> void:
	_init_items()
	_init_weapons()
	_init_ships()
	_init_factions()
	_init_galaxy()
	_initialized = true


# --- Query helpers ---

func get_item(id: String) -> ItemData:
	return items.get(id)

func get_ship_template(id: String) -> ShipData:
	return ship_templates.get(id)

func get_weapon_template(id: String) -> WeaponData:
	return weapon_templates.get(id)

func get_faction(id: String) -> FactionData:
	return factions.get(id)

func get_system(id: String) -> StarSystemData:
	return galaxy.get(id)

func get_systems_connected_to(system_id: String) -> Array[StarSystemData]:
	var sys := get_system(system_id)
	if not sys:
		return []
	var result: Array[StarSystemData] = []
	for conn_id in sys.connections:
		var s := get_system(conn_id)
		if s:
			result.append(s)
	return result


# --- Item Database ---

func _init_items() -> void:
	_add_item("hierro", "Hierro", ItemData.ItemCategory.RESOURCE_BASIC, 50,
		"Metal básico muy utilizado en construcción.", ["minera", "industrial"], ["tech"])
	_add_item("cobre", "Cobre", ItemData.ItemCategory.RESOURCE_BASIC, 60,
		"Conductor eléctrico esencial.", ["minera"], ["agricola"])
	_add_item("titanio", "Titanio", ItemData.ItemCategory.RESOURCE_BASIC, 120,
		"Metal ligero y resistente para blindaje.", ["minera", "militar"], ["turistica"])
	_add_item("cristal_energia", "Cristal de Energía", ItemData.ItemCategory.RESOURCE_BASIC, 200,
		"Fuente de energía cristalina.", ["minera", "tech"], ["pirata"])
	_add_item("polimeros", "Polímeros Orgánicos", ItemData.ItemCategory.RESOURCE_BASIC, 80,
		"Material orgánico procesado.", ["agricola", "industrial"], ["militar"])
	_add_item("gases_nobles", "Gases Nobles", ItemData.ItemCategory.RESOURCE_BASIC, 150,
		"Gases raros para sistemas de propulsión.", ["minera", "cientifica"], [])
	_add_item("agua", "Agua", ItemData.ItemCategory.RESOURCE_BASIC, 30,
		"Recurso vital para toda colonia.", ["agricola"], ["minera"])

	# Rare resources
	_add_item("neutronium", "Neutronium", ItemData.ItemCategory.RESOURCE_RARE, 2000,
		"Material ultra-denso de estrellas de neutrones.", [], ["minera", "industrial"])
	_add_item("materia_oscura", "Materia Oscura", ItemData.ItemCategory.RESOURCE_RARE, 5000,
		"Sustancia misteriosa con propiedades únicas.", [], [])
	_add_item("cristal_vivo", "Cristal Vivo", ItemData.ItemCategory.RESOURCE_RARE, 3000,
		"Cristal orgánico que crece y se regenera.", [], [])
	_add_item("nanobots", "Nanobots", ItemData.ItemCategory.RESOURCE_RARE, 2500,
		"Micro-máquinas auto-replicantes.", ["tech"], [])
	_add_item("antimateria", "Antimateria", ItemData.ItemCategory.RESOURCE_RARE, 8000,
		"La fuente de energía más potente conocida.", ["cientifica"], [])

	# Trade goods
	_add_item("alimentos", "Alimentos", ItemData.ItemCategory.TRADE_GOOD, 40,
		"Provisiones alimenticias.", ["agricola"], ["minera", "pirata"])
	_add_item("medicinas", "Medicinas", ItemData.ItemCategory.TRADE_GOOD, 150,
		"Suministros médicos.", ["tech", "agricola"], ["pirata"])
	_add_item("electronicos", "Electrónicos", ItemData.ItemCategory.TRADE_GOOD, 200,
		"Componentes electrónicos avanzados.", ["tech", "industrial"], ["agricola"])
	_add_item("armas", "Armas", ItemData.ItemCategory.TRADE_GOOD, 300,
		"Armamento convencional.", ["militar", "industrial"], ["turistica"])
	_add_item("lujos", "Artículos de Lujo", ItemData.ItemCategory.TRADE_GOOD, 400,
		"Bienes de lujo importados.", ["turistica"], ["pirata", "militar"])

	# Contraband
	_add_item("drogas_synth", "Drogas Sintéticas", ItemData.ItemCategory.CONTRABAND, 500,
		"Sustancias ilegales muy lucrativas.", ["pirata"], [])
	_add_item("esclavos_datos", "Datos Robados", ItemData.ItemCategory.CONTRABAND, 800,
		"Información corporativa clasificada.", ["pirata"], [])
	_add_item("armas_ilegales", "Armas Ilegales", ItemData.ItemCategory.CONTRABAND, 600,
		"Armamento prohibido por la Confederación.", ["pirata"], [])

	# Consumables
	_add_item("repair_kit", "Kit de Reparación", ItemData.ItemCategory.CONSUMABLE, 100,
		"Repara 25 HP de casco.", [], [])
	_add_item("fuel_cell", "Celda de Combustible", ItemData.ItemCategory.CONSUMABLE, 75,
		"Restaura 50 unidades de combustible.", [], [])
	_add_item("medkit", "Botiquín", ItemData.ItemCategory.CONSUMABLE, 80,
		"Cura 50 HP a un tripulante.", [], [])
	_add_item("shield_booster", "Amplificador de Escudo", ItemData.ItemCategory.CONSUMABLE, 200,
		"Restaura escudos al máximo instantáneamente.", [], [])
	_add_item("emp_grenade", "Granada EMP", ItemData.ItemCategory.CONSUMABLE, 250,
		"Desactiva escudos y sistemas enemigos temporalmente.", [], [])


func _add_item(id: String, nombre: String, category: ItemData.ItemCategory,
		price: int, desc: String, common: Array, rare: Array) -> void:
	var item := ItemData.new()
	item.id = id
	item.nombre = nombre
	item.category = category
	item.base_price = price
	item.description = desc
	item.common_in.assign(common)
	item.rare_in.assign(rare)
	item.is_illegal = (category == ItemData.ItemCategory.CONTRABAND)
	items[id] = item


# --- Weapon Database ---

func _init_weapons() -> void:
	_add_weapon("laser_basico", "Láser Básico", WeaponData.WeaponType.ENERGY,
		WeaponData.WeaponSize.SMALL, 8, 0.25, 500, 700, 3,
		"res://assets/kenney_space-shooter-redux/PNG/Lasers/laserBlue01.png", Color.CYAN, 300)
	_add_weapon("laser_verde", "Láser Tóxico", WeaponData.WeaponType.ENERGY,
		WeaponData.WeaponSize.SMALL, 10, 0.3, 450, 650, 4,
		"res://assets/kenney_space-shooter-redux/PNG/Lasers/laserGreen11.png", Color.GREEN, 450)
	_add_weapon("laser_rojo", "Láser de Combate", WeaponData.WeaponType.ENERGY,
		WeaponData.WeaponSize.MEDIUM, 15, 0.35, 550, 750, 6,
		"res://assets/kenney_space-shooter-redux/PNG/Lasers/laserRed01.png", Color.RED, 800)
	_add_weapon("metralleta", "Ametralladora Cinética", WeaponData.WeaponType.BALLISTIC,
		WeaponData.WeaponSize.SMALL, 5, 0.1, 400, 600, 2,
		"res://assets/kenney_space-shooter-redux/PNG/Lasers/laserBlue16.png", Color.YELLOW, 500)
	_add_weapon("canon_pesado", "Cañón Pesado", WeaponData.WeaponType.BALLISTIC,
		WeaponData.WeaponSize.LARGE, 30, 0.8, 600, 500, 8,
		"res://assets/kenney_space-shooter-redux/PNG/Lasers/laserRed16.png", Color.ORANGE, 1500)
	_add_weapon("misil_basico", "Misil Estándar", WeaponData.WeaponType.MISSILE,
		WeaponData.WeaponSize.MEDIUM, 40, 1.5, 800, 400, 0,
		"res://assets/kenney_space-shooter-extension/PNG/Sprites/Missiles/spaceMissiles_001.png", Color.WHITE, 1200)
	_add_weapon("misil_guiado", "Misil Guiado", WeaponData.WeaponType.MISSILE,
		WeaponData.WeaponSize.MEDIUM, 35, 2.0, 1000, 350, 0,
		"res://assets/kenney_space-shooter-extension/PNG/Sprites/Missiles/spaceMissiles_004.png", Color.WHITE, 2000)


func _add_weapon(id: String, nombre: String, type: WeaponData.WeaponType,
		size: WeaponData.WeaponSize, dmg: float, rate: float, rng: float,
		spd: float, energy: float, sprite: String, color: Color, price: int) -> void:
	var w := WeaponData.new()
	w.id = id; w.nombre = nombre; w.weapon_type = type; w.size = size
	w.damage = dmg; w.fire_rate = rate; w.range_distance = rng
	w.projectile_speed = spd; w.energy_cost = energy
	w.projectile_sprite = sprite; w.projectile_color = color; w.base_price = price
	w.fire_sound = "res://assets/kenney_sci-fi-sounds/Audio/laserSmall_000.ogg"
	if type == WeaponData.WeaponType.MISSILE:
		w.uses_ammo = true
		w.ammo_max = 20
		w.ammo = 20
		w.homing = true
		w.homing_strength = 2.0
		w.fire_sound = "res://assets/kenney_sci-fi-sounds/Audio/thrusterFire_000.ogg"
	elif type == WeaponData.WeaponType.BALLISTIC:
		w.fire_sound = "res://assets/kenney_sci-fi-sounds/Audio/impactMetal_000.ogg"
	weapon_templates[id] = w


# --- Ship Database ---

func _init_ships() -> void:
	_add_ship("lanzadera_mk1", "Lanzadera Mk1", ShipData.ShipClass.LANZADERA,
		"playerShip1_blue", 100, 5, 50, 300, 600, 3.5, 100, 500, 2, 3, 50, 3, 5000)
	_add_ship("lanzadera_mk2", "Lanzadera Mk2", ShipData.ShipClass.LANZADERA,
		"playerShip1_green", 130, 8, 65, 320, 650, 3.5, 120, 550, 2, 3, 60, 4, 8000)
	_add_ship("fragata_raptor", "Fragata Raptor", ShipData.ShipClass.FRAGATA,
		"playerShip2_orange", 180, 15, 80, 280, 550, 3.0, 150, 600, 4, 4, 80, 6, 15000)
	_add_ship("carguero_atlas", "Carguero Atlas", ShipData.ShipClass.CARGUERO,
		"playerShip3_blue", 200, 20, 40, 200, 400, 2.0, 80, 800, 2, 5, 300, 4, 12000)
	_add_ship("crucero_valkyria", "Crucero Valkiria", ShipData.ShipClass.CRUCERO,
		"playerShip2_blue", 250, 25, 100, 260, 500, 2.5, 200, 700, 6, 5, 120, 10, 35000)
	_add_ship("minero_excavador", "Minero Excavador", ShipData.ShipClass.MINERO,
		"playerShip3_green", 150, 15, 30, 180, 350, 2.0, 100, 900, 1, 6, 200, 5, 10000)
	_add_ship("interceptor_phantom", "Interceptor Phantom", ShipData.ShipClass.INTERCEPTOR,
		"playerShip1_red", 80, 3, 40, 450, 900, 4.5, 80, 400, 3, 2, 30, 2, 18000)
	_add_ship("acorazado_titan", "Acorazado Titán", ShipData.ShipClass.ACORAZADO,
		"playerShip2_red", 500, 40, 200, 150, 300, 1.5, 300, 1000, 8, 6, 150, 20, 80000)
	_add_ship("furtiva_sombra", "Nave Furtiva Sombra", ShipData.ShipClass.FURTIVA,
		"playerShip1_orange", 90, 5, 60, 350, 700, 4.0, 120, 500, 2, 4, 40, 4, 25000)


func _add_ship(id: String, nombre: String, ship_class: ShipData.ShipClass,
		sprite_name: String, hp: float, armor: float, shield: float,
		speed: float, accel: float, rot: float, energy: float, fuel: float,
		weapons: int, systems: int, cargo: int, crew: int, price: int) -> void:
	var s := ShipData.new()
	s.id = id; s.nombre = nombre; s.ship_class = ship_class
	s.sprite_path = "res://assets/kenney_space-shooter-redux/PNG/%s.png" % sprite_name
	s.hp = hp; s.hp_max = hp; s.armor = armor
	s.shield = shield; s.shield_max = shield; s.shield_regen = shield * 0.04
	s.speed_max = speed; s.acceleration = accel; s.rotation_speed = rot
	s.energy = energy; s.energy_max = energy; s.energy_regen = energy * 0.05
	s.fuel = fuel; s.fuel_max = fuel
	s.weapon_slots = weapons; s.system_slots = systems
	s.cargo_capacity = cargo; s.crew_max = crew; s.base_price = price
	ship_templates[id] = s


# --- Faction Database ---

func _init_factions() -> void:
	_add_faction("confederacion", "Confederación Estelar",
		"Gobierno democrático que mantiene el orden en los sistemas centrales.",
		Color(0.3, 0.5, 1.0), 0.3, 0.8)
	_add_faction("nexus", "Corporación Nexus",
		"Megacorporación que controla la mayoría del comercio galáctico.",
		Color(0.9, 0.8, 0.2), 0.4, 0.9)
	_add_faction("colectivo_rojo", "Colectivo Rojo",
		"Movimiento rebelde que lucha contra la opresión corporativa.",
		Color(0.9, 0.2, 0.2), 0.6, 0.5)
	_add_faction("piratas", "Piratas del Borde",
		"Clanes piratas unidos por el código del Borde Exterior.",
		Color(0.6, 0.2, 0.8), 0.9, 0.3)
	_add_faction("ancestrales", "Los Ancestrales",
		"Civilización alienígena antigua con tecnología incomprensible.",
		Color(0.2, 0.9, 0.6), 0.2, 0.4)
	_add_faction("exploradores", "Gremio de Exploradores",
		"Red de pilotos independientes dedicados a cartografiar lo desconocido.",
		Color(0.8, 0.6, 0.3), 0.1, 0.7)

	# Inter-faction relations
	factions["confederacion"].relations = {
		"nexus": 30, "colectivo_rojo": -40, "piratas": -70,
		"ancestrales": 10, "exploradores": 40
	}
	factions["nexus"].relations = {
		"confederacion": 30, "colectivo_rojo": -60, "piratas": -50,
		"ancestrales": 0, "exploradores": 20
	}
	factions["colectivo_rojo"].relations = {
		"confederacion": -40, "nexus": -60, "piratas": 20,
		"ancestrales": 10, "exploradores": 30
	}
	factions["piratas"].relations = {
		"confederacion": -70, "nexus": -50, "colectivo_rojo": 20,
		"ancestrales": -20, "exploradores": -10
	}
	factions["ancestrales"].relations = {
		"confederacion": 10, "nexus": 0, "colectivo_rojo": 10,
		"piratas": -20, "exploradores": 30
	}
	factions["exploradores"].relations = {
		"confederacion": 40, "nexus": 20, "colectivo_rojo": 30,
		"piratas": -10, "ancestrales": 30
	}


func _add_faction(id: String, nombre: String, desc: String, color: Color,
		aggression: float, trade: float) -> void:
	var f := FactionData.new()
	f.id = id; f.nombre = nombre; f.description = desc; f.color = color
	f.aggressiveness = aggression; f.trade_willingness = trade
	factions[id] = f


# --- Galaxy Database ---

func _init_galaxy() -> void:
	# Central systems
	_add_system("sol", "Sol", Vector2(0, 0), Color.YELLOW,
		StarSystemData.EconomyType.INDUSTRIAL, StarSystemData.DangerLevel.SEGURO,
		"confederacion", ["alpha_centauri", "sirius", "vega"],
		[{"name": "Tierra", "type": "habitable", "has_surface": true, "sprite_index": 0}],
		[{"name": "Estación Central", "id": "sol_central", "faction": "confederacion",
		  "services": ["trade", "repair", "missions", "cantina"]}])

	_add_system("alpha_centauri", "Alpha Centauri", Vector2(200, -100), Color(1, 0.9, 0.7),
		StarSystemData.EconomyType.TECH, StarSystemData.DangerLevel.BAJO,
		"nexus", ["sol", "tau_ceti", "barnard"],
		[{"name": "Nova Prime", "type": "habitable", "has_surface": true, "sprite_index": 1}],
		[{"name": "Hub Nexus", "id": "ac_nexus", "faction": "nexus",
		  "services": ["trade", "repair", "missions", "cantina"]}])

	_add_system("sirius", "Sirius", Vector2(-180, -150), Color(0.8, 0.9, 1.0),
		StarSystemData.EconomyType.MILITAR, StarSystemData.DangerLevel.BAJO,
		"confederacion", ["sol", "procyon", "wolf"],
		[{"name": "Fortuna", "type": "desert", "has_surface": true, "sprite_index": 2}],
		[{"name": "Base Militar Sirius", "id": "sirius_base", "faction": "confederacion",
		  "services": ["trade", "repair", "missions"]}])

	_add_system("vega", "Vega", Vector2(100, 200), Color(0.7, 0.8, 1.0),
		StarSystemData.EconomyType.TURISTICA, StarSystemData.DangerLevel.SEGURO,
		"nexus", ["sol", "altair", "deneb"],
		[{"name": "Edén", "type": "habitable", "has_surface": true, "sprite_index": 3}],
		[{"name": "Resort Vega", "id": "vega_resort", "faction": "nexus",
		  "services": ["trade", "cantina"]}])

	_add_system("tau_ceti", "Tau Ceti", Vector2(350, -200), Color(1, 0.8, 0.5),
		StarSystemData.EconomyType.MINERA, StarSystemData.DangerLevel.MEDIO,
		"nexus", ["alpha_centauri", "epsilon_eridani"],
		[{"name": "Roca Roja", "type": "desert", "has_surface": true, "sprite_index": 4}],
		[{"name": "Mina Tau", "id": "tau_mine", "faction": "nexus",
		  "services": ["trade", "repair"]}])

	_add_system("barnard", "Estrella de Barnard", Vector2(300, 50), Color(1, 0.5, 0.3),
		StarSystemData.EconomyType.CIENTIFICA, StarSystemData.DangerLevel.MEDIO,
		"exploradores", ["alpha_centauri", "ross"],
		[{"name": "Enigma", "type": "toxic", "has_surface": true, "sprite_index": 5}],
		[{"name": "Observatorio Barnard", "id": "barnard_obs", "faction": "exploradores",
		  "services": ["trade", "missions"]}])

	_add_system("procyon", "Procyon", Vector2(-300, -300), Color(1, 1, 0.8),
		StarSystemData.EconomyType.AGRICOLA, StarSystemData.DangerLevel.BAJO,
		"confederacion", ["sirius", "luyten"],
		[{"name": "Cosecha", "type": "habitable", "has_surface": true, "sprite_index": 6}],
		[{"name": "Granero Procyon", "id": "procyon_farm", "faction": "confederacion",
		  "services": ["trade", "cantina"]}])

	_add_system("wolf", "Wolf 359", Vector2(-250, 0), Color(1, 0.3, 0.2),
		StarSystemData.EconomyType.PIRATA, StarSystemData.DangerLevel.ALTO,
		"piratas", ["sirius", "ross"],
		[],
		[{"name": "Guarida Wolf", "id": "wolf_den", "faction": "piratas",
		  "services": ["trade", "repair", "cantina"]}])

	_add_system("ross", "Ross 128", Vector2(-100, 150), Color(1, 0.4, 0.3),
		StarSystemData.EconomyType.PIRATA, StarSystemData.DangerLevel.ALTO,
		"colectivo_rojo", ["wolf", "barnard", "altair"],
		[{"name": "Refugio", "type": "ice", "has_surface": true, "sprite_index": 7}],
		[{"name": "Base Roja", "id": "ross_base", "faction": "colectivo_rojo",
		  "services": ["trade", "repair", "missions", "cantina"]}])

	_add_system("altair", "Altair", Vector2(0, 350), Color(1, 1, 0.9),
		StarSystemData.EconomyType.INDUSTRIAL, StarSystemData.DangerLevel.MEDIO,
		"colectivo_rojo", ["vega", "ross", "deneb"],
		[{"name": "Fragua", "type": "volcanic", "has_surface": true, "sprite_index": 8}],
		[{"name": "Fábrica Altair", "id": "altair_factory", "faction": "colectivo_rojo",
		  "services": ["trade", "repair", "missions"]}])

	_add_system("deneb", "Deneb", Vector2(200, 400), Color(0.9, 0.95, 1.0),
		StarSystemData.EconomyType.TECH, StarSystemData.DangerLevel.MEDIO,
		"ancestrales", ["vega", "altair", "epsilon_eridani"],
		[{"name": "Oráculo", "type": "habitable", "has_surface": true, "sprite_index": 9}],
		[{"name": "Santuario Ancestral", "id": "deneb_sanctuary", "faction": "ancestrales",
		  "services": ["trade", "missions"]}])

	_add_system("epsilon_eridani", "Epsilon Eridani", Vector2(400, 200), Color(1, 0.7, 0.4),
		StarSystemData.EconomyType.MINERA, StarSystemData.DangerLevel.ALTO,
		"exploradores", ["tau_ceti", "deneb"],
		[{"name": "Tesoro", "type": "desert", "has_surface": true, "sprite_index": 4}],
		[{"name": "Avanzada Eridani", "id": "eridani_post", "faction": "exploradores",
		  "services": ["trade", "repair", "missions"]}])

	_add_system("luyten", "Luyten", Vector2(-400, -200), Color(1, 0.3, 0.1),
		StarSystemData.EconomyType.PIRATA, StarSystemData.DangerLevel.EXTREMO,
		"piratas", ["procyon"],
		[],
		[{"name": "Mercado Negro Luyten", "id": "luyten_market", "faction": "piratas",
		  "services": ["trade", "cantina"]}])

	# Set fuel costs (symmetric)
	for sys_id in galaxy:
		var sys: StarSystemData = galaxy[sys_id]
		for conn_id in sys.connections:
			var other: StarSystemData = galaxy.get(conn_id)
			if other:
				var dist := sys.position.distance_to(other.position)
				var cost := maxf(10.0, dist * 0.2)
				sys.fuel_cost[conn_id] = cost
				other.fuel_cost[sys_id] = cost

	# Mark Sol as discovered and visited
	galaxy["sol"].is_discovered = true
	galaxy["sol"].is_visited = true


func _add_system(id: String, nombre: String, pos: Vector2, color: Color,
		economy: StarSystemData.EconomyType, danger: StarSystemData.DangerLevel,
		faction: String, connections: Array,
		planets: Array, stations: Array) -> void:
	var sys := StarSystemData.new()
	sys.id = id; sys.nombre = nombre; sys.position = pos; sys.star_color = color
	sys.economy = economy; sys.danger = danger; sys.controlling_faction = faction
	sys.connections.assign(connections)
	sys.planets.assign(planets)
	sys.stations.assign(stations)
	galaxy[id] = sys
