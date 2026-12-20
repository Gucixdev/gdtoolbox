#include "movers.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/classes/input_event_mouse_button.hpp>
#include <godot_cpp/classes/input_event_mouse_motion.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

static bool editor() {
	return Engine::get_singleton()->is_editor_hint();
}

template <class T>
static T *by_id(int64_t p_id) {
	return p_id ? Object::cast_to<T>(UtilityFunctions::instance_from_id(p_id)) : nullptr;
}

static double setting(const char *p_name, double p_default) {
	return ProjectSettings::get_singleton()->get_setting(p_name, p_default);
}

// Binds set_x/get_x and the property in one line.
#define TBX_PROP(cls, vtype, name, ...) \
	ClassDB::bind_method(D_METHOD("set_" #name, #name), &cls::set_##name); \
	ClassDB::bind_method(D_METHOD("get_" #name), &cls::get_##name); \
	ADD_PROPERTY(PropertyInfo(vtype, #name, ##__VA_ARGS__), "set_" #name, "get_" #name);

// ---- PlatformerMover -------------------------------------------------------------------

PlatformerMover::PlatformerMover() {
	gravity = setting("physics/2d/default_gravity", 980.0);
}

void PlatformerMover::_bind_methods() {
	TBX_PROP(PlatformerMover, Variant::FLOAT, run_speed)
	TBX_PROP(PlatformerMover, Variant::FLOAT, acceleration)
	TBX_PROP(PlatformerMover, Variant::FLOAT, friction)
	TBX_PROP(PlatformerMover, Variant::FLOAT, air_control)
	TBX_PROP(PlatformerMover, Variant::FLOAT, jump_speed)
	TBX_PROP(PlatformerMover, Variant::FLOAT, gravity_scale)
	TBX_PROP(PlatformerMover, Variant::FLOAT, max_fall_speed)
	TBX_PROP(PlatformerMover, Variant::BOOL, own_jump)
	TBX_PROP(PlatformerMover, Variant::STRING_NAME, left_action)
	TBX_PROP(PlatformerMover, Variant::STRING_NAME, right_action)
	TBX_PROP(PlatformerMover, Variant::STRING_NAME, jump_action)
	ClassDB::bind_method(D_METHOD("set_gravity", "gravity"), &PlatformerMover::set_gravity);
	ClassDB::bind_method(D_METHOD("get_gravity"), &PlatformerMover::get_gravity);
	ClassDB::bind_method(D_METHOD("step", "v", "delta", "axis", "on_floor", "jump"), &PlatformerMover::step);
}

Vector2 PlatformerMover::step(Vector2 v, double delta, double axis, bool on_floor, bool jump) const {
	double control = on_floor ? 1.0 : air_control;
	if (axis != 0.0) {
		v.x = Math::move_toward((double)v.x, axis * run_speed, acceleration * control * delta);
	} else {
		v.x = Math::move_toward((double)v.x, 0.0, friction * control * delta);
	}
	if (!on_floor) {
		v.y = Math::min(v.y + gravity * gravity_scale * delta, max_fall_speed);
	} else if (jump) {
		v.y = -jump_speed;
	}
	return v;
}

void PlatformerMover::_physics_process(double p_delta) {
	if (editor()) {
		return;
	}
	Input *in = Input::get_singleton();
	set_velocity(step(get_velocity(), p_delta, in->get_axis(left_action, right_action), is_on_floor(),
			own_jump && in->is_action_just_pressed(jump_action)));
	move_and_slide();
}

// ---- TopDownMover ----------------------------------------------------------------------

void TopDownMover::_bind_methods() {
	TBX_PROP(TopDownMover, Variant::FLOAT, speed)
	TBX_PROP(TopDownMover, Variant::FLOAT, acceleration)
	TBX_PROP(TopDownMover, Variant::FLOAT, friction)
	TBX_PROP(TopDownMover, Variant::FLOAT, dash_speed)
	TBX_PROP(TopDownMover, Variant::FLOAT, dash_time)
	TBX_PROP(TopDownMover, Variant::FLOAT, dash_cooldown)
	TBX_PROP(TopDownMover, Variant::STRING_NAME, left_action)
	TBX_PROP(TopDownMover, Variant::STRING_NAME, right_action)
	TBX_PROP(TopDownMover, Variant::STRING_NAME, up_action)
	TBX_PROP(TopDownMover, Variant::STRING_NAME, down_action)
	TBX_PROP(TopDownMover, Variant::STRING_NAME, dash_action)
	ClassDB::bind_method(D_METHOD("get_facing"), &TopDownMover::get_facing);
	ADD_PROPERTY(PropertyInfo(Variant::VECTOR2, "facing", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_facing");
	ClassDB::bind_method(D_METHOD("dash", "direction"), &TopDownMover::dash);
	ClassDB::bind_method(D_METHOD("step", "v", "delta", "input"), &TopDownMover::step);
	ADD_SIGNAL(MethodInfo("dashed"));
}

bool TopDownMover::dash(Vector2 direction) {
	if (cooldown > 0.0) {
		return false;
	}
	Vector2 dir = direction != Vector2() ? direction : facing;
	set_velocity(dir.normalized() * dash_speed);
	dash_left = dash_time;
	cooldown = dash_cooldown;
	emit_signal("dashed");
	return true;
}

Vector2 TopDownMover::step(Vector2 v, double delta, Vector2 input) {
	cooldown = Math::max(cooldown - delta, 0.0);
	if (input != Vector2()) {
		facing = input.normalized();
	}
	if (dash_left > 0.0) {
		dash_left -= delta;
		return v;
	}
	if (input != Vector2()) {
		return v.move_toward(input * speed, acceleration * delta);
	}
	return v.move_toward(Vector2(), friction * delta);
}

void TopDownMover::_physics_process(double p_delta) {
	if (editor()) {
		return;
	}
	Input *in = Input::get_singleton();
	Vector2 input = in->get_vector(left_action, right_action, up_action, down_action);
	if (dash_action != StringName() && in->is_action_just_pressed(dash_action)) {
		dash(input);
	}
	set_velocity(step(get_velocity(), p_delta, input));
	move_and_slide();
}

// ---- FirstPersonController -------------------------------------------------------------

FirstPersonController::FirstPersonController() {
	gravity = setting("physics/3d/default_gravity", 9.8);
}

void FirstPersonController::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_camera", "camera"), &FirstPersonController::set_camera);
	ClassDB::bind_method(D_METHOD("get_camera"), &FirstPersonController::get_camera);
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "camera", PROPERTY_HINT_NODE_TYPE, "Camera3D"), "set_camera", "get_camera");
	TBX_PROP(FirstPersonController, Variant::FLOAT, walk_speed)
	TBX_PROP(FirstPersonController, Variant::FLOAT, sprint_speed)
	TBX_PROP(FirstPersonController, Variant::FLOAT, jump_speed)
	TBX_PROP(FirstPersonController, Variant::FLOAT, acceleration)
	TBX_PROP(FirstPersonController, Variant::FLOAT, air_control)
	TBX_PROP(FirstPersonController, Variant::FLOAT, mouse_sensitivity)
	TBX_PROP(FirstPersonController, Variant::FLOAT, pitch_limit)
	TBX_PROP(FirstPersonController, Variant::BOOL, capture_mouse)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, forward_action)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, back_action)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, left_action)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, right_action)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, jump_action)
	TBX_PROP(FirstPersonController, Variant::STRING_NAME, sprint_action)
	ClassDB::bind_method(D_METHOD("set_gravity", "gravity"), &FirstPersonController::set_gravity);
	ClassDB::bind_method(D_METHOD("get_gravity"), &FirstPersonController::get_gravity);
	ClassDB::bind_method(D_METHOD("look", "relative"), &FirstPersonController::look);
	ClassDB::bind_method(D_METHOD("step", "v", "delta", "input", "on_floor", "jump", "sprint"), &FirstPersonController::step);
}

