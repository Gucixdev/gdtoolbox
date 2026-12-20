#include "hfsm.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

static bool editor() {
	return Engine::get_singleton()->is_editor_hint();
}

void Hfsm::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_initial", "initial"), &Hfsm::set_initial);
	ClassDB::bind_method(D_METHOD("get_initial"), &Hfsm::get_initial);
	ClassDB::bind_method(D_METHOD("set_active", "active"), &Hfsm::set_active);
	ClassDB::bind_method(D_METHOD("is_active"), &Hfsm::is_active);
	ClassDB::bind_method(D_METHOD("get_chain"), &Hfsm::get_chain);
	ClassDB::bind_method(D_METHOD("current_path"), &Hfsm::current_path);
	ClassDB::bind_method(D_METHOD("is_in", "path"), &Hfsm::is_in);

	ADD_PROPERTY(PropertyInfo(Variant::STRING_NAME, "initial"), "set_initial", "get_initial");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "active"), "set_active", "is_active");
	ADD_PROPERTY(PropertyInfo(Variant::ARRAY, "chain", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_chain");

	ADD_SIGNAL(MethodInfo("changed", PropertyInfo(Variant::STRING_NAME, "from"), PropertyInfo(Variant::STRING_NAME, "to")));
}

FsmState *Hfsm::at(size_t p_i) const {
	return Object::cast_to<FsmState>(UtilityFunctions::instance_from_id(chain[p_i]));
}

bool Hfsm::is_root() const {
	return Object::cast_to<FsmState>(get_parent()) == nullptr;
}

Hfsm *Hfsm::get_root() {
	Node *node = this;
	while (Object::cast_to<FsmState>(node->get_parent())) {
		node = node->get_parent();
	}
	return Object::cast_to<Hfsm>(node);
}

void Hfsm::collect() {
	children.clear();
	Hfsm *root = get_root();
	TypedArray<Node> kids = get_children();
	for (int i = 0; i < kids.size(); i++) {
		FsmState *s = Object::cast_to<FsmState>(kids[i]);
		if (s) {
			s->set_machine(root);
			children[s->get_name()] = s;
		}
	}
}

StringName Hfsm::first_child_name(Hfsm *p_node) const {
	if (p_node->initial != StringName() && p_node->children.has(p_node->initial)) {
		return p_node->initial;
	}
	if (p_node->children.is_empty()) {
		return StringName();
	}
	return p_node->children.keys()[0];
}

TypedArray<Node> Hfsm::get_chain() const {
	TypedArray<Node> out;
	for (size_t i = 0; i < chain.size(); i++) {
		FsmState *s = at(i);
		if (s) {
			out.push_back(s);
		}
	}
	return out;
}

String Hfsm::current_path() const {
	PackedStringArray parts;
	for (size_t i = 0; i < chain.size(); i++) {
		FsmState *s = at(i);
		if (s) {
			parts.push_back(String(s->get_name()));
		}
	}
	return String("/").join(parts);
}

bool Hfsm::is_in(const String &p_path) const {
	String now = current_path();
	return now == p_path || now.begins_with(p_path + String("/"));
}

// Full chain of states for a path, leaf included. False when a name is missing.
bool Hfsm::resolve(const String &p_path, std::vector<FsmState *> &r_out) {
	r_out.clear();
	Hfsm *level = get_root();
	PackedStringArray parts = p_path.split("/", false);
	for (int i = 0; i < parts.size(); i++) {
		StringName key(parts[i]);
		if (!level || !level->children.has(key)) {
			r_out.clear();
			return false;
		}
		FsmState *s = Object::cast_to<FsmState>(level->children[key]);
		r_out.push_back(s);
		level = Object::cast_to<Hfsm>(s);
	}
	// the path ended on a composite: walk down its initial states
	while (level) {
		StringName next = first_child_name(level);
		if (next == StringName()) {
			break;
		}
		FsmState *s = Object::cast_to<FsmState>(level->children[next]);
		r_out.push_back(s);
		level = Object::cast_to<Hfsm>(s);
	}
	return !r_out.empty();
}

void Hfsm::_ready() {
	collect();
	if (editor() || !is_root()) {
		return;
	}
	StringName first = first_child_name(this);
	if (first != StringName()) {
		change(first);
	}
}

bool Hfsm::change(const StringName &p_to, const Dictionary &p_msg) {
	if (!is_root()) {
		return FsmState::change(p_to, p_msg);
	}
	std::vector<FsmState *> target;
	if (!resolve(String(p_to), target)) {
		UtilityFunctions::push_warning(String("Hfsm {0}: no state at path {1}").format(Array::make(get_name(), p_to)));
		return false;
	}
	if (changing) {
		queue.emplace_back(p_to, p_msg);
		return true;
	}
	size_t common = 0;
	while (common < chain.size() && common < target.size() && at(common) == target[common]) {
		common++;
	}
	if (common == target.size() && common == chain.size()) {
		return false;
	}
	changing = true;
	StringName from(current_path());
	for (size_t i = chain.size(); i > common; i--) {
		FsmState *s = at(i - 1);
		if (s) {
			s->exit_state(p_to);
		}
	}
	chain.resize(common);
	for (size_t i = common; i < target.size(); i++) {
		chain.push_back((int64_t)target[i]->get_instance_id());
		target[i]->enter_state(from, p_msg);
	}
	emit_signal("changed", from, StringName(current_path()));
	changing = false;
	if (!queue.empty()) {
		std::pair<StringName, Dictionary> n = queue.front();
		queue.pop_front();
		change(n.first, n.second);
	}
	return true;
}

void Hfsm::_process(double p_delta) {
	if (!is_root() || !active || editor()) {
		return;
	}
	for (size_t i = 0; i < chain.size(); i++) {
		if (FsmState *s = at(i)) {
			s->run_update(p_delta);
		}
	}
}

void Hfsm::_physics_process(double p_delta) {
	if (!is_root() || !active || editor()) {
		return;
	}
	for (size_t i = 0; i < chain.size(); i++) {
		if (FsmState *s = at(i)) {
			s->run_physics_update(p_delta);
		}
	}
}

void Hfsm::_unhandled_input(const Ref<InputEvent> &p_event) {
	if (!is_root() || !active || editor()) {
		return;
	}
	for (size_t i = chain.size(); i > 0; i--) {
		FsmState *s = at(i - 1);
		if (s && s->run_input(p_event)) {
			get_viewport()->set_input_as_handled();
			return;
		}
	}
}

} // namespace toolbox
