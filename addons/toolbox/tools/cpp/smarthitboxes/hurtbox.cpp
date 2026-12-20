#include "hurtbox.h"

#include "hitbox.h"

#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

Hurtbox::Hurtbox() {
	set_monitoring(false);
}

void Hurtbox::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_team", "team"), &Hurtbox::set_team);
	ClassDB::bind_method(D_METHOD("get_team"), &Hurtbox::get_team);
	ClassDB::bind_method(D_METHOD("set_invulnerable_for", "seconds"), &Hurtbox::set_invulnerable_for);
	ClassDB::bind_method(D_METHOD("get_invulnerable_for"), &Hurtbox::get_invulnerable_for);
	ClassDB::bind_method(D_METHOD("set_health", "health"), &Hurtbox::set_health);
	ClassDB::bind_method(D_METHOD("get_health"), &Hurtbox::get_health);
	ClassDB::bind_method(D_METHOD("set_uses_health", "on"), &Hurtbox::set_uses_health);
	ClassDB::bind_method(D_METHOD("get_uses_health"), &Hurtbox::get_uses_health);
	ClassDB::bind_method(D_METHOD("set_invulnerable", "on"), &Hurtbox::set_invulnerable);
	ClassDB::bind_method(D_METHOD("is_invulnerable"), &Hurtbox::is_invulnerable);
	ClassDB::bind_method(D_METHOD("receive", "hitbox"), &Hurtbox::receive);

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "team"), "set_team", "get_team");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "invulnerable_for", PROPERTY_HINT_RANGE, "0,5,0.01,or_greater,suffix:s"), "set_invulnerable_for", "get_invulnerable_for");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "health"), "set_health", "get_health");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "uses_health"), "set_uses_health", "get_uses_health");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "invulnerable"), "set_invulnerable", "is_invulnerable");

	ADD_SIGNAL(MethodInfo("hurt", PropertyInfo(Variant::OBJECT, "hitbox", PROPERTY_HINT_NODE_TYPE, "Hitbox")));
	ADD_SIGNAL(MethodInfo("died"));
}

bool Hurtbox::receive(Hitbox *p_hitbox) {
	double now = Time::get_singleton()->get_ticks_msec() / 1000.0;
	if (invulnerable || now < until || !p_hitbox) {
		return false;
	}
	if (invulnerable_for > 0.0) {
		until = now + invulnerable_for;
	}
	if (uses_health) {
		health -= p_hitbox->get_damage();
	}
	emit_signal("hurt", p_hitbox);
	if (uses_health && health <= 0.0) {
		emit_signal("died");
	}
	return true;
}

} // namespace toolbox
