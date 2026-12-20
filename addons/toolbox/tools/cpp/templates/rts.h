#pragma once

// RtsController: mouse control for a 2D real-time strategy game. Drag a box to select units,
// right-click to order them, left-click picks one, Shift adds. A unit is any Node2D in the group
// `unit_group`; it is told set_selected(bool) and ordered move_to(Vector2) when it has them,
// otherwise its global_position is set. Place the node in the scene root, it draws in world space.

#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>

namespace toolbox {

using namespace godot;

class RtsController : public Node2D {
	GDCLASS(RtsController, Node2D)

	StringName unit_group = "units";
	int64_t select_button = 1; // MOUSE_BUTTON_LEFT
	int64_t order_button = 2; // MOUSE_BUTTON_RIGHT
	double drag_threshold = 6.0;
	double formation_spacing = 32.0;
	Color box_color = Color(0.3, 1.0, 0.3, 0.9);
	Array selected;
	bool dragging = false;
	Vector2 start;
	Vector2 now;

	void release(Vector2 p_pos, bool p_additive);
	void mark(Object *p_unit, bool p_on);

protected:
	static void _bind_methods();

public:
	void set_unit_group(const StringName &p_v) { unit_group = p_v; }
	StringName get_unit_group() const { return unit_group; }
	void set_select_button(int64_t p_v) { select_button = p_v; }
	int64_t get_select_button() const { return select_button; }
	void set_order_button(int64_t p_v) { order_button = p_v; }
	int64_t get_order_button() const { return order_button; }
	void set_drag_threshold(double p_v) { drag_threshold = p_v; }
	double get_drag_threshold() const { return drag_threshold; }
	void set_formation_spacing(double p_v) { formation_spacing = p_v; }
	double get_formation_spacing() const { return formation_spacing; }
	void set_box_color(const Color &p_v) { box_color = p_v; }
	Color get_box_color() const { return box_color; }
	Array get_selected() const { return selected; }

	TypedArray<Node2D> units() const;
	Node2D *unit_at(Vector2 p_pos, double p_radius = 20.0) const;
	void select_rect(Rect2 p_rect, bool p_additive = false);
	void select_units(const Array &p_list, bool p_additive = false);
	void order(Vector2 p_target);
	PackedVector2Array formation(Vector2 p_center, int64_t p_n) const;

	void _unhandled_input(const Ref<InputEvent> &p_event) override;
	void _draw() override;
};

} // namespace toolbox
