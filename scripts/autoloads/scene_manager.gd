## Manages scene transitions with fade effects.
extends Node

const FADE_DURATION := 0.4

var _current_scene: Node = null
var _transition_in_progress := false

@onready var _canvas := CanvasLayer.new()
@onready var _fade_rect := ColorRect.new()

func _ready() -> void:
	_canvas.layer = 100
	_fade_rect.color = Color.BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_canvas.add_child(_fade_rect)
	add_child(_canvas)

	var root := get_tree().root
	_current_scene = root.get_child(root.get_child_count() - 1)


func change_scene(scene_path: String, transition := true) -> void:
	if _transition_in_progress:
		return
	_transition_in_progress = true

	if transition:
		await _fade_out()

	_current_scene.queue_free()

	var new_scene := load(scene_path) as PackedScene
	if not new_scene:
		push_error("SceneManager: Failed to load scene: " + scene_path)
		_transition_in_progress = false
		return

	_current_scene = new_scene.instantiate()
	get_tree().root.add_child(_current_scene)
	get_tree().current_scene = _current_scene

	if transition:
		await _fade_in()

	_transition_in_progress = false


func change_scene_to_packed(scene: PackedScene, transition := true) -> void:
	if _transition_in_progress:
		return
	_transition_in_progress = true

	if transition:
		await _fade_out()

	_current_scene.queue_free()
	_current_scene = scene.instantiate()
	get_tree().root.add_child(_current_scene)
	get_tree().current_scene = _current_scene

	if transition:
		await _fade_in()

	_transition_in_progress = false


func reload_current_scene(transition := true) -> void:
	var path := _current_scene.scene_file_path
	if path.is_empty():
		push_error("SceneManager: Current scene has no file path")
		return
	await change_scene(path, transition)


func _fade_out() -> void:
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 1.0, FADE_DURATION)
	await tween.finished


func _fade_in() -> void:
	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 0.0, FADE_DURATION)
	await tween.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
