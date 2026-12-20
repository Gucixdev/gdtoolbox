#pragma once

// Checkpoints: registry of respawn points. Works for 2D and 3D because it stores plain positions.

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace toolbox {

using namespace godot;

class Checkpoints : public Node {
	GDCLASS(Checkpoints, Node)

	StringName player_group = "player";
	bool forward_only = false;
	StringName current;
	Dictionary points; // id -> Vector2 or Vector3
	Array order; // ids in the order they were first activated

protected:
	static void _bind_methods();

public:
	void set_player_group(const StringName &p_group) { player_group = p_group; }
	StringName get_player_group() const { return player_group; }
	void set_forward_only(bool p_on) { forward_only = p_on; }
	bool is_forward_only() const { return forward_only; }
	StringName get_current() const { return current; }

	bool activate(const StringName &p_id, const Variant &p_position);
	bool has_point(const StringName &p_id) const { return points.has(p_id); }
	Variant position_of(const StringName &p_id) const;
	bool respawn(Node *p_node);
	void watch(Node *p_area, const StringName &p_id);
	void on_watched(Node *p_body, Node *p_area, const StringName &p_id);
	Dictionary data() const;
	void restore(const Dictionary &p_saved);
};

} // namespace toolbox
