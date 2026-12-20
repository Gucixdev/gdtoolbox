#include "rts.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/input_event_mouse_button.hpp>
#include <godot_cpp/classes/input_event_mouse_motion.hpp>
#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

void RtsController::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_unit_group", "group"), &RtsController::set_unit_group);
	ClassDB::bind_method(D_METHOD("get_unit_group"), &RtsController::get_unit_group);
	ClassDB::bind_method(D_METHOD("set_select_button", "button"), &RtsController::set_select_button);
	ClassDB::bind_method(D_METHOD("get_select_button"), &RtsController::get_select_button);
	ClassDB::bind_method(D_METHOD("set_order_button", "button"), &RtsController::set_order_button);
	ClassDB::bind_method(D_METHOD("get_order_button"), &RtsController::get_order_button);
	ClassDB::bind_method(D_METHOD("set_drag_threshold", "pixels"), &RtsController::set_drag_threshold);
	ClassDB::bind_method(D_METHOD("get_drag_threshold"), &RtsController::get_drag_threshold);
	ClassDB::bind_method(D_METHOD("set_formation_spacing", "pixels"), &RtsController::set_formation_spacing);
	ClassDB::bind_method(D_METHOD("get_formation_spacing"), &RtsController::get_formation_spacing);
	ClassDB::bind_method(D_METHOD("set_box_color", "color"), &RtsController::set_box_color);
	ClassDB::bind_method(D_METHOD("get_box_color"), &RtsController::get_box_color);
	ClassDB::bind_method(D_METHOD("get_selected"), &RtsController::get_selected);
	ClassDB::bind_method(D_METHOD("units"), &RtsController::units);
	ClassDB::bind_method(D_METHOD("unit_at", "pos", "radius"), &RtsController::unit_at, DEFVAL(20.0));
	ClassDB::bind_method(D_METHOD("select_rect", "rect", "additive"), &RtsController::select_rect, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("select_units", "list", "additive"), &RtsController::select_units, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("order", "target"), &RtsController::order);
	ClassDB::bind_method(D_METHOD("formation", "center", "n"), &RtsController::formation);

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "unit_group"), "set_unit_group", "get_unit_group");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "select_button", PROPERTY_HINT_ENUM, "Left:1,Right:2,Middle:3"), "set_select_button", "get_select_button");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "order_button", PROPERTY_HINT_ENUM, "Left:1,Right:2,Middle:3"), "set_order_button", "get_order_button");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "drag_threshold", PROPERTY_HINT_NONE, "suffix:px"), "set_drag_threshold", "get_drag_threshold");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "formation_spacing", PROPERTY_HINT_NONE, "suffix:px"), "set_formation_spacing", "get_formation_spacing");
	ADD_PROPERTY(PropertyInfo(Variant::COLOR, "box_color"), "set_box_color", "get_box_color");
	ADD_PROPERTY(PropertyInfo(Variant::ARRAY, "selected", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_selected");

	ADD_SIGNAL(MethodInfo("selection_changed", PropertyInfo(Variant::ARRAY, "units")));
	ADD_SIGNAL(MethodInfo("order_given", PropertyInfo(Variant::ARRAY, "units"), PropertyInfo(Variant::VECTOR2, "target")));
}

void RtsController::_unhandled_input(const Ref<InputEvent> &p_event) {
	if (Engine::get_singleton()->is_editor_hint()) {
		return;
	}
	Ref<InputEventMouseButton> mb = p_event;
	Ref<InputEventMouseMotion> mm = p_event;
	if (mb.is_valid()) {
		Vector2 pos = get_global_mouse_position();
		if ((int64_t)mb->get_button_index() == select_button) {
			if (mb->is_pressed()) {
				start = pos;
				now = pos;
				dragging = true;
			} else if (dragging) {
				dragging = false;
				release(pos, mb->is_shift_pressed());
				queue_redraw();
			}
		} else if ((int64_t)mb->get_button_index() == order_button && mb->is_pressed()) {
			order(pos);
		}
	} else if (mm.is_valid() && dragging) {
		now = get_global_mouse_position();
		queue_redraw();
	}
}

void RtsController::release(Vector2 p_pos, bool p_additive) {
	if (start.distance_to(p_pos) < drag_threshold) {
		Array one;
		if (Node2D *u = unit_at(p_pos)) {
			one.push_back(u);
		}
		select_units(one, p_additive);
	} else {
		select_rect(Rect2(start, p_pos - start).abs(), p_additive);
	}
}

TypedArray<Node2D> RtsController::units() const {
	TypedArray<Node2D> out;
	TypedArray<Node> all = get_tree()->get_nodes_in_group(unit_group);
	for (int i = 0; i < all.size(); i++) {
		if (Node2D *n = Object::cast_to<Node2D>(all[i])) {
			out.push_back(n);
		}
	}
	return out;
}

Node2D *RtsController::unit_at(Vector2 p_pos, double p_radius) const {
	Node2D *best = nullptr;
	double best_d = p_radius;
	TypedArray<Node2D> all = units();
	for (int i = 0; i < all.size(); i++) {
		Node2D *u = Object::cast_to<Node2D>(all[i]);
		double d = u->get_global_position().distance_to(p_pos);
		if (d <= best_d) {
			best = u;
			best_d = d;
		}
	}
	return best;
}

void RtsController::select_rect(Rect2 p_rect, bool p_additive) {
	Array picked;
	TypedArray<Node2D> all = units();
	for (int i = 0; i < all.size(); i++) {
		Node2D *u = Object::cast_to<Node2D>(all[i]);
		if (p_rect.has_point(u->get_global_position())) {
			picked.push_back(u);
		}
	}
	select_units(picked, p_additive);
}

void RtsController::mark(Object *p_unit, bool p_on) {
	if (p_unit && p_unit->has_method("set_selected")) {
		p_unit->call("set_selected", p_on);
	}
}

void RtsController::select_units(const Array &p_list, bool p_additive) {
	if (!p_additive) {
		for (int i = 0; i < selected.size(); i++) {
			mark(((Variant)selected[i]).get_validated_object(), false);
		}
		selected.clear();
	}
	for (int i = 0; i < p_list.size(); i++) {
		if (!selected.has(p_list[i])) {
			selected.push_back(p_list[i]);
			mark(((Variant)p_list[i]).get_validated_object(), true);
		}
	}
	emit_signal("selection_changed", selected);
}

// Send the selected units to `target`, spread into a square grid centred on it.
void RtsController::order(Vector2 p_target) {
	Array alive;
	for (int i = 0; i < selected.size(); i++) {
		if (((Variant)selected[i]).get_validated_object()) {
			alive.push_back(selected[i]);
		}
	}
	selected = alive;
	if (selected.is_empty()) {
		return;
	}
	PackedVector2Array spots = formation(p_target, selected.size());
	for (int i = 0; i < selected.size(); i++) {
		Node2D *u = Object::cast_to<Node2D>(((Variant)selected[i]).get_validated_object());
		if (!u) {
			continue;
		}
		if (u->has_method("move_to")) {
			u->call("move_to", spots[i]);
		} else {
			u->set_global_position(spots[i]);
		}
	}
	emit_signal("order_given", selected, p_target);
}

PackedVector2Array RtsController::formation(Vector2 p_center, int64_t p_n) const {
	PackedVector2Array out;
	if (p_n <= 0) {
		return out;
	}
	int64_t side = (int64_t)Math::ceil(Math::sqrt((double)p_n));
	Vector2 origin = p_center - Vector2(side - 1, side - 1) * formation_spacing * 0.5;
	for (int64_t i = 0; i < p_n; i++) {
		out.push_back(origin + Vector2(i % side, i / side) * formation_spacing);
	}
	return out;
}

void RtsController::_draw() {
	if (dragging && start.distance_to(now) >= drag_threshold) {
		Rect2 rect = Rect2(to_local(start), to_local(now) - to_local(start)).abs();
		draw_rect(rect, Color(box_color.r, box_color.g, box_color.b, 0.15));
		draw_rect(rect, box_color, false, 1.0);
	}
}

} // namespace toolbox
