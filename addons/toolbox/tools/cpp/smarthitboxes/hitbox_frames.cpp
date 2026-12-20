#include "hitbox_frames.h"

#include "hitbox.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/rectangle_shape2d.hpp>
#include <godot_cpp/classes/sprite_frames.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

static bool editor() {
	return Engine::get_singleton()->is_editor_hint();
}

void HitboxFrames::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_sprite", "sprite"), &HitboxFrames::set_sprite);
	ClassDB::bind_method(D_METHOD("get_sprite"), &HitboxFrames::get_sprite);
	ClassDB::bind_method(D_METHOD("set_boxes", "boxes"), &HitboxFrames::set_boxes);
	ClassDB::bind_method(D_METHOD("get_boxes"), &HitboxFrames::get_boxes);
	ClassDB::bind_method(D_METHOD("set_preview", "on"), &HitboxFrames::set_preview);
	ClassDB::bind_method(D_METHOD("get_preview"), &HitboxFrames::get_preview);
	ClassDB::bind_method(D_METHOD("rects", "animation", "frame"), &HitboxFrames::rects);
	ClassDB::bind_method(D_METHOD("set_box", "animation", "frame", "rects"), &HitboxFrames::set_box);
	ClassDB::bind_method(D_METHOD("on_frame"), &HitboxFrames::on_frame);

	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "sprite", PROPERTY_HINT_NODE_TYPE, "AnimatedSprite2D"), "set_sprite", "get_sprite");
	ADD_PROPERTY(PropertyInfo(Variant::DICTIONARY, "boxes"), "set_boxes", "get_boxes");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "preview"), "set_preview", "get_preview");
}

void HitboxFrames::set_sprite(AnimatedSprite2D *p_sprite) {
	sprite_id = p_sprite ? (int64_t)p_sprite->get_instance_id() : 0;
}

AnimatedSprite2D *HitboxFrames::get_sprite() const {
	return sprite_id ? Object::cast_to<AnimatedSprite2D>(UtilityFunctions::instance_from_id(sprite_id)) : nullptr;
}

void HitboxFrames::set_preview(bool p_on) {
	preview = p_on;
	if (editor() && is_inside_tree()) {
		queue_redraw();
	}
}

void HitboxFrames::_ready() {
	Hitbox *hb = Object::cast_to<Hitbox>(get_parent());
	hitbox_id = hb ? (int64_t)hb->get_instance_id() : 0;
	if (!get_sprite() && hb && hb->get_parent()) {
		TypedArray<Node> sibs = hb->get_parent()->get_children();
		for (int i = 0; i < sibs.size(); i++) {
			if (AnimatedSprite2D *s = Object::cast_to<AnimatedSprite2D>(sibs[i])) {
				set_sprite(s);
			}
		}
	}
	AnimatedSprite2D *s = get_sprite();
	if (!s) {
		return;
	}
	s->connect("frame_changed", Callable(this, "on_frame"));
	s->connect("animation_changed", Callable(this, "on_frame"));
	on_frame();
}

// Rectangles for an animation frame, empty when there are none.
TypedArray<Rect2> HitboxFrames::rects(const StringName &p_animation, int64_t p_frame) const {
	TypedArray<Rect2> out;
	Variant per = boxes.get(String(p_animation), boxes.get(p_animation, Dictionary()));
	if (per.get_type() != Variant::DICTIONARY) {
		return out;
	}
	Array list = Dictionary(per).get(p_frame, Array());
	for (int i = 0; i < list.size(); i++) {
		out.push_back(list[i]);
	}
	return out;
}

void HitboxFrames::set_box(const StringName &p_animation, int64_t p_frame, const TypedArray<Rect2> &p_rects) {
	Dictionary per = boxes.get(String(p_animation), Dictionary());
	if (p_rects.is_empty()) {
		per.erase(p_frame);
	} else {
		per[p_frame] = p_rects;
	}
	boxes[String(p_animation)] = per;
	on_frame();
}

void HitboxFrames::on_frame() {
	AnimatedSprite2D *s = get_sprite();
	if (!s) {
		return;
	}
	TypedArray<Rect2> list = rects(s->get_animation(), s->get_frame());
	if (!editor() && hitbox_id) {
		apply(list);
	}
	if (editor() && is_inside_tree()) {
		queue_redraw();
	}
}

void HitboxFrames::apply(const TypedArray<Rect2> &p_list) {
	Hitbox *hb = Object::cast_to<Hitbox>(UtilityFunctions::instance_from_id(hitbox_id));
	AnimatedSprite2D *s = get_sprite();
	if (!hb || !s) {
		return;
	}
	for (int64_t id : shapes) {
		if (Node *n = Object::cast_to<Node>(UtilityFunctions::instance_from_id(id))) {
			n->queue_free();
		}
	}
	shapes.clear();
	for (int i = 0; i < p_list.size(); i++) {
		Rect2 r = p_list[i];
		Rect2 local = s->is_flipped_h() ? Rect2(-r.position.x - r.size.x, r.position.y, r.size.x, r.size.y) : r;
		CollisionShape2D *shape = memnew(CollisionShape2D);
		Ref<RectangleShape2D> rect;
		rect.instantiate();
		rect->set_size(local.size);
		shape->set_shape(rect);
		shape->set_position(local.position + local.size * 0.5);
		hb->add_child(shape);
		shapes.push_back((int64_t)shape->get_instance_id());
	}
	hb->set_active(!p_list.is_empty());
}

void HitboxFrames::_draw() {
	AnimatedSprite2D *s = get_sprite();
	if (!editor() || !preview || !s) {
		return;
	}
	TypedArray<Rect2> list = rects(s->get_animation(), s->get_frame());
	for (int i = 0; i < list.size(); i++) {
		Rect2 r = list[i];
		draw_rect(r, Color(1, 0.2, 0.2, 0.35));
		draw_rect(r, Color(1, 0.2, 0.2), false, 1.0);
	}
}

} // namespace toolbox
