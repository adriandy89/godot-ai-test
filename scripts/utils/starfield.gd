## Procedural starfield background with twinkling stars.
extends Node2D

@export var star_count := 200
@export var area_size := Vector2(4000, 4000)
@export var twinkle_speed := 2.0

var _stars: Array[Dictionary] = []


func _ready() -> void:
	for i in star_count:
		_stars.append({
			"pos": Vector2(randf_range(-area_size.x/2, area_size.x/2), randf_range(-area_size.y/2, area_size.y/2)),
			"size": randf_range(0.5, 2.5),
			"base_alpha": randf_range(0.3, 0.9),
			"phase": randf() * TAU,
			"color": Color(randf_range(0.7, 1.0), randf_range(0.7, 1.0), randf_range(0.8, 1.0)),
		})


func _process(delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for star in _stars:
		var alpha: float = star.base_alpha + sin(time * twinkle_speed + star.phase) * 0.2
		var c: Color = star.color
		c.a = clampf(alpha, 0.1, 1.0)
		draw_circle(star.pos, star.size, c)
