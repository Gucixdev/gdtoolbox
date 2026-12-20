#include "lod.h"

#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

static Node3D *viewer(int64_t p_target_id, const Node *p_from) {
	if (p_target_id) {
		if (Node3D *t = Object::cast_to<Node3D>(UtilityFunctions::instance_from_id(p_target_id))) {
			return t;
		}
	}
	return p_from->get_viewport() ? p_from->get_viewport()->get_camera_3d() : nullptr;
}

static void set_shown(Node *p_node, bool p_on) {
	if (p_node->has_method("show") || p_node->has_method("hide")) {
		p_node->set("visible", p_on);
	}
}

// ---- Lod -------------------------------------------------------------------------------

void Lod::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_distances", "distances"), &Lod::set_distances);
	ClassDB::bind_method(D_METHOD("get_distances"), &Lod::get_distances);
	ClassDB::bind_method(D_METHOD("set_hysteresis", "fraction"), &Lod::set_hysteresis);
	ClassDB::bind_method(D_METHOD("get_hysteresis"), &Lod::get_hysteresis);
	ClassDB::bind_method(D_METHOD("set_cull_distance", "distance"), &Lod::set_cull_distance);
	ClassDB::bind_method(D_METHOD("get_cull_distance"), &Lod::get_cull_distance);
	ClassDB::bind_method(D_METHOD("set_interval", "seconds"), &Lod::set_interval);
	ClassDB::bind_method(D_METHOD("get_interval"), &Lod::get_interval);
	ClassDB::bind_method(D_METHOD("set_target", "target"), &Lod::set_target);
	ClassDB::bind_method(D_METHOD("get_target"), &Lod::get_target);
	ClassDB::bind_method(D_METHOD("get_level"), &Lod::get_level);
	ClassDB::bind_method(D_METHOD("is_culled"), &Lod::is_culled);
	ClassDB::bind_method(D_METHOD("level_for", "distance", "current"), &Lod::level_for);
	ClassDB::bind_method(D_METHOD("update_now"), &Lod::update_now);

	ADD_PROPERTY(PropertyInfo(Variant::PACKED_FLOAT32_ARRAY, "distances", PROPERTY_HINT_NONE, "suffix:m"), "set_distances", "get_distances");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "hysteresis", PROPERTY_HINT_RANGE, "0,0.5,0.01"), "set_hysteresis", "get_hysteresis");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "cull_distance", PROPERTY_HINT_RANGE, "0,10000,1,or_greater,suffix:m"), "set_cull_distance", "get_cull_distance");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "interval", PROPERTY_HINT_RANGE, "0,2,0.01,suffix:s"), "set_interval", "get_interval");
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "target", PROPERTY_HINT_NODE_TYPE, "Node3D"), "set_target", "get_target");
	ADD_SIGNAL(MethodInfo("level_changed", PropertyInfo(Variant::INT, "level")));
}

Node3D *Lod::get_target() const {
	return target_id ? Object::cast_to<Node3D>(UtilityFunctions::instance_from_id(target_id)) : nullptr;
}

int64_t Lod::level_for(double d, int64_t current) const {
	int64_t n = distances.size();
	int64_t lv = Math::clamp(current, (int64_t)0, n);
	while (lv < n && d > distances[lv] * (1.0 + hysteresis)) {
		lv++;
	}
	while (lv > 0 && d < distances[lv - 1] * (1.0 - hysteresis)) {
		lv--;
	}
	return lv;
}

void Lod::show_level() {
	int64_t count = get_child_count();
	int64_t shown = culled ? -1 : Math::min(level, count - 1);
	for (int64_t i = 0; i < count; i++) {
		set_shown(get_child(i), i == shown);
	}
}

void Lod::update_now() {
	Node3D *v = viewer(target_id, this);
	if (!v || !is_inside_tree()) {
		return;
	}
	double d = get_global_position().distance_to(v->get_global_position());
	bool was_culled = culled;
	if (cull_distance > 0.0) {
		culled = d > cull_distance * (culled ? 1.0 - hysteresis : 1.0 + hysteresis);
	} else {
		culled = false;
	}
	int64_t next = level_for(d, level);
	bool changed = next != level || was_culled != culled;
	level = next;
	if (changed) {
		show_level();
		emit_signal("level_changed", level);
	}
}