void FirstPersonController::set_camera(Camera3D *p_camera) {
	camera_id = p_camera ? (int64_t)p_camera->get_instance_id() : 0;
}

Camera3D *FirstPersonController::get_camera() const {
	return by_id<Camera3D>(camera_id);
}

void FirstPersonController::_ready() {
	if (editor()) {
		return;
	}
	if (!get_camera()) {
		TypedArray<Node> kids = get_children();
		for (int i = 0; i < kids.size(); i++) {
			if (Camera3D *c = Object::cast_to<Camera3D>(kids[i])) {
				set_camera(c);
			}
		}
	}
	if (capture_mouse) {
		Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_CAPTURED);
	}
}

void FirstPersonController::_unhandled_input(const Ref<InputEvent> &p_event) {
	if (editor()) {
		return;
	}
	Input *in = Input::get_singleton();
	Ref<InputEventMouseMotion> mm = p_event;
	Ref<InputEventMouseButton> mb = p_event;
	if (mm.is_valid() && in->get_mouse_mode() == Input::MOUSE_MODE_CAPTURED) {
		look(mm->get_relative());
	} else if (p_event->is_action_pressed("ui_cancel")) {
		in->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);
	} else if (mb.is_valid() && mb->is_pressed() && capture_mouse) {
		in->set_mouse_mode(Input::MOUSE_MODE_CAPTURED);
	}
}

