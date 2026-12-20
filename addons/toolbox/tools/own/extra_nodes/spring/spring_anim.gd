class_name SpringAnim
extends Node
## Spring animation for a Control, added as its child: scale and alpha chase their targets on springs, so a panel pops in with a
## little overshoot, a page slides in and a button gets a punch, and every one of them can be interrupted mid-motion without a jump.
## Scale and modulate work inside containers (position does not), so that is all it touches. It sleeps when everything has settled.
##
##   var a := SpringAnim.attach(panel)
##   a.pop_in()          # from 0.92 and transparent to 1.0, with overshoot
##   a.punch(0.06)       # a quick kick of the scale
##   a.pop_out()

@export var frequency := 5.0
@export var ratio := 0.55

var _scale := Spring.new(Vector2.ONE)
var _alpha := Spring.new(1.0)
var _ctl: Control

static func attach(c: Control, freq := 5.0, damping := 0.55) -> SpringAnim:
	var a := SpringAnim.new()
	a.frequency = freq
	a.ratio = damping
	c.add_child(a)
	return a

func _ready() -> void:
	_ctl = get_parent() as Control
	_scale.frequency = frequency
	_scale.ratio = ratio
	_alpha.frequency = frequency
	_alpha.ratio = 1.0              # alpha must not ring: it would flicker past 1
	set_process(false)

func _centre() -> void:
	_ctl.pivot_offset = _ctl.size * 0.5

func pop_in(from_scale := 0.92) -> void:
	_centre()
	_scale.value = Vector2.ONE * from_scale
	_scale.velocity = Vector2.ZERO
	_scale.target = Vector2.ONE
	_alpha.value = 0.0
	_alpha.velocity = 0.0
	_alpha.target = 1.0
	_apply()
	set_process(true)

func pop_out(to_scale := 0.95) -> void:
	_centre()
	_scale.target = Vector2.ONE * to_scale
	_alpha.target = 0.0
	set_process(true)

## A kick on the scale velocity: it springs back by itself.
func punch(amount := 0.06) -> void:
	_centre()
	_scale.velocity += Vector2.ONE * amount * TAU * frequency
	set_process(true)

## A page change: squeezed along x and faded, then released.
func slide_in(from_x := 0.94) -> void:
	_centre()
	_scale.value = Vector2(from_x, 1.0)
	_scale.velocity = Vector2.ZERO
	_scale.target = Vector2.ONE
	_alpha.value = 0.0
	_alpha.target = 1.0
	_apply()
	set_process(true)

func _apply() -> void:
	_ctl.scale = _scale.value
	_ctl.modulate.a = clampf(_alpha.value, 0.0, 1.0)

func _process(dt: float) -> void:
	_scale.update(dt)
	_alpha.update(dt)
	_apply()
	if _scale.settled(0.0005) and _alpha.settled(0.002):
		_scale.snap(_scale.target)
		_alpha.snap(_alpha.target)
		_apply()
		set_process(false)
