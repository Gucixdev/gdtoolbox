extends SceneTree
## Properties of the spring: converges, critical never overshoots, underdamped does, a huge frame time stays finite and still converges,
## Vector2 works, and many small steps agree with one big step (the solution is exact).

func _init() -> void:
	var fails := 0
	var s := Spring.new(0.0, 4.0, 1.0)
	s.target = 1.0
	var peak := 0.0
	for i in 600:
		s.update(1.0 / 60.0)
		peak = maxf(peak, s.value)
	if absf(s.value - 1.0) > 0.001 or peak > 1.0001:
		print("FAIL critical: value %f peak %f" % [s.value, peak])
		fails += 1
	var u := Spring.new(0.0, 4.0, 0.3)
	u.target = 1.0
	peak = 0.0
	for i in 60:
		u.update(1.0 / 60.0)
		peak = maxf(peak, u.value)
	if peak < 1.05:
		print("FAIL underdamped should overshoot, peak %f" % peak)
		fails += 1
	for z in [1.0, 0.3]:
		var h := Spring.new(0.0, 4.0, z)
		h.target = 1.0
		h.update(1.0)
		h.update(5.0)
		if not is_finite(h.value) or absf(h.value - 1.0) > 0.05:
			print("FAIL huge dt, ratio %s: %f" % [z, h.value])
			fails += 1
	var a := Spring.new(0.0, 3.0, 0.4)
	var b := Spring.new(0.0, 3.0, 0.4)
	a.target = 2.0
	b.target = 2.0
	for i in 100:
		a.update(0.01)
	b.update(1.0)
	if absf(a.value - b.value) > 1e-6:
		print("FAIL step consistency %f vs %f" % [a.value, b.value])
		fails += 1
	var v := Spring.new(Vector2.ZERO, 5.0, 0.6)
	v.target = Vector2(3, -2)
	for i in 300:
		v.update(1.0 / 60.0)
	if (v.value - v.target).length() > 0.01 or not v.settled(0.01):
		print("FAIL vector2 %s" % v.value)
		fails += 1
	print("spring check: ", "FAILED %d" % fails if fails > 0 else "ok")
	quit(1 if fails > 0 else 0)
