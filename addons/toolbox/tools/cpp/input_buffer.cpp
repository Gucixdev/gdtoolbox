#include "input_buffer.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

InputBuffer::InputBuffer() {
	actions.push_back("ui_accept");
}

void InputBuffer::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_actions", "actions"), &InputBuffer::set_actions);
	ClassDB::bind_method(D_METHOD("get_actions"), &InputBuffer::get_actions);
	ClassDB::bind_method(D_METHOD("set_window", "seconds"), &InputBuffer::set_window);
	ClassDB::bind_method(D_METHOD("get_window"), &InputBuffer::get_window);
	ClassDB::bind_method(D_METHOD("press", "action"), &InputBuffer::press);
	ClassDB::bind_method(D_METHOD("peek", "action"), &InputBuffer::peek);
	ClassDB::bind_method(D_METHOD("consume", "action"), &InputBuffer::consume);
	ClassDB::bind_method(D_METHOD("age", "action"), &InputBuffer::age);
	ClassDB::bind_method(D_METHOD("clear"), &InputBuffer::clear);

	ADD_PROPERTY(PropertyInfo(Variant::PACKED_STRING_ARRAY, "actions"), "set_actions", "get_actions");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "window", PROPERTY_HINT_RANGE, "0,2,0.01,suffix:s"), "set_window", "get_window");
}

void InputBuffer::press(const StringName &p_action) {
	pressed[p_action] = clock;
}

bool InputBuffer::peek(const StringName &p_action) const {
	return pressed.has(p_action) && clock - (double)pressed[p_action] <= window;
}

bool InputBuffer::consume(const StringName &p_action) {
	if (!peek(p_action)) {
		return false;
	}
	pressed.erase(p_action);
	return true;
}

double InputBuffer::age(const StringName &p_action) const {
	return pressed.has(p_action) ? clock - (double)pressed[p_action] : -1.0;
}

void InputBuffer::_process(double p_delta) {
	clock += p_delta;
}

void InputBuffer::_input(const Ref<InputEvent> &p_event) {
	if (Engine::get_singleton()->is_editor_hint()) {
		return;
	}
	for (int i = 0; i < actions.size(); i++) {
		if (p_event->is_action_pressed(actions[i], false, true)) {
			press(StringName(actions[i]));
		}
	}
}

} // namespace toolbox
