#pragma once

// Hitbox: damage dealer. Switch `active` on during the attack frames (or let HitboxFrames do it
// from the animation) and every Hurtbox of another team it touches is hurt once per activation.

#include <godot_cpp/classes/area2d.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <set>

namespace toolbox {

using namespace godot;

class Hurtbox;

class Hitbox : public Area2D {
	GDCLASS(Hitbox, Area2D)

	double damage = 10.0;
	double knockback = 200.0;
	StringName team = "player";
	Dictionary payload;
	bool active = false;
	std::set<uint64_t> already;

protected:
	static void _bind_methods();

public:
	Hitbox();

	void set_damage(double p_v) { damage = p_v; }
	double get_damage() const { return damage; }
	void set_knockback(double p_v) { knockback = p_v; }
	double get_knockback() const { return knockback; }
	void set_team(const StringName &p_team) { team = p_team; }
	StringName get_team() const { return team; }
	void set_payload(const Dictionary &p_payload) { payload = p_payload; }
	Dictionary get_payload() const { return payload; }
	void set_active(bool p_on);
	bool is_active() const { return active; }

	void scan();
	void on_area_entered(Area2D *p_area);
	Vector2 knockback_vector() const;
	void swing(double p_seconds);

	void _ready() override;
};

} // namespace toolbox
