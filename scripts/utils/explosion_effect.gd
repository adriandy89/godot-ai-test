## Explosion visual + sound effect. Self-destructs after playing.
extends Node2D

@export var radius := 1.0


func _ready() -> void:
	# Animated explosion using fire sprites
	var sprite := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"explode")
	frames.set_animation_speed(&"explode", 30)
	frames.set_animation_loop(&"explode", false)

	for i in 20:
		var path := "res://assets/kenney_space-shooter-redux/PNG/Effects/fire%02d.png" % i
		if ResourceLoader.exists(path):
			frames.add_frame(&"explode", load(path) as Texture2D)

	sprite.sprite_frames = frames
	sprite.scale = Vector2(radius, radius)
	sprite.play(&"explode")
	sprite.animation_finished.connect(queue_free)
	add_child(sprite)

	# Sound
	AudioManager.play_sfx(
		"res://assets/kenney_sci-fi-sounds/Audio/explosionCrunch_%03d.ogg" % randi_range(0, 4),
		-8.0, randf_range(0.8, 1.2)
	)

	# Screen shake via camera
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(8.0 * radius)


static func spawn_at(parent: Node, pos: Vector2, size := 1.0) -> void:
	var ExplosionScript: GDScript = preload("res://scripts/utils/explosion_effect.gd")
	var fx := Node2D.new()
	fx.set_script(ExplosionScript)
	fx.position = pos
	fx.radius = size
	parent.add_child(fx)
