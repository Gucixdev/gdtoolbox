#include "fsm.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

static bool editor() {
	return Engine::get_singleton()->is_editor_hint();
}

static Object *alive(int64_t p_id) {
	return p_id ? UtilityFunctions::instance_from_id(p_id) : nullptr;
}

void FsmState::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_machine", "machine"), &FsmState::set_machine);
	ClassDB::bind_method(D_METHOD("get_machine"), &FsmState::get_machine);
	ClassDB::bind_method(D_METHOD("change", "to", "msg"), &FsmState::change, DEFVAL(Dictionary()));
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "machine", PROPERTY_HINT_NODE_TYPE, "Node", PROPERTY_USAGE_NONE), "set_machine", "get_machine");

	ADD_SIGNAL(MethodInfo("entered", PropertyInfo(Variant::STRING_NAME, "prev"), PropertyInfo(Variant::DICTIONARY, "msg")));
	ADD_SIGNAL(MethodInfo("exited", PropertyInfo(Variant::STRING_NAME, "next")));

	GDVIRTUAL_BIND(_enter, "prev", "msg");
	GDVIRTUAL_BIND(_exit, "next");
	GDVIRTUAL_BIND(_update, "delta");
	GDVIRTUAL_BIND(_physics_update, "delta");
	GDVIRTUAL_BIND(_handle_input, "event");
}

void FsmState::set_machine(Node *p_machine) {
	machine_id = p_machine ? (int64_t)p_machine->get_instance_id() : 0;
}

Node *FsmState::get_machine() const {
	return Object::cast_to<Node>(alive(machine_id));
}

bool FsmState::change(const StringName &p_to, const Dictionary &p_msg) {
	Node *m = get_machine();
	return m ? (bool)m->call("change", p_to, p_msg) : false;
}

void FsmState::enter_state(const StringName &p_prev, const Dictionary &p_msg) {
	GDVIRTUAL_CALL(_enter, p_prev, p_msg);
	emit_signal("entered", p_prev, p_msg);
}

void FsmState::exit_state(const StringName &p_next) {
	GDVIRTUAL_CALL(_exit, p_next);
	emit_signal("exited", p_next);
}

void FsmState::run_update(double p_delta) {
	GDVIRTUAL_CALL(_update, p_delta);
}

void FsmState::run_physics_update(double p_delta) {
	GDVIRTUAL_CALL(_physics_update, p_delta);
}

bool FsmState::run_input(const Ref<InputEvent> &p_event) {
	bool used = false;
	GDVIRTUAL_CALL(_handle_input, p_event, used);
	return used;
}

// ---- Fsm -------------------------------------------------------------------------------

void Fsm::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_initial", "initial"), &Fsm::set_initial);
	ClassDB::bind_method(D_METHOD("get_initial"), &Fsm::get_initial);
	ClassDB::bind_method(D_METHOD("set_active", "active"), &Fsm::set_active);
	ClassDB::bind_method(D_METHOD("is_active"), &Fsm::is_active);
	ClassDB::bind_method(D_METHOD("get_current"), &Fsm::get_current);
	ClassDB::bind_method(D_METHOD("get_previous"), &Fsm::get_previous);
	ClassDB::bind_method(D_METHOD("get_states"), &Fsm::get_states);
	ClassDB::bind_method(D_METHOD("has_state", "name"), &Fsm::has_state);
	ClassDB::bind_method(D_METHOD("is_in", "name"), &Fsm::is_in);
	ClassDB::bind_method(D_METHOD("change", "to", "msg"), &Fsm::change, DEFVAL(Dictionary()));
	ClassDB::bind_method(D_METHOD("back", "msg"), &Fsm::back, DEFVAL(Dictionary()));

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "initial"), "set_initial", "get_initial");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "active"), "set_active", "is_active");
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "current", PROPERTY_HINT_NODE_TYPE, "FsmState", PROPERTY_USAGE_NONE), "", "get_current");
	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "previous", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_previous");
	ADD_PROPERTY(PropertyInfo(Variant::DICTIONARY, "states", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_states");

	ADD_SIGNAL(MethodInfo("changed", PropertyInfo(Variant::STRING_NAME, "from"), PropertyInfo(Variant::STRING_NAME, "to")));
}

FsmState *Fsm::get_current() const {
	return Object::cast_to<FsmState>(alive(current_id));
}

bool Fsm::is_in(const StringName &p_name) const {
	FsmState *cur = get_current();
	return cur && cur->get_name() == p_name;
}

void Fsm::collect() {
	states.clear();
	TypedArray<Node> kids = get_children();
	for (int i = 0; i < kids.size(); i++) {
		FsmState *s = Object::cast_to<FsmState>(kids[i]);
		if (s) {
			s->set_machine(this);
			states[s->get_name()] = s;
		}
	}
}

void Fsm::_ready() {
	collect();
	if (editor()) {
		return;
	}
	StringName first = initial;
	if (first == StringName() && !states.is_empty()) {
		first = states.keys()[0];
	}
	if (first != StringName()) {
		change(first);
	}
}

bool Fsm::change(const StringName &p_to, const Dictionary &p_msg) {
	if (!states.has(p_to)) {
		UtilityFunctions::push_warning(String("Fsm {0}: no state named {1}").format(Array::make(get_name(), p_to)));
		return false;
	}
	if (changing) {
		queue.emplace_back(p_to, p_msg);
		return true;
	}
	if (is_in(p_to)) {
		return false;
	}
	changing = true;
	FsmState *cur = get_current();
	StringName from = cur ? StringName(cur->get_name()) : StringName();
	if (cur) {
		cur->exit_state(p_to);
	}
	FsmState *next = Object::cast_to<FsmState>(states[p_to]);
	current_id = next ? (int64_t)next->get_instance_id() : 0;
	previous = from;
	if (next) {
		next->enter_state(from, p_msg);
	}
	emit_signal("changed", from, p_to);
	changing = false;
	if (!queue.empty()) {
		std::pair<StringName, Dictionary> n = queue.front();
		queue.pop_front();
		change(n.first, n.second);
	}
	return true;
}

bool Fsm::back(const Dictionary &p_msg) {
	return previous != StringName() && change(previous, p_msg);
}

void Fsm::_process(double p_delta) {
	FsmState *cur = get_current();
	if (active && cur && !editor()) {
		cur->run_update(p_delta);
	}
}

void Fsm::_physics_process(double p_delta) {
	FsmState *cur = get_current();
	if (active && cur && !editor()) {
		cur->run_physics_update(p_delta);
	}
}

void Fsm::_unhandled_input(const Ref<InputEvent> &p_event) {
	FsmState *cur = get_current();
	if (active && cur && !editor() && cur->run_input(p_event)) {
		get_viewport()->set_input_as_handled();
	}
}

} // namespace toolbox
