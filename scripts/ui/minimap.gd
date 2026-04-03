## Minimap that shows player, enemies, stations, and planets.
extends Control

const MAP_RANGE := 3000.0
const MAP_SIZE := 170.0
const DOT_SIZE := 3.0

var _player: Node2D = null
var _world: Node2D = null


func _ready() -> void:
	custom_minimum_size = Vector2(MAP_SIZE + 10, MAP_SIZE + 10)


func setup(player: Node2D, world: Node2D) -> void:
	_player = player
	_world = world


func _process(_delta: float) -> void:
	if _player and is_instance_valid(_player):
		queue_redraw()


func _draw() -> void:
	if not _player or not is_instance_valid(_player):
		return

	var center := Vector2(MAP_SIZE / 2 + 5, MAP_SIZE / 2 + 5)

	# Background
	draw_rect(Rect2(0, 0, MAP_SIZE + 10, MAP_SIZE + 10), Color(0.0, 0.0, 0.1, 0.6))
	draw_rect(Rect2(0, 0, MAP_SIZE + 10, MAP_SIZE + 10), Color(0.2, 0.3, 0.5, 0.5), false, 1.0)

	# Range circle
	draw_arc(center, MAP_SIZE / 2, 0, TAU, 32, Color(0.2, 0.3, 0.4, 0.3), 1.0)

	var player_pos := _player.global_position

	# Draw entities
	if _world:
		_draw_group("enemies", player_pos, center, Color.RED)
		_draw_group("stations", player_pos, center, Color(0.9, 0.8, 0.3))
		_draw_group("planets", player_pos, center, Color(0.3, 0.6, 1.0), 4.0)

	# Player dot (always center)
	draw_circle(center, DOT_SIZE + 1, Color.GREEN)

	# Direction indicator
	var dir := Vector2.UP.rotated(_player.rotation) * 10
	draw_line(center, center + dir, Color.GREEN, 1.5)


func _draw_group(group: String, player_pos: Vector2, center: Vector2, color: Color, dot_radius := DOT_SIZE) -> void:
	for node in get_tree().get_nodes_in_group(group):
		var offset: Vector2 = node.global_position - player_pos
		if offset.length() > MAP_RANGE:
			continue
		var map_pos: Vector2 = center + offset * (MAP_SIZE / 2 / MAP_RANGE)
		# Clamp to minimap bounds
		map_pos.x = clampf(map_pos.x, 5, MAP_SIZE + 5)
		map_pos.y = clampf(map_pos.y, 5, MAP_SIZE + 5)
		draw_circle(map_pos, dot_radius, color)
