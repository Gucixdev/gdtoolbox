#include "turnbased.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <vector>

namespace toolbox {

void TurnBased::_bind_methods() {
	BIND_ENUM_CONSTANT(ROUND_ROBIN);
	BIND_ENUM_CONSTANT(TIMELINE);

	ClassDB::bind_method(D_METHOD("set_mode", "mode"), &TurnBased::set_mode);
	ClassDB::bind_method(D_METHOD("get_mode"), &TurnBased::get_mode);
	ClassDB::bind_method(D_METHOD("get_actors"), &TurnBased::get_actors);
	ClassDB::bind_method(D_METHOD("get_current"), &TurnBased::get_current);
	ClassDB::bind_method(D_METHOD("get_round_number"), &TurnBased::get_round_number);
	ClassDB::bind_method(D_METHOD("is_running"), &TurnBased::is_running);
	ClassDB::bind_method(D_METHOD("add", "actor"), &TurnBased::add);
	ClassDB::bind_method(D_METHOD("remove", "actor"), &TurnBased::remove);
	ClassDB::bind_method(D_METHOD("begin"), &TurnBased::begin);
	ClassDB::bind_method(D_METHOD("stop"), &TurnBased::stop);
	ClassDB::bind_method(D_METHOD("end_turn"), &TurnBased::end_turn);
	ClassDB::bind_method(D_METHOD("upcoming", "count"), &TurnBased::upcoming, DEFVAL(3));

	ADD_PROPERTY(PropertyInfo(Variant::INT, "mode", PROPERTY_HINT_ENUM, "Round Robin,Timeline"), "set_mode", "get_mode");
	ADD_PROPERTY(PropertyInfo(Variant::ARRAY, "actors", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_actors");
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "current", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_current");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "round_number", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_round_number");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "running", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "is_running");

	ADD_SIGNAL(MethodInfo("round_started", PropertyInfo(Variant::INT, "number")));
	ADD_SIGNAL(MethodInfo("turn_started", PropertyInfo(Variant::OBJECT, "actor")));
	ADD_SIGNAL(MethodInfo("turn_ended", PropertyInfo(Variant::OBJECT, "actor")));
	ADD_SIGNAL(MethodInfo("actor_removed", PropertyInfo(Variant::OBJECT, "actor")));
}

double TurnBased::value(const Variant &p_actor, const StringName &p_key) const {
	Object *o = p_actor.get_validated_object();
	if (!o) {
		return 0.0;
	}
	Variant v = o->get(p_key);
	if (v.get_type() != Variant::NIL) {
		return v;
	}
	if (o->has_meta(p_key)) {
		return o->get_meta(p_key);
	}
	return 0.0;
}

void TurnBased::add(const Variant &p_actor) {
	if (actors.has(p_actor)) {
		return;
	}
	actors.push_back(p_actor);
	if (mode == TIMELINE) {
		ready_at[p_actor] = clock + value(p_actor, "delay");
	} else if (running) {
		queue.push_back(p_actor);
	}
}

void TurnBased::remove(const Variant &p_actor) {
	actors.erase(p_actor);
	queue.erase(p_actor);
	ready_at.erase(p_actor);
	emit_signal("actor_removed", p_actor);
	if (current == p_actor) {
		current = Variant();
		if (running) {
			next();
		}
	}
}

void TurnBased::begin() {
	if (actors.is_empty()) {
		return;
	}
	running = true;
	round_number = 0;
	clock = 0.0;
	queue.clear();
	if (mode == TIMELINE) {
		for (int i = 0; i < actors.size(); i++) {
			ready_at[actors[i]] = value(actors[i], "delay");
		}
	}
	next();
}

void TurnBased::stop() {
	running = false;
	current = Variant();
}

void TurnBased::end_turn() {
	if (!running || current.get_type() == Variant::NIL) {
		return;
	}
	Variant done = current;
	if (mode == TIMELINE) {
		ready_at[done] = clock + Math::max(value(done, "delay"), 0.001);
	}
	current = Variant();
	emit_signal("turn_ended", done);
	next();
}

// Who acts after the current one, without advancing. TIMELINE shows the next `count` turns.
Array TurnBased::upcoming(int64_t p_count) const {
	Array out;
	if (mode == ROUND_ROBIN) {
		for (int i = 0; i < queue.size() && out.size() < p_count; i++) {
			out.push_back(queue[i]);
		}
		return out;
	}
	std::vector<Variant> order;
	for (int i = 0; i < actors.size(); i++) {
		order.push_back(actors[i]);
	}
	std::stable_sort(order.begin(), order.end(), [&](const Variant &a, const Variant &b) {
		return (double)ready_at[a] < (double)ready_at[b];
	});
	for (const Variant &a : order) {
		if (a != current && out.size() < p_count) {
			out.push_back(a);
		}
	}
	return out;
}

void TurnBased::next() {
	if (!running || actors.is_empty()) {
		return;
	}
	if (mode == ROUND_ROBIN) {
		if (queue.is_empty()) {
			round_number++;
			std::vector<Variant> order;
			for (int i = 0; i < actors.size(); i++) {
				order.push_back(actors[i]);
			}
			std::stable_sort(order.begin(), order.end(), [&](const Variant &a, const Variant &b) {
				return value(a, "initiative") > value(b, "initiative");
			});
			queue = Array();
			for (const Variant &a : order) {
				queue.push_back(a);
			}
			emit_signal("round_started", round_number);
		}
		current = queue.pop_front();
	} else {
		Variant soonest = actors[0];
		for (int i = 0; i < actors.size(); i++) {
			if ((double)ready_at[actors[i]] < (double)ready_at[soonest]) {
				soonest = actors[i];
			}
		}
		clock = ready_at[soonest];
		current = soonest;
		round_number++;
	}
	emit_signal("turn_started", current);
}

} // namespace toolbox
