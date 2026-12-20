#include "jump.h"

#include <godot_cpp/classes/character_body2d.hpp>
#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

template <class Body, class Vec>
static void set_up_speed(Body *b, double speed) {
	Vec up = b->get_up_direction();
	b->set_velocity(b->get_velocity().slide(up) + up * speed);
}

template <class Body, class Vec>
static void cut_rise(Body *b, double keep) {
	Vec up = b->get_up_direction();
	Vec v = b->get_velocity();
	double rise = v.dot(up);
	if (rise > 0.0) {
		b->set_velocity(v - up * rise * (1.0 - keep));
	}
}

void CoyoteJump::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_jump_action", "action"), &CoyoteJump::set_jump_action);
	ClassDB::bind_method(D_METHOD("get_jump_action"), &CoyoteJump::get_jump_action);
	ClassDB::bind_method(D_METHOD("set_jump_speed", "speed"), &CoyoteJump::set_jump_speed);
	ClassDB::bind_method(D_METHOD("get_jump_speed"), &CoyoteJump::get_jump_speed);
	ClassDB::bind_method(D_METHOD("set_coyote_time", "seconds"), &CoyoteJump::set_coyote_time);
	ClassDB::bind_method(D_METHOD("get_coyote_time"), &CoyoteJump::get_coyote_time);
	ClassDB::bind_method(D_METHOD("set_buffer_time", "seconds"), &CoyoteJump::set_buffer_time);
	ClassDB::bind_method(D_METHOD("get_buffer_time"), &CoyoteJump::get_buffer_time);
	ClassDB::bind_method(D_METHOD("set_enabled", "enabled"), &CoyoteJump::set_enabled);
	ClassDB::bind_method(D_METHOD("is_enabled"), &CoyoteJump::is_enabled);
	ClassDB::bind_method(D_METHOD("step", "delta", "on_floor", "pressed"), &CoyoteJump::step);
	ClassDB::bind_method(D_METHOD("perform", "body", "speed"), &CoyoteJump::perform);

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "jump_action"), "set_jump_action", "get_jump_action");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "jump_speed", PROPERTY_HINT_NONE, "suffix:px/s"), "set_jump_speed", "get_jump_speed");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "coyote_time", PROPERTY_HINT_RANGE, "0,1,0.01,suffix:s"), "set_coyote_time", "get_coyote_time");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "buffer_time", PROPERTY_HINT_RANGE, "0,1,0.01,suffix:s"), "set_buffer_time", "get_buffer_time");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "enabled"), "set_enabled", "is_enabled");

	ADD_SIGNAL(MethodInfo("jumped"));
}

bool CoyoteJump::on_body(Node *&r_body) const {
	r_body = get_parent();
	return Object::cast_to<CharacterBody2D>(r_body) || Object::cast_to<CharacterBody3D>(r_body);
}

bool CoyoteJump::step(double p_delta, bool p_on_floor, bool p_pressed) {
	if (p_on_floor) {
		coyote = coyote_time;
		jumping = false;
	} else {
		coyote = Math::max(coyote - p_delta, 0.0);
	}
	buffer = p_pressed ? buffer_time : Math::max(buffer - p_delta, 0.0);
	if (buffer > 0.0 && coyote > 0.0 && !jumping) {
		buffer = 0.0;
		coyote = 0.0;
		jumping = true;
		return true;
	}
	return false;
}

void CoyoteJump::perform(Node *p_body, double p_speed) {
	if (CharacterBody2D *b2 = Object::cast_to<CharacterBody2D>(p_body)) {
		set_up_speed<CharacterBody2D, Vector2>(b2, p_speed);
	} else if (CharacterBody3D *b3 = Object::cast_to<CharacterBody3D>(p_body)) {
		set_up_speed<CharacterBody3D, Vector3>(b3, p_speed);
	} else {
		return;
	}
	emit_signal("jumped");
}

