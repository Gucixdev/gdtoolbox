class_name Spring
extends RefCounted
## A value that chases a target the way a damped spring does. Exact solution of the spring equation (not Euler steps), so it is
## stable at any frame time, even a hitch of a whole second. Works on anything with + - * by float: float, Vector2/3/4, Color.
##
##   var s := Spring.new(0.0)      # starts at 0, at rest
##   s.target = 1.0
##   s.update(dt)                  # every frame; read s.value
##
## frequency: oscillations per second (higher = stiffer, quicker). ratio: 1 = critically damped (arrives with no overshoot),
## below 1 it overshoots and rings (0.5 = a lively pop, 0.2 = jelly), above 1 it is treated as critically damped.

var value: Variant
var velocity: Variant
var target: Variant
var frequency := 4.0
var ratio := 1.0

func _init(start: Variant = 0.0, freq := 4.0, damping := 1.0) -> void:
	value = start
	target = start
	velocity = start * 0.0
	frequency = freq
	ratio = damping

## Advance by `dt` seconds and return the new value.
func update(dt: float) -> Variant:
	var r := Spring.step(value, velocity, target, frequency, ratio, dt)
	value = r[0]
	velocity = r[1]
	return value

func snap(v: Variant) -> void:
	value = v
	target = v
	velocity = v * 0.0

## True once it is close enough to its target to stop updating it.
func settled(eps := 0.001) -> bool:
	return _mag(value - target) < eps and _mag(velocity) < eps

static func _mag(v: Variant) -> float:
	if v is float or v is int:
		return absf(v)
	if v is Color:
		return Vector4(v.r, v.g, v.b, v.a).length()
	return float(v.length())

## One exact step: returns [new value, new velocity].
static func step(x: Variant, v: Variant, goal: Variant, freq: float, zeta: float, dt: float) -> Array:
	var w := TAU * maxf(freq, 0.001)
	var j0 = x - goal
	if zeta >= 1.0:
		var j1 = v + j0 * w
		var e := exp(-w * dt)
		return [e * (j0 + j1 * dt) + goal, e * (v - j1 * (w * dt))]
	var wd := w * sqrt(1.0 - zeta * zeta)
	var j1 = v + j0 * (zeta * w)
	var e := exp(-zeta * w * dt)
	var c := cos(wd * dt)
	var s := sin(wd * dt)
	var nx = e * (j0 * c + j1 * (s / wd)) + goal
	var nv = e * ((j1 * c - j0 * (wd * s)) - (j0 * c + j1 * (s / wd)) * (zeta * w))
	return [nx, nv]
