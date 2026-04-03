## Projectile that moves in a direction and deals damage on contact.
extends Area2D

var direction := Vector2.ZERO
var speed := 700.0
var damage := 10.0
var damage_type := "energy"
var lifetime := 3.0
var is_player_projectile := true


func _ready() -> void:
	area_entered.connect(_on_hit)
	body_entered.connect(_on_body_hit)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0:
		queue_free()


func _on_hit(area: Area2D) -> void:
	var parent := area.get_parent()
	if is_player_projectile and parent.is_in_group("enemies"):
		if parent.has_method("take_damage"):
			parent.take_damage(damage, damage_type)
		queue_free()
	elif not is_player_projectile and parent.is_in_group("player"):
		if parent.has_method("take_damage"):
			parent.take_damage(damage, damage_type)
		queue_free()


func _on_body_hit(body: Node2D) -> void:
	if is_player_projectile and body.is_in_group("enemies"):
		if body.has_method("take_damage"):
			body.take_damage(damage, damage_type)
		queue_free()
	elif not is_player_projectile and body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, damage_type)
		queue_free()
	elif body is StaticBody2D:
		queue_free()
