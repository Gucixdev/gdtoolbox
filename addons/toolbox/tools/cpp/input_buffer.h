#pragma once

// InputBuffer: remembers recent action presses so a move can still fire a few frames late.

#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

namespace toolbox {

using namespace godot;

class InputBuffer : public Node {
	GDCLASS(InputBuffer, Node)

	PackedStringArray actions;
	double window = 0.15;
	Dictionary pressed; // action -> time of the latest unconsumed press, on the buffer's clock
	double clock = 0.0;

protected:
	static void _bind_methods();

public:
	InputBuffer();

	void set_actions(const PackedStringArray &p_actions) { actions = p_actions; }
	PackedStringArray get_actions() const { return actions; }
	void set_window(double p_window) { window = p_window; }
	double get_window() const { return window; }

	void press(const StringName &p_action);
	bool peek(const StringName &p_action) const;
	bool consume(const StringName &p_action);
	double age(const StringName &p_action) const;
	void clear() { pressed.clear(); }

	void _process(double p_delta) override;
	void _input(const Ref<InputEvent> &p_event) override;
};

} // namespace toolbox