// Turn by a mouse delta in pixels.
void FirstPersonController::look(Vector2 relative) {
	rotate_y(-relative.x * mouse_sensitivity);
	pitch = Math::clamp(pitch - relative.y * mouse_sensitivity, Math::deg_to_rad(-pitch_limit), Math::deg_to_rad(pitch_limit));
	if (Camera3D *c = get_camera()) {
		Vector3 r = c->get_rotation();
		r.x = pitch;
		c->set_rotation(r);
	}
}

Vector3 FirstPersonController::step(Vector3 v, double delta, Vector2 input, bool on_floor, bool jump, bool sprint) const {
	Vector3 wish = get_global_transform().basis.xform(Vector3(input.x, 0, input.y)).normalized() * (sprint ? sprint_speed : walk_speed);
	double rate = acceleration * (on_floor ? 1.0 : air_control) * delta;
	v.x = Math::move_toward((double)v.x, (double)wish.x, rate);
	v.z = Math::move_toward((double)v.z, (double)wish.z, rate);
	if (!on_floor) {
		v.y -= gravity * delta;
	} else if (jump) {
		v.y = jump_speed;
	}
	return v;
}

void FirstPersonController::_physics_process(double p_delta) {
	if (editor()) {
		return;
	}
	Input *in = Input::get_singleton();
	Vector2 input = in->get_vector(left_action, right_action, forward_action, back_action);
	bool sprint = sprint_action != StringName() && in->is_action_pressed(sprint_action);
	set_velocity(step(get_velocity(), p_delta, input, is_on_floor(), in->is_action_just_pressed(jump_action), sprint));
	move_and_slide();
}

// ---- ThirdPersonController -------------------------------------------------------------

ThirdPersonController::ThirdPersonController() {
	gravity = setting("physics/3d/default_gravity", 9.8);
}

void ThirdPersonController::_bind_methods() {
	TBX_PROP(ThirdPersonController, Variant::FLOAT, walk_speed)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, jump_speed)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, acceleration)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, turn_speed)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, mouse_sensitivity)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, arm_length)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, pivot_height)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, pitch_min)
	TBX_PROP(ThirdPersonController, Variant::FLOAT, pitch_max)
	TBX_PROP(ThirdPersonController, Variant::STRING_NAME, forward_action)
	TBX_PROP(ThirdPersonController, Variant::STRING_NAME, back_action)
	TBX_PROP(ThirdPersonController, Variant::STRING_NAME, left_action)
	TBX_PROP(ThirdPersonController, Variant::STRING_NAME, right_action)
	TBX_PROP(ThirdPersonController, Variant::STRING_NAME, jump_action)
	ClassDB::bind_method(D_METHOD("set_gravity", "gravity"), &ThirdPersonController::set_gravity);
	ClassDB::bind_method(D_METHOD("get_gravity"), &ThirdPersonController::get_gravity);
	ClassDB::bind_method(D_METHOD("set_model", "model"), &ThirdPersonController::set_model);
	ClassDB::bind_method(D_METHOD("get_model"), &ThirdPersonController::get_model);
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "model", PROPERTY_HINT_NODE_TYPE, "Node3D"), "set_model", "get_model");
	ClassDB::bind_method(D_METHOD("get_pivot"), &ThirdPersonController::get_pivot);
	ClassDB::bind_method(D_METHOD("get_camera"), &ThirdPersonController::get_camera);
	ClassDB::bind_method(D_METHOD("orbit", "relative"), &ThirdPersonController::orbit);
	ClassDB::bind_method(D_METHOD("step", "v", "delta", "input", "on_floor", "jump"), &ThirdPersonController::step);
}

