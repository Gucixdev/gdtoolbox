@tool
class_name BlueNoiseBaker
extends RefCounted
## Bakes a tiling blue noise texture (void-and-cluster, Ulichney 1993): every pixel has a unique rank 0..N-1, scaled to 0..1, and
## ranks that are close in value are spread far apart in space. Used as `noise_blue_tex` of the noise layers (dither, dissolve).
##   var img := BlueNoiseBaker.bake(64, 1)      # 64x64 takes a few seconds
##   img.save_png("res://addons/toolbox/tools/own/extra_nodes/mats/noise/blue_64.png")

const SIGMA := 1.5

static func bake(size := 64, seed_value := 1) -> Image:
	var n := size * size
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kernel := _kernel()
	var pattern := PackedByteArray()
	pattern.resize(n)
	var energy := PackedFloat32Array()
	energy.resize(n)

	# initial pattern: ~10% random ones, relaxed until the tightest cluster and the largest void are the same pixel
	var ones := maxi(n / 10, 1)
	var idx := range(n)
	for i in ones:
		var j := i + rng.randi() % (n - i)
		var t = idx[i]; idx[i] = idx[j]; idx[j] = t
		_put(pattern, energy, kernel, size, idx[i], 1)
	for _guard in n * 4:
		var c := _extreme(pattern, energy, 1, true)
		_put(pattern, energy, kernel, size, c, 0)
		var v := _extreme(pattern, energy, 0, false)
		_put(pattern, energy, kernel, size, v, 1)
		if v == c:
			break
	var initial := pattern.duplicate()
	var initial_energy := energy.duplicate()
	var ranks := PackedInt32Array()
	ranks.resize(n)

	# phase 1: remove the tightest clusters one by one, the rank counts down from the number of ones
	var count := 0
	for p in n:
		count += pattern[p]
	var r := count - 1
	while r >= 0:
		var c := _extreme(pattern, energy, 1, true)
		_put(pattern, energy, kernel, size, c, 0)
		ranks[c] = r
		r -= 1
	# phase 2: from the initial pattern, fill the largest voids until half is full
	pattern = initial
	energy = initial_energy
	r = count
	while r < n / 2:
		var v := _extreme(pattern, energy, 0, false)
		_put(pattern, energy, kernel, size, v, 1)
		ranks[v] = r
		r += 1
	# phase 3: the same, until every pixel has a rank (on the inverted pattern this is the tightest cluster of the empties)
	while r < n:
		var v := _extreme(pattern, energy, 0, false)
		_put(pattern, energy, kernel, size, v, 1)
		ranks[v] = r
		r += 1

	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, Color.from_hsv(0, 0, float(ranks[y * size + x]) / float(n - 1)))
	return img

static func _kernel() -> Array:
	var out: Array = []
	var rad := int(ceil(SIGMA * 3.0))
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			out.append([dx, dy, exp(-float(dx * dx + dy * dy) / (2.0 * SIGMA * SIGMA))])
	return out

static func _put(pattern: PackedByteArray, energy: PackedFloat32Array, kernel: Array, size: int, p: int, value: int) -> void:
	pattern[p] = value
	var sign := 1.0 if value == 1 else -1.0
	var x := p % size
	var y := p / size
	for k in kernel:
		var q := posmod(y + k[1], size) * size + posmod(x + k[0], size)
		energy[q] += sign * k[2]

## The pixel in `state` with the highest or the lowest energy: highest among ones = the tightest cluster, lowest among zeros = the largest void.
static func _extreme(pattern: PackedByteArray, energy: PackedFloat32Array, state: int, highest: bool) -> int:
	var best := -1
	var best_e := 0.0
	for p in pattern.size():
		if pattern[p] != state:
			continue
		var e := energy[p]
		if best < 0 or (e > best_e if highest else e < best_e):
			best = p
			best_e = e
	return best
