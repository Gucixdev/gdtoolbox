#pragma once

// HitboxFrames: per-frame hitboxes from an animation. Put it under a Hitbox next to an
// AnimatedSprite2D and list, per animation and frame number, the rectangles that hurt:
//   boxes = { "attack": { 2: [Rect2(0, -8, 24, 16)], 3: [Rect2(0, -8, 32, 16)] } }
// The Hitbox gets one CollisionShape2D per rectangle on those frames and is off on the others.
// flip_h mirrors the rectangles around the Hitbox origin. The editor previews the current frame.

#include <godot_cpp/classes/animated_sprite2d.hpp>
#include <godot_cpp/classes/collision_shape2d.hpp>
#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <vector>

namespace toolbox {

using namespace godot;

class Hitbox;

class HitboxFrames : public Node2D {
	GDCLASS(HitboxFrames, Node2D)

	int64_t sprite_id = 0;
	Dictionary boxes;
	bool preview = true;
	int64_t hitbox_id = 0;
	std::vector<int64_t> shapes;

	void apply(const TypedArray<Rect2> &p_list);

protected:
	static void _bind_methods();

public:
	void set_sprite(AnimatedSprite2D *p_sprite);
	AnimatedSprite2D *get_sprite() const;
	void set_boxes(const Dictionary &p_boxes) { boxes = p_boxes; }
	Dictionary get_boxes() const { return boxes; }
	void set_preview(bool p_on);
	bool get_preview() const { return preview; }

	TypedArray<Rect2> rects(const StringName &p_animation, int64_t p_frame) const;
	void set_box(const StringName &p_animation, int64_t p_frame, const TypedArray<Rect2> &p_rects);
	void on_frame();

	void _ready() override;
	void _draw() override;
};

} // namespace toolbox
