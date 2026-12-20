#pragma once

// Hfsm: a state that holds states, so they nest. The root (parent is not an FsmState) drives the
// whole tree; change("Grounded/Run") takes a path and only leaves/enters the part that differs.

#include "fsm.h"

#include <godot_cpp/variant/typed_array.hpp>

#include <deque>
#include <vector>

namespace toolbox {

class Hfsm : public FsmState {
	GDCLASS(Hfsm, FsmState)

	StringName initial;
	bool active = true;
	Dictionary children; // name -> FsmState
	std::vector<int64_t> chain; // instance ids, root side first, leaf last
	bool changing = false;
	std::deque<std::pair<StringName, Dictionary>> queue;

	void collect();
	bool is_root() const;
	Hfsm *get_root();
	StringName first_child_name(Hfsm *p_node) const;
	bool resolve(const String &p_path, std::vector<FsmState *> &r_out);
	FsmState *at(size_t p_i) const;

protected:
	static void _bind_methods();

public:
	void set_initial(const StringName &p_initial) { initial = p_initial; }
	StringName get_initial() const { return initial; }
	void set_active(bool p_active) { active = p_active; }
	bool is_active() const { return active; }

	TypedArray<Node> get_chain() const;
	String current_path() const;
	bool is_in(const String &p_path) const;
	bool change(const StringName &p_to, const Dictionary &p_msg = Dictionary()) override;

	void _ready() override;
	void _process(double p_delta) override;
	void _physics_process(double p_delta) override;
	void _unhandled_input(const Ref<InputEvent> &p_event) override;
};

} // namespace toolbox
