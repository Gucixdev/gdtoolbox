class_name Hitbox
extends Area2D

## Damage dealer. Turn `active` on during the attack frames (or let HitboxFrames do it from the
## animation) and every Hurtbox it touches gets hurt once per activation.
##
## A Hitbox only talks to Hurtboxes whose `team` differs from its own, so a fighter's sword
## cannot hit the fighter. `hit` fires for the hitbox, Hurtbox.hurt for the receiver.

signal hit(hurtbox: Hurtbox)

@export var damage := 10.0
## Pushed direction * force on the victim, in the hitbox's own rotation (local +x).
@export var knockback := 200.0
@export var team: StringName = &"player"
## Extra data the receiver can read: element, stun time, combo id...
@export var payload: Dictionary = {}
@export var active := false:
	set(value):
		if active == value:
			return
		active = value
		_already.clear()
		set_deferred("monitoring", value)
		if value:
			_scan.call_deferred()

var _already: Dictionary = {}

func _init() -> void:
	monitorable = false
	monitoring = false

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	monitoring = active

func _scan() -> void:
	# areas already overlapping when the hitbox switches on
	for area in get_overlapping_areas():
		_on_area_entered(area)

func _on_area_entered(area: Area2D) -> void:
	if not active or not (area is Hurtbox):
		return
	var hurtbox: Hurtbox = area
	if hurtbox.team == team or _already.has(hurtbox.get_instance_id()):
		return
	if hurtbox.receive(self):
		_already[hurtbox.get_instance_id()] = true
		hit.emit(hurtbox)

## World-space knockback vector.
func knockback_vector() -> Vector2:
	return Vector2.RIGHT.rotated(global_rotation) * knockback

## Switch on for `seconds`, then off. Convenience for code-driven attacks.
func swing(seconds: float) -> void:
	active = true
	await get_tree().create_timer(seconds).timeout
	active = false
