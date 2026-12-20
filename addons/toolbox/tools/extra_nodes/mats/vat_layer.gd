@tool
class_name VatLayer
extends BaseLayer
## A baked vertex animation for a Mat: waves, grass in the wind, a flag, a morph. Make the textures with VatBaker.

@export_group("VatLayer")
## Offsets from the rest pose, one texel per vertex (X) and one row per frame (Y).
@export var position_texture: Texture2D:
	set(v): position_texture = v; emit_changed()
## Optional animated normals, packed n * 0.5 + 0.5. Without it the rest normals are kept.
@export var normal_texture: Texture2D:
	set(v): normal_texture = v; emit_changed()
@export_range(1, 4096) var frames: int = 1:
	set(v): frames = v; emit_changed()
@export_range(1.0, 120.0) var fps: float = 24.0:
	set(v): fps = v; emit_changed()
@export_range(0.0, 8.0) var speed: float = 1.0:
	set(v): speed = v; emit_changed()
@export var loop: bool = true:
	set(v): loop = v; emit_changed()
@export var time_offset: float = 0.0:
	set(v): time_offset = v; emit_changed()
## Seconds of random start shift per world position, so a field of instances does not sway in step.
@export_range(0.0, 20.0) var phase_spread: float = 0.0:
	set(v): phase_spread = v; emit_changed()
## The animation can push vertices outside the mesh bounds; without this the mesh is culled early. Metres.
@export_range(0.0, 20.0) var cull_margin: float = 1.0:
	set(v): cull_margin = v; emit_changed()
