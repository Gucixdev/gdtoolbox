#pragma once

// Hurtbox: damage receiver with a short invulnerability window and an optional health total.

#include <godot_cpp/classes/area2d.hpp>

namespace toolbox {

using namespace godot;

class Hitbox;

class Hurtbox : public Area2D {
	GDCLASS(Hurtbox, Area2D)

	StringName team = "enemy";
	double invulnerable_for = 0.0;
	double health = 0.0;
	bool uses_health = false;
	bool invulnerable = false;
	double until = 0.0;

protected:
	static void _bind_methods();

public:
	Hurtbox();

	void set_team(const StringName &p_team) { team = p_team; }
	StringName get_team() const { return team; }
	void set_invulnerable_for(double p_v) { invulnerable_for = p_v; }
	double get_invulnerable_for() const { return invulnerable_for; }
	void set_health(double p_v) { health = p_v; }
	double get_health() const { return health; }
	void set_uses_health(bool p_on) { uses_health = p_on; }
	bool get_uses_health() const { return uses_health; }
	void set_invulnerable(bool p_on) { invulnerable = p_on; }
	bool is_invulnerable() const { return invulnerable; }

	// Called by a Hitbox. True when the hit counted.
	bool receive(Hitbox *p_hitbox);
};

} // namespace toolbox
