#include "hitbox.h"

#include "hurtbox.h"

#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/classes/scene_tree_timer.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

Hitbox::Hitbox() {
	set_monitorable(false);
	set_monitoring(false);
}

void Hitbox::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_damage", "damage"), &Hitbox::set_damage);
	ClassDB::bind_method(D_METHOD("get_damage"), &Hitbox::get_damage);
	ClassDB::bind_method(D_METHOD("set_knockback", "force"), &Hitbox::set_knockback);
	ClassDB::bind_method(D_METHOD("get_knockback"), &Hitbox::get_knockback);
	ClassDB::bind_method(D_METHOD("set_team", "team"), &Hitbox::set_team);
	ClassDB::bind_method(D_METHOD("get_team"), &Hitbox::get_team);
	ClassDB::bind_method(D_METHOD("set_payload", "payload"), &Hitbox::set_payload);
	ClassDB::bind_method(D_METHOD("get_payload"), &Hitbox::get_payload);
	ClassDB::bind_method(D_METHOD("set_active", "active"), &Hitbox::set_active);
	ClassDB::bind_method(D_METHOD("is_active"), &Hitbox::is_active);
	ClassDB::bind_method(D_METHOD("scan"), &Hitbox::scan);
	ClassDB::bind_method(D_METHOD("on_area_entered", "area"), &Hitbox::on_area_entered);
	ClassDB::bind_method(D_METHOD("knockback_vector"), &Hitbox::knockback_vector);
	ClassDB::bind_method(D_METHOD("swing", "seconds"), &Hitbox::swing);

	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "damage"), "set_damage", "get_damage");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "knockback"), "set_knockback", "get_knockback");
	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "team"), "set_team", "get_team");
	ADD_PROPERTY(PropertyInfo(Variant::DICTIONARY, "payload"), "set_payload", "get_payload");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "active"), "set_active", "is_active");

	ADD_SIGNAL(MethodInfo("hit", PropertyInfo(Variant::OBJECT, "hurtbox", PROPERTY_HINT_NODE_TYPE, "Hurtbox")));
}

void Hitbox::set_active(bool p_on) {
	if (active == p_on) {
		return;
	}
	active = p_on;
	already.clear();
	set_deferred("monitoring", p_on);
	if (p_on) {
		call_deferred("scan");
	}
}

void Hitbox::_ready() {
	connect("area_entered", Callable(this, "on_area_entered"));
	set_monitoring(active);
}

// Areas that were already overlapping when the hitbox switched on.
void Hitbox::scan() {
	TypedArray<Area2D> over = get_overlapping_areas();
	for (int i = 0; i < over.size(); i++) {
		on_area_entered(Object::cast_to<Area2D>(over[i]));
	}
}

void Hitbox::on_area_entered(Area2D *p_area) {
	Hurtbox *h = Object::cast_to<Hurtbox>(p_area);
	if (!active || !h) {
		return;
	}
	uint64_t id = h->get_instance_id();
	if (h->get_team() == team || already.count(id)) {
		return;
	}
	if (h->receive(this)) {
		already.insert(id);
		emit_signal("hit", h);
	}
}

// World-space knockback vector.
Vector2 Hitbox::knockback_vector() const {
	return Vector2(1, 0).rotated(get_global_rotation()) * knockback;
}

// Switch on for `seconds`, then off.
void Hitbox::swing(double p_seconds) {
	set_active(true);
	get_tree()->create_timer(p_seconds)->connect("timeout", Callable(this, "set_active").bind(false));
}

} // namespace toolbox
