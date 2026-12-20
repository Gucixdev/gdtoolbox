#include "checkpoint.h"

#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

void Checkpoints::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_player_group", "group"), &Checkpoints::set_player_group);
	ClassDB::bind_method(D_METHOD("get_player_group"), &Checkpoints::get_player_group);
	ClassDB::bind_method(D_METHOD("set_forward_only", "on"), &Checkpoints::set_forward_only);
	ClassDB::bind_method(D_METHOD("is_forward_only"), &Checkpoints::is_forward_only);
	ClassDB::bind_method(D_METHOD("get_current"), &Checkpoints::get_current);
	ClassDB::bind_method(D_METHOD("activate", "id", "position"), &Checkpoints::activate);
	ClassDB::bind_method(D_METHOD("has_point", "id"), &Checkpoints::has_point);
	ClassDB::bind_method(D_METHOD("position_of", "id"), &Checkpoints::position_of);
	ClassDB::bind_method(D_METHOD("respawn", "node"), &Checkpoints::respawn);
	ClassDB::bind_method(D_METHOD("watch", "area", "id"), &Checkpoints::watch);
	ClassDB::bind_method(D_METHOD("on_watched", "body", "area", "id"), &Checkpoints::on_watched);
	ClassDB::bind_method(D_METHOD("data"), &Checkpoints::data);
	ClassDB::bind_method(D_METHOD("restore", "saved"), &Checkpoints::restore);

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "player_group"), "set_player_group", "get_player_group");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "forward_only"), "set_forward_only", "is_forward_only");
	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "current", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_current");

	ADD_SIGNAL(MethodInfo("activated", PropertyInfo(Variant::STRING_NAME, "id")));
	ADD_SIGNAL(MethodInfo("respawned", PropertyInfo(Variant::OBJECT, "node", PROPERTY_HINT_NODE_TYPE, "Node"), PropertyInfo(Variant::STRING_NAME, "id")));
}

// Only a later checkpoint replaces the current one when forward_only is set.
bool Checkpoints::activate(const StringName &p_id, const Variant &p_position) {
	if (forward_only && current != StringName() && order.has(p_id) && order.find(p_id) < order.find(current)) {
		return false;
	}
	if (!points.has(p_id)) {
		order.push_back(p_id);
	}
	points[p_id] = p_position;
	bool changed = current != p_id;
	current = p_id;
	if (changed) {
		emit_signal("activated", p_id);
	}
	return changed;
}

Variant Checkpoints::position_of(const StringName &p_id) const {
	return points.get(p_id, Variant());
}

// Put a Node2D or Node3D at the current checkpoint and zero its velocity if it has one.
bool Checkpoints::respawn(Node *p_node) {
	if (!p_node || current == StringName() || !points.has(current)) {
		return false;
	}
	Variant where = points[current];
	if (Node2D *n2 = Object::cast_to<Node2D>(p_node); n2 && where.get_type() == Variant::VECTOR2) {
		n2->set_global_position(where);
	} else if (Node3D *n3 = Object::cast_to<Node3D>(p_node); n3 && where.get_type() == Variant::VECTOR3) {
		n3->set_global_position(where);
	} else {
		return false;
	}
	switch (p_node->get("velocity").get_type()) {
		case Variant::VECTOR2:
			p_node->set("velocity", Vector2());
			break;
		case Variant::VECTOR3:
			p_node->set("velocity", Vector3());
			break;
		default:
			break;
	}
	emit_signal("respawned", p_node, current);
	return true;
}

// An Area2D or Area3D becomes a checkpoint at its own position.
void Checkpoints::watch(Node *p_area, const StringName &p_id) {
	if (!p_area) {
		return;
	}
	p_area->connect("body_entered", Callable(this, "on_watched").bind(p_area, p_id));
}

void Checkpoints::on_watched(Node *p_body, Node *p_area, const StringName &p_id) {
	if (!p_body || !p_area || !p_body->is_in_group(player_group)) {
		return;
	}
	if (Node2D *n2 = Object::cast_to<Node2D>(p_area)) {
		activate(p_id, n2->get_global_position());
	} else if (Node3D *n3 = Object::cast_to<Node3D>(p_area)) {
		activate(p_id, n3->get_global_position());
	}
}

Dictionary Checkpoints::data() const {
	Array ids;
	for (int i = 0; i < order.size(); i++) {
		ids.push_back(String(order[i]));
	}
	Dictionary out;
	out["current"] = String(current);
	out["order"] = ids;
	out["points"] = points.duplicate();
	return out;
}

void Checkpoints::restore(const Dictionary &p_saved) {
	points = Dictionary(p_saved.get("points", Dictionary())).duplicate();
	order.clear();
	Array saved_order = p_saved.get("order", Array());
	for (int i = 0; i < saved_order.size(); i++) {
		order.push_back(StringName(String(saved_order[i])));
	}
	current = StringName(String(p_saved.get("current", "")));
}

} // namespace toolbox