void CoyoteJump::_physics_process(double p_delta) {
	Node *body;
	if (!enabled || Engine::get_singleton()->is_editor_hint() || !on_body(body)) {
		return;
	}
	bool floor = body->call("is_on_floor");
	if (step(p_delta, floor, Input::get_singleton()->is_action_just_pressed(jump_action))) {
		perform(body, jump_speed);
	}
}

// ---- XJump -----------------------------------------------------------------------------

void XJump::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_max_air_jumps", "count"), &XJump::set_max_air_jumps);
	ClassDB::bind_method(D_METHOD("get_max_air_jumps"), &XJump::get_max_air_jumps);
	ClassDB::bind_method(D_METHOD("set_air_jump_speed", "speed"), &XJump::set_air_jump_speed);
	ClassDB::bind_method(D_METHOD("get_air_jump_speed"), &XJump::get_air_jump_speed);
	ClassDB::bind_method(D_METHOD("set_release_cut", "factor"), &XJump::set_release_cut);
	ClassDB::bind_method(D_METHOD("get_release_cut"), &XJump::get_release_cut);
	ClassDB::bind_method(D_METHOD("get_air_jumps_used"), &XJump::get_air_jumps_used);
	ClassDB::bind_method(D_METHOD("step_x", "delta", "on_floor", "pressed"), &XJump::step_x);

	ADD_PROPERTY(PropertyInfo(Variant::INT, "max_air_jumps", PROPERTY_HINT_RANGE, "0,10,1,or_greater"), "set_max_air_jumps", "get_max_air_jumps");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "air_jump_speed", PROPERTY_HINT_NONE, "suffix:px/s"), "set_air_jump_speed", "get_air_jump_speed");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "release_cut", PROPERTY_HINT_RANGE, "0,1,0.01"), "set_release_cut", "get_release_cut");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "air_jumps_used", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_air_jumps_used");

	ADD_SIGNAL(MethodInfo("air_jumped", PropertyInfo(Variant::INT, "count")));
}

int64_t XJump::step_x(double p_delta, bool p_on_floor, bool p_pressed) {
	if (p_on_floor) {
		air_jumps_used = 0;
	}
	if (step(p_delta, p_on_floor, p_pressed)) {
		return 1;
	}
	if (p_pressed && !p_on_floor && coyote <= 0.0 && air_jumps_used < max_air_jumps) {
		air_jumps_used++;
		buffer = 0.0;
		return 2;
	}
	return 0;
}

void XJump::_physics_process(double p_delta) {
	Node *body;
	if (!enabled || Engine::get_singleton()->is_editor_hint() || !on_body(body)) {
		return;
	}
	Input *in = Input::get_singleton();
	bool floor = body->call("is_on_floor");
	int64_t kind = step_x(p_delta, floor, in->is_action_just_pressed(jump_action));
	if (kind == 1) {
		perform(body, jump_speed);
	} else if (kind == 2) {
		double speed = air_jump_speed > 0.0 ? air_jump_speed : jump_speed;
		if (CharacterBody2D *b2 = Object::cast_to<CharacterBody2D>(body)) {
			set_up_speed<CharacterBody2D, Vector2>(b2, speed);
		} else if (CharacterBody3D *b3 = Object::cast_to<CharacterBody3D>(body)) {
			set_up_speed<CharacterBody3D, Vector3>(b3, speed);
		}
		emit_signal("air_jumped", air_jumps_used);
	}
	if (release_cut < 1.0 && in->is_action_just_released(jump_action)) {
		if (CharacterBody2D *b2 = Object::cast_to<CharacterBody2D>(body)) {
			cut_rise<CharacterBody2D, Vector2>(b2, release_cut);
		} else if (CharacterBody3D *b3 = Object::cast_to<CharacterBody3D>(body)) {
			cut_rise<CharacterBody3D, Vector3>(b3, release_cut);
		}
	}
}

} // namespace toolbox
