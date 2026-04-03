## Main menu controller. Entry point of the game.
extends Control

@onready var btn_new_game: Button = %BtnNewGame
@onready var btn_continue: Button = %BtnContinue
@onready var btn_settings: Button = %BtnSettings
@onready var btn_credits: Button = %BtnCredits
@onready var btn_quit: Button = %BtnQuit
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var credits_panel: PanelContainer = %CreditsPanel
@onready var star_particles: GPUParticles2D = %StarParticles

# Settings references
@onready var master_slider: HSlider = %MasterSlider
@onready var sfx_slider: HSlider = %SFXSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var btn_settings_back: Button = %BtnSettingsBack
@onready var btn_credits_back: Button = %BtnCreditsBack

var _title_tween: Tween


func _ready() -> void:
	btn_continue.visible = GameManager.has_save(0)

	_connect_buttons()
	_animate_title()
	_load_settings_ui()

	settings_panel.visible = false
	credits_panel.visible = false


func _connect_buttons() -> void:
	btn_new_game.pressed.connect(_on_new_game)
	btn_continue.pressed.connect(_on_continue)
	btn_settings.pressed.connect(_on_settings)
	btn_credits.pressed.connect(_on_credits)
	btn_quit.pressed.connect(_on_quit)
	btn_settings_back.pressed.connect(func(): settings_panel.visible = false)
	btn_credits_back.pressed.connect(func(): credits_panel.visible = false)

	master_slider.value_changed.connect(func(v): GameManager.apply_setting("master_volume", v))
	sfx_slider.value_changed.connect(func(v): GameManager.apply_setting("sfx_volume", v))
	music_slider.value_changed.connect(func(v): GameManager.apply_setting("music_volume", v))
	fullscreen_check.toggled.connect(func(v): GameManager.apply_setting("fullscreen", v))


func _animate_title() -> void:
	title_label.modulate.a = 0
	subtitle_label.modulate.a = 0

	_title_tween = create_tween()
	_title_tween.tween_property(title_label, "modulate:a", 1.0, 1.5).set_ease(Tween.EASE_OUT)
	_title_tween.tween_property(subtitle_label, "modulate:a", 1.0, 1.0).set_ease(Tween.EASE_OUT)

	# Subtle floating animation on title
	var float_tween := create_tween().set_loops()
	float_tween.tween_property(title_label, "position:y",
		title_label.position.y - 5, 2.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(title_label, "position:y",
		title_label.position.y + 5, 2.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


func _load_settings_ui() -> void:
	master_slider.value = GameManager.settings.get("master_volume", 0.8)
	sfx_slider.value = GameManager.settings.get("sfx_volume", 0.8)
	music_slider.value = GameManager.settings.get("music_volume", 0.6)
	fullscreen_check.button_pressed = GameManager.settings.get("fullscreen", false)


func _on_new_game() -> void:
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound1.ogg")
	GameManager.new_game()
	SceneManager.change_scene("res://scenes/galaxy_map/galaxy_map.tscn")


func _on_continue() -> void:
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound1.ogg")
	if GameManager.load_game(0):
		SceneManager.change_scene("res://scenes/galaxy_map/galaxy_map.tscn")


func _on_settings() -> void:
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound3.ogg")
	settings_panel.visible = true
	credits_panel.visible = false


func _on_credits() -> void:
	AudioManager.play_sfx("res://assets/kenney_digital-audio/Audio/pepSound3.ogg")
	credits_panel.visible = true
	settings_panel.visible = false


func _on_quit() -> void:
	get_tree().quit()
