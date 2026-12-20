#pragma once

// Movement templates: bodies that play when dropped in a scene. Each has a pure step() so the
// movement can be tested and reused without a scene.

#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/character_body2d.hpp>
#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/spring_arm3d.hpp>

namespace toolbox {

using namespace godot;

// Side-scroller: run with acceleration, gravity, jump. Set own_jump = false when a CoyoteJump or
// XJump child handles jumping.
class PlatformerMover : public CharacterBody2D {
	GDCLASS(PlatformerMover, CharacterBody2D)

	double run_speed = 220.0;
	double acceleration = 1600.0;
	double friction = 1800.0;
	double air_control = 0.6;
	double jump_speed = 420.0;
	double gravity_scale = 1.0;
	double max_fall_speed = 900.0;
	bool own_jump = true;
	StringName left_action = "ui_left";
	StringName right_action = "ui_right";
	StringName jump_action = "ui_accept";
	double gravity = 980.0;

protected:
	static void _bind_methods();

public:
	PlatformerMover();

#define TBX_ACC(type, name) \
	void set_##name(type p_v) { name = p_v; } \
	type get_##name() const { return name; }
	TBX_ACC(double, run_speed)
	TBX_ACC(double, acceleration)
	TBX_ACC(double, friction)
	TBX_ACC(double, air_control)
	TBX_ACC(double, jump_speed)
	TBX_ACC(double, gravity_scale)
	TBX_ACC(double, max_fall_speed)
	TBX_ACC(bool, own_jump)
	TBX_ACC(const StringName &, left_action)
	TBX_ACC(const StringName &, right_action)
	TBX_ACC(const StringName &, jump_action)
	TBX_ACC(double, gravity)

	Vector2 step(Vector2 p_v, double p_delta, double p_axis, bool p_on_floor, bool p_jump) const;
	void _physics_process(double p_delta) override;
};

// Top-down: eight-way walk with acceleration and an optional dash. `facing` is the last non-zero
// direction.
class TopDownMover : public CharacterBody2D {
	GDCLASS(TopDownMover, CharacterBody2D)

	double speed = 180.0;
	double acceleration = 1400.0;
	double friction = 1600.0;
	double dash_speed = 520.0;
	double dash_time = 0.15;
	double dash_cooldown = 0.6;
	StringName left_action = "ui_left";
	StringName right_action = "ui_right";
	StringName up_action = "ui_up";
	StringName down_action = "ui_down";
	StringName dash_action; // empty = no dash
	Vector2 facing = Vector2(0, 1);
	double dash_left = 0.0;
	double cooldown = 0.0;

protected:
	static void _bind_methods();

public:
	TBX_ACC(double, speed)
	TBX_ACC(double, acceleration)
	TBX_ACC(double, friction)
	TBX_ACC(double, dash_speed)
	TBX_ACC(double, dash_time)
	TBX_ACC(double, dash_cooldown)
	TBX_ACC(const StringName &, left_action)
	TBX_ACC(const StringName &, right_action)
	TBX_ACC(const StringName &, up_action)
	TBX_ACC(const StringName &, down_action)
	TBX_ACC(const StringName &, dash_action)
	Vector2 get_facing() const { return facing; }

	bool dash(Vector2 p_direction);
	Vector2 step(Vector2 p_v, double p_delta, Vector2 p_input);
	void _physics_process(double p_delta) override;
};

// First person: the body turns left and right, the camera pitches. Mouse is captured while it
// runs, ui_cancel releases it.
class FirstPersonController : public CharacterBody3D {
	GDCLASS(FirstPersonController, CharacterBody3D)