void ThirdPersonController::set_model(Node3D *p_model) {
	model_id = p_model ? (int64_t)p_model->get_instance_id() : 0;
}
Node3D *ThirdPersonController::get_model() const { return by_id<Node3D>(model_id); }
Node3D *ThirdPersonController::get_pivot() const { return by_id<Node3D>(pivot_id); }
Camera3D *ThirdPersonController::get_camera() const { return by_id<Camera3D>(camera_id); }

void ThirdPersonController::_ready() {
	if (editor()) {
		return;
	}
	Node3D *pivot = memnew(Node3D);
	pivot->set_name("CameraPivot");
	pivot->set_as_top_level(true);
	add_child(pivot);
	SpringArm3D *arm = memnew(SpringArm3D);
	arm->set_length(arm_length);
	arm->add_excluded_object(get_rid());
	pivot->add_child(arm);
	Camera3D *cam = memnew(Camera3D);
	arm->add_child(cam);
	cam->make_current();
	pivot_id = (int64_t)pivot->get_instance_id();
	camera_id = (int64_t)cam->get_instance_id();
	Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_CAPTURED);
	apply_camera();
}

void ThirdPersonController::apply_camera() {
	if (Node3D *p = get_pivot()) {
		p->set_rotation(Vector3(pitch, yaw, 0.0));
	}
}

void ThirdPersonController::orbit(Vector2 relative) {
	yaw -= relative.x * mouse_sensitivity;
	pitch = Math::clamp(pitch - relative.y * mouse_sensitivity, Math::deg_to_rad(pitch_min), Math::deg_to_rad(pitch_max));
	apply_camera();
}

void ThirdPersonController::_unhandled_input(const Ref<InputEvent> &p_event) {
	if (editor()) {
		return;
	}
	Input *in = Input::get_singleton();
	Ref<InputEventMouseMotion> mm = p_event;
	if (mm.is_valid() && in->get_mouse_mode() == Input::MOUSE_MODE_CAPTURED) {
		orbit(mm->get_relative());
	} else if (p_event->is_action_pressed("ui_cancel")) {
		in->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);
	}
}

// Walk direction is relative to the camera yaw. input.y < 0 is forward.
Vector3 ThirdPersonController::step(Vector3 v, double delta, Vector2 input, bool on_floor, bool jump) const {
	Vector3 wish = Basis(Vector3(0, 1, 0), yaw).xform(Vector3(input.x, 0, input.y));
	wish = wish.normalized() * walk_speed;
	v.x = Math::move_toward((double)v.x, (double)wish.x, acceleration * delta);
	v.z = Math::move_toward((double)v.z, (double)wish.z, acceleration * delta);
	if (!on_floor) {
		v.y -= gravity * delta;
	} else if (jump) {
		v.y = jump_speed;
	}
	return v;
}

void ThirdPersonController::_physics_process(double p_delta) {
	if (editor()) {
		return;
	}
	if (Node3D *p = get_pivot()) {
		p->set_global_position(get_global_position() + Vector3(0, 1, 0) * pivot_height);
	}
	Input *in = Input::get_singleton();
	Vector2 input = in->get_vector(left_action, right_action, forward_action, back_action);
	set_velocity(step(get_velocity(), p_delta, input, is_on_floor(), in->is_action_just_pressed(jump_action)));
	move_and_slide();
	Vector3 v = get_velocity();
	Vector3 flat(v.x, 0.0, v.z);
	if (Node3D *m = get_model(); m && flat.length() > 0.1) {
		Vector3 r = m->get_rotation();
		r.y = Math::lerp_angle((double)r.y, Math::atan2(-(double)flat.x, -(double)flat.z), turn_speed * p_delta);
		m->set_rotation(r);
	}
}

} // namespace toolbox
