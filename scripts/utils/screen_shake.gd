## Camera screen shake effect. Attach to Camera2D.
extends Camera2D

var _shake_amount := 0.0
var _shake_decay := 5.0
var _default_offset := Vector2.ZERO


func _ready() -> void:
	_default_offset = offset


func _process(delta: float) -> void:
	if _shake_amount > 0.1:
		offset = _default_offset + Vector2(
			randf_range(-_shake_amount, _shake_amount),
			randf_range(-_shake_amount, _shake_amount)
		)
		_shake_amount = lerpf(_shake_amount, 0.0, _shake_decay * delta)
	elif offset != _default_offset:
		offset = _default_offset


func shake(amount: float, decay := 5.0) -> void:
	_shake_amount = maxf(_shake_amount, amount)
	_shake_decay = decay