	int64_t camera_id = 0;
	double walk_speed = 5.0;
	double sprint_speed = 8.0;
	double jump_speed = 5.0;
	double acceleration = 40.0;
	double air_control = 0.3;
	double mouse_sensitivity = 0.0022;
	double pitch_limit = 85.0;
	bool capture_mouse = true;
	StringName forward_action = "ui_up";
	StringName back_action = "ui_down";
	StringName left_action = "ui_left";
	StringName right_action = "ui_right";
	StringName jump_action = "ui_accept";
	StringName sprint_action;
	double gravity = 9.8;
	double pitch = 0.0;

protected:
	static void _bind_methods();

public:
	FirstPersonController();

	void set_camera(Camera3D *p_camera);
	Camera3D *get_camera() const;
	TBX_ACC(double, walk_speed)
	TBX_ACC(double, sprint_speed)
	TBX_ACC(double, jump_speed)
	TBX_ACC(double, acceleration)
	TBX_ACC(double, air_control)
	TBX_ACC(double, mouse_sensitivity)
	TBX_ACC(double, pitch_limit)
	TBX_ACC(bool, capture_mouse)
	TBX_ACC(const StringName &, forward_action)
	TBX_ACC(const StringName &, back_action)
	TBX_ACC(const StringName &, left_action)
	TBX_ACC(const StringName &, right_action)
	TBX_ACC(const StringName &, jump_action)
	TBX_ACC(const StringName &, sprint_action)
	TBX_ACC(double, gravity)

	void look(Vector2 p_relative);
	// input.y < 0 is forward, as Input.get_vector gives it.
	Vector3 step(Vector3 p_v, double p_delta, Vector2 p_input, bool p_on_floor, bool p_jump, bool p_sprint) const;
	void _ready() override;
	void _physics_process(double p_delta) override;
	void _unhandled_input(const Ref<InputEvent> &p_event) override;
};

// Third person: walks relative to an orbiting camera and turns toward where it goes. It builds
// its own SpringArm3D + Camera3D at runtime, so nothing has to be set up in the scene.
class ThirdPersonController : public CharacterBody3D {
	GDCLASS(ThirdPersonController, CharacterBody3D)

	double walk_speed = 5.0;
	double jump_speed = 5.0;
	double acceleration = 30.0;
	double turn_speed = 12.0;
	double mouse_sensitivity = 0.003;
	double arm_length = 4.0;
	double pivot_height = 1.5;
	double pitch_min = -60.0;
	double pitch_max = 30.0;
	StringName forward_action = "ui_up";
	StringName back_action = "ui_down";
	StringName left_action = "ui_left";
	StringName right_action = "ui_right";
	StringName jump_action = "ui_accept";
	int64_t model_id = 0;
	double gravity = 9.8;
	int64_t pivot_id = 0;
	int64_t camera_id = 0;
	double yaw = 0.0;
	double pitch = -0.2617993877991494; // -15 degrees

	void apply_camera();

protected:
	static void _bind_methods();

public:
	ThirdPersonController();

	TBX_ACC(double, walk_speed)
	TBX_ACC(double, jump_speed)
	TBX_ACC(double, acceleration)
	TBX_ACC(double, turn_speed)
	TBX_ACC(double, mouse_sensitivity)
	TBX_ACC(double, arm_length)
	TBX_ACC(double, pivot_height)
	TBX_ACC(double, pitch_min)
	TBX_ACC(double, pitch_max)
	TBX_ACC(const StringName &, forward_action)
	TBX_ACC(const StringName &, back_action)
	TBX_ACC(const StringName &, left_action)
	TBX_ACC(const StringName &, right_action)
	TBX_ACC(const StringName &, jump_action)
	TBX_ACC(double, gravity)
	void set_model(Node3D *p_model);
	Node3D *get_model() const;
	Node3D *get_pivot() const;
	Camera3D *get_camera() const;

	void orbit(Vector2 p_relative);
	Vector3 step(Vector3 p_v, double p_delta, Vector2 p_input, bool p_on_floor, bool p_jump) const;
	void _ready() override;
	void _physics_process(double p_delta) override;
	void _unhandled_input(const Ref<InputEvent> &p_event) override;
};

} // namespace toolbox
