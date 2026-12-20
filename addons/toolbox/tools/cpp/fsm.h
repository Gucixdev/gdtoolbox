#pragma once

// FsmState and Fsm: flat finite state machine. Hfsm (hfsm.h) nests them.

#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/gdvirtual.gen.inc>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string_name.hpp>

#include <deque>
#include <utility>

namespace toolbox {

using namespace godot;

// One state. Child of an Fsm or Hfsm; extend it in GDScript and override _enter, _exit,
// _update, _physics_update, _handle_input. The signals fire too, for code without a script.
class FsmState : public Node {
	GDCLASS(FsmState, Node)

	int64_t machine_id = 0;

protected:
	static void _bind_methods();

public:
	GDVIRTUAL2(_enter, StringName, Dictionary);
	GDVIRTUAL1(_exit, StringName);
	GDVIRTUAL1(_update, double);
	GDVIRTUAL1(_physics_update, double);
	GDVIRTUAL1R(bool, _handle_input, Ref<InputEvent>);

	void set_machine(Node *p_machine);
	Node *get_machine() const;

	// Moves the owning machine to another state. Hfsm overrides it for its own root.
	virtual bool change(const StringName &p_to, const Dictionary &p_msg = Dictionary());

	// Called by machines: hook first, then the signal.
	void enter_state(const StringName &p_prev, const Dictionary &p_msg);
	void exit_state(const StringName &p_next);
	void run_update(double p_delta);
	void run_physics_update(double p_delta);
	bool run_input(const Ref<InputEvent> &p_event);
};

class Fsm : public Node {
	GDCLASS(Fsm, Node)

	StringName initial;
	bool active = true;
	StringName previous;
	int64_t current_id = 0;
	Dictionary states;
	bool changing = false;
	std::deque<std::pair<StringName, Dictionary>> queue;

	void collect();

protected:
	static void _bind_methods();

public:
	void set_initial(const StringName &p_initial) { initial = p_initial; }
	StringName get_initial() const { return initial; }
	void set_active(bool p_active) { active = p_active; }
	bool is_active() const { return active; }

	FsmState *get_current() const;
	StringName get_previous() const { return previous; }
	Dictionary get_states() const { return states; }

	bool has_state(const StringName &p_name) const { return states.has(p_name); }
	bool is_in(const StringName &p_name) const;
	bool change(const StringName &p_to, const Dictionary &p_msg = Dictionary());
	bool back(const Dictionary &p_msg = Dictionary());

	void _ready() override;
	void _process(double p_delta) override;
	void _physics_process(double p_delta) override;
	void _unhandled_input(const Ref<InputEvent> &p_event) override;
};

} // namespace toolbox