void Lod::_ready() {
	if (Engine::get_singleton()->is_editor_hint()) {
		set_process(false);
		return;
	}
	show_level();
	update_now();
}

void Lod::_process(double p_delta) {
	timer -= p_delta;
	if (timer <= 0.0) {
		timer = interval;
		update_now();
	}
}

// ---- HierarchyLod ----------------------------------------------------------------------

void HierarchyLod::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_proxy_distance", "distance"), &HierarchyLod::set_proxy_distance);
	ClassDB::bind_method(D_METHOD("get_proxy_distance"), &HierarchyLod::get_proxy_distance);
	ClassDB::bind_method(D_METHOD("set_hysteresis", "fraction"), &HierarchyLod::set_hysteresis);
	ClassDB::bind_method(D_METHOD("get_hysteresis"), &HierarchyLod::get_hysteresis);
	ClassDB::bind_method(D_METHOD("set_interval", "seconds"), &HierarchyLod::set_interval);
	ClassDB::bind_method(D_METHOD("get_interval"), &HierarchyLod::get_interval);
	ClassDB::bind_method(D_METHOD("set_proxy_path", "path"), &HierarchyLod::set_proxy_path);
	ClassDB::bind_method(D_METHOD("get_proxy_path"), &HierarchyLod::get_proxy_path);
	ClassDB::bind_method(D_METHOD("set_target", "target"), &HierarchyLod::set_target);
	ClassDB::bind_method(D_METHOD("get_target"), &HierarchyLod::get_target);
	ClassDB::bind_method(D_METHOD("is_proxied"), &HierarchyLod::is_proxied);
	ClassDB::bind_method(D_METHOD("proxied_for", "distance", "current"), &HierarchyLod::proxied_for);
	ClassDB::bind_method(D_METHOD("update_now"), &HierarchyLod::update_now);

	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "proxy_distance", PROPERTY_HINT_RANGE, "0,10000,1,or_greater,suffix:m"), "set_proxy_distance", "get_proxy_distance");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "hysteresis", PROPERTY_HINT_RANGE, "0,0.5,0.01"), "set_hysteresis", "get_hysteresis");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "interval", PROPERTY_HINT_RANGE, "0,2,0.01,suffix:s"), "set_interval", "get_interval");
	ADD_PROPERTY(PropertyInfo(Variant::NODE_PATH, "proxy_path", PROPERTY_HINT_NONE, ""), "set_proxy_path", "get_proxy_path");
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "target", PROPERTY_HINT_NODE_TYPE, "Node3D"), "set_target", "get_target");
	ADD_SIGNAL(MethodInfo("proxy_changed", PropertyInfo(Variant::BOOL, "proxied")));
}

Node3D *HierarchyLod::get_target() const {
	return target_id ? Object::cast_to<Node3D>(UtilityFunctions::instance_from_id(target_id)) : nullptr;
}

bool HierarchyLod::proxied_for(double d, bool current) const {
	return d > proxy_distance * (current ? 1.0 - hysteresis : 1.0 + hysteresis);
}

// Proxy shown and the rest asleep, or the other way round.
void HierarchyLod::apply() {
	Node *proxy = proxy_path.is_empty() ? nullptr : get_node_or_null(proxy_path);
	for (int64_t i = 0; i < get_child_count(); i++) {
		Node *c = get_child(i);
		if (c == proxy) {
			set_shown(c, proxied);
		} else {
			set_shown(c, !proxied);
			c->set_process_mode(proxied ? Node::PROCESS_MODE_DISABLED : Node::PROCESS_MODE_INHERIT);
		}
	}
}

void HierarchyLod::update_now() {
	Node3D *v = viewer(target_id, this);
	if (!v || !is_inside_tree()) {
		return;
	}
	bool next = proxied_for(get_global_position().distance_to(v->get_global_position()), proxied);
	if (next != proxied) {
		proxied = next;
		apply();
		emit_signal("proxy_changed", proxied);
	}
}

void HierarchyLod::_ready() {
	if (Engine::get_singleton()->is_editor_hint()) {
		set_process(false);
		return;
	}
	apply();
	update_now();
}

void HierarchyLod::_process(double p_delta) {
	timer -= p_delta;
	if (timer <= 0.0) {
		timer = interval;
		update_now();
	}
}

} // namespace toolbox
