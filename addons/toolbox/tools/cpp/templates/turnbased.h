#pragma once

// TurnBased: turn order for a battle or board game. Two modes:
//   ROUND_ROBIN  everyone acts once per round, highest `initiative` first
//   TIMELINE     an actor's next turn comes after its `delay` (smaller = sooner), like ATB / CTB
// An actor is any Object with `initiative` / `delay` as a property or meta value (default 0).
//   tb.turn_started.connect(func(a): a.take_turn())   # call tb.end_turn() when it is done

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/binder_common.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace toolbox {

using namespace godot;

class TurnBased : public Node {
	GDCLASS(TurnBased, Node)

public:
	enum Mode { ROUND_ROBIN,
		TIMELINE };

private:
	Mode mode = ROUND_ROBIN;
	Array actors;
	Variant current;
	int64_t round_number = 0;
	bool running = false;
	Array queue;
	Dictionary ready_at; // TIMELINE: actor -> time its next turn happens
	double clock = 0.0;

	void next();
	double value(const Variant &p_actor, const StringName &p_key) const;

protected:
	static void _bind_methods();

public:
	void set_mode(Mode p_mode) { mode = p_mode; }
	Mode get_mode() const { return mode; }
	Array get_actors() const { return actors; }
	Variant get_current() const { return current; }
	int64_t get_round_number() const { return round_number; }
	bool is_running() const { return running; }

	void add(const Variant &p_actor);
	void remove(const Variant &p_actor);
	void begin();
	void stop();
	void end_turn();
	Array upcoming(int64_t p_count = 3) const;
};

} // namespace toolbox

VARIANT_ENUM_CAST(toolbox::TurnBased::Mode);
