class_name Hurtbox
extends Area2D

## Damage receiver. Put it on a character, give it the character's collision shape and listen to
## `hurt`. It has a short invulnerability window after a hit and an optional `health` it lowers.

signal hurt(hitbox: Hitbox)

@export var team: StringName = &"enemy"
@export var invulnerable_for := 0.0
## Optional running total. Lowered by the hitbox damage; `died` fires at zero.
@export var health := 0.0
@export var uses_health := false
@export var invulnerable := false

signal died

var _until := 0.0

func _init() -> void:
	monitoring = false

## Called by a Hitbox. Returns true when the hit counted.
func receive(hitbox: Hitbox) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if invulnerable or now < _until:
		return false
	if invulnerable_for > 0.0:
		_until = now + invulnerable_for
	if uses_health:
		health -= hitbox.damage
	hurt.emit(hitbox)
	if uses_health and health <= 0.0:
		died.emit()
	return true
