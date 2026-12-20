@tool
class_name LightLayer
extends BaseLayer
## Specular highlights from the scene's real lights on a Mat. PBRLayer.specular_mode is a different thing: a fake light in view space.

## Blinn-Phong: normal against the half vector, cheaper and nicer at grazing angles. Phong: the reflected light against the view
## (use about a quarter of the Blinn shininess for the same size of highlight).
enum Model { OFF, BLINN_PHONG, PHONG }

@export_group("LightLayer")
@export var model: Model = Model.BLINN_PHONG:
	set(v): model = v; emit_changed()
@export_range(1.0, 512.0) var shininess: float = 32.0:
	set(v): shininess = v; emit_changed()
@export_range(0.0, 4.0) var strength: float = 0.5:
	set(v): strength = v; emit_changed()
@export var tint: Color = Color.WHITE:
	set(v): tint = v; emit_changed()
