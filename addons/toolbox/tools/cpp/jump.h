#pragma once

// CoyoteJump / XJump: jump feel for a CharacterBody2D or CharacterBody3D parent.

#include <godot_cpp/classes/node.hpp>

namespace toolbox {

using namespace godot;

// Coyote time (still jump a moment after leaving a ledge) and jump buffering (a press just before
// landing fires on touchdown). Add it as a child of the body, set jump_speed, keep moving the
// body yourself.
class CoyoteJump : public Node {
	GDCLASS(CoyoteJump, Node)

protected:
	StringName jump_action = "ui_accept";
	double jump_speed = 400.0;
	double coyote_time = 0.1;
	double buffer_time = 0.1;
	bool enabled = true;

	double coyote = 0.0;
	double buffer = 0.0;
	bool jumping = false;

	static void _bind_methods();
	bool on_body(Node *&r_body) const;

public:
	void set_jump_action(const StringName &p_a) { jump_action = p_a; }
	StringName get_jump_action() const { return jump_action; }
	void set_jump_speed(double p_v) { jump_speed = p_v; }
	double get_jump_speed() const { return jump_speed; }
	void set_coyote_time(double p_v) { coyote_time = p_v; }
	double get_coyote_time() const { return coyote_time; }
	void set_buffer_time(double p_v) { buffer_time = p_v; }
	double get_buffer_time() const { return buffer_time; }
	void set_enabled(bool p_on) { enabled = p_on; }
	bool is_enabled() const { return enabled; }

	// What happens this frame, pure so it can be tested without a body. True = jump now.
	bool step(double p_delta, bool p_on_floor, bool p_pressed);
	// Replaces whatever moves the body along up_direction by up * speed.
	void perform(Node *p_body, double p_speed);
	void _physics_process(double p_delta) override;
};

// CoyoteJump plus extra jumps in the air and a variable height: releasing the button while
// rising cuts the jump short.
class XJump : public CoyoteJump {
	GDCLASS(XJump, CoyoteJump)

	int64_t max_air_jumps = 1;
	double air_jump_speed = 0.0; // 0 = jump_speed
	double release_cut = 0.5; // upward speed multiplier on release while rising, 1 = no cut
	int64_t air_jumps_used = 0;

protected:
	static void _bind_methods();

public:
	void set_max_air_jumps(int64_t p_v) { max_air_jumps = p_v; }
	int64_t get_max_air_jumps() const { return max_air_jumps; }
	void set_air_jump_speed(double p_v) { air_jump_speed = p_v; }
	double get_air_jump_speed() const { return air_jump_speed; }
	void set_release_cut(double p_v) { release_cut = p_v; }
	double get_release_cut() const { return release_cut; }
	int64_t get_air_jumps_used() const { return air_jumps_used; }

	// 0 nothing, 1 ground jump, 2 air jump.
	int64_t step_x(double p_delta, bool p_on_floor, bool p_pressed);
	void _physics_process(double p_delta) override;
};

} // namespace toolbox
