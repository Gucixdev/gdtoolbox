@tool
class_name NoiseLayer
extends BaseLayer
## A procedural noise on a Mat: tints the colour, adds glow, bumps the surface or cuts holes. Up to 4 of these stack on one Mat.
## The algorithms live in inc/noise_*.gdshaderinc, one file each.

const MAX_LAYERS := 4

## White: independent random cells. Value: soft blobs. Perlin: even gradient noise. Voronoi F1/F2/Edge/Cell: cellular (bubbles, cracks,
## flat tinted cells). Blue (formula, screen space) and Blue (texture): even dither, best for cutouts and dissolves.
enum Kind { WHITE, VALUE, PERLIN, VORONOI_F1, VORONOI_F2, VORONOI_EDGE, VORONOI_CELL, BLUE_SCREEN, BLUE_TEXTURE }
## Colour: multiplies the albedo by colour A to B. Emission: adds colour B * noise. Bump: the noise becomes relief. Cutout: pixels where the noise is under `strength` are discarded.
enum Target { COLOR, EMISSION, BUMP, CUTOUT }
## UV: the mesh UVs. World and Object: 3D noise in that space, no seams, no UVs needed.
enum Space { UV, WORLD, OBJECT }

@export_group("NoiseLayer")
@export var kind: Kind = Kind.PERLIN:
	set(v): kind = v; emit_changed()
@export var target: Target = Target.COLOR:
	set(v): target = v; emit_changed()
@export var space: Space = Space.WORLD:
	set(v): space = v; emit_changed()
## Features per unit (per metre in World/Object space).
@export var scale: float = 2.0:
	set(v): scale = v; emit_changed()
## Octaves of fractal detail; each adds finer features at `gain` of the strength.
@export_range(1, 8) var octaves: int = 3:
	set(v): octaves = v; emit_changed()
@export_range(1.0, 4.0) var lacunarity: float = 2.0:
	set(v): lacunarity = v; emit_changed()
@export_range(0.0, 1.0) var gain: float = 0.5:
	set(v): gain = v; emit_changed()
## Moves the pattern; two layers with different offsets are independent.
@export var seed_offset: float = 0.0:
	set(v): seed_offset = v; emit_changed()
## Animation speed (the pattern drifts through the 3rd dimension, World and Object space).
@export var speed: float = 0.0:
	set(v): speed = v; emit_changed()
@export_range(0.1, 8.0) var contrast: float = 1.0:
	set(v): contrast = v; emit_changed()
@export_range(-1.0, 1.0) var bias: float = 0.0:
	set(v): bias = v; emit_changed()
@export var invert: bool = false:
	set(v): invert = v; emit_changed()
## Colour: blend amount. Emission: brightness. Bump: relief height (1 = 2 cm). Cutout: the threshold.
@export_range(0.0, 4.0) var strength: float = 1.0:
	set(v): strength = v; emit_changed()
@export var color_a: Color = Color(0.6, 0.6, 0.6):
	set(v): color_a = v; emit_changed()
@export var color_b: Color = Color(1.0, 1.0, 1.0):
	set(v): color_b = v; emit_changed()
