#include "frame_buffer.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

namespace toolbox {

FrameBuffer::FrameBuffer() {
	properties.push_back("global_position");
}

void FrameBuffer::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_capacity", "capacity"), &FrameBuffer::set_capacity);
	ClassDB::bind_method(D_METHOD("get_capacity"), &FrameBuffer::get_capacity);
	ClassDB::bind_method(D_METHOD("set_targets", "targets"), &FrameBuffer::set_targets);
	ClassDB::bind_method(D_METHOD("get_targets"), &FrameBuffer::get_targets);
	ClassDB::bind_method(D_METHOD("set_properties", "properties"), &FrameBuffer::set_properties);
	ClassDB::bind_method(D_METHOD("get_properties"), &FrameBuffer::get_properties);
	ClassDB::bind_method(D_METHOD("set_rewind_speed", "speed"), &FrameBuffer::set_rewind_speed);
	ClassDB::bind_method(D_METHOD("get_rewind_speed"), &FrameBuffer::get_rewind_speed);
	ClassDB::bind_method(D_METHOD("set_recording", "recording"), &FrameBuffer::set_recording);
	ClassDB::bind_method(D_METHOD("is_recording"), &FrameBuffer::is_recording);
	ClassDB::bind_method(D_METHOD("is_rewinding"), &FrameBuffer::is_rewinding);
	ClassDB::bind_method(D_METHOD("frame_count"), &FrameBuffer::frame_count);
	ClassDB::bind_method(D_METHOD("record"), &FrameBuffer::record);
	ClassDB::bind_method(D_METHOD("apply", "ago"), &FrameBuffer::apply);
	ClassDB::bind_method(D_METHOD("start_rewind"), &FrameBuffer::start_rewind);
	ClassDB::bind_method(D_METHOD("stop_rewind"), &FrameBuffer::stop_rewind);
	ClassDB::bind_method(D_METHOD("clear"), &FrameBuffer::clear);
	ClassDB::bind_method(D_METHOD("tick"), &FrameBuffer::tick);

	ADD_PROPERTY(PropertyInfo(Variant::INT, "capacity", PROPERTY_HINT_RANGE, "1,100000,1,or_greater"), "set_capacity", "get_capacity");
	ADD_PROPERTY(PropertyInfo(Variant::ARRAY, "targets", PROPERTY_HINT_TYPE_STRING, String::num_int64(Variant::OBJECT) + "/" + String::num_int64(PROPERTY_HINT_NODE_TYPE) + ":Node"), "set_targets", "get_targets");
	ADD_PROPERTY(PropertyInfo(Variant::PACKED_STRING_ARRAY, "properties"), "set_properties", "get_properties");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "rewind_speed", PROPERTY_HINT_RANGE, "1,60,1,or_greater"), "set_rewind_speed", "get_rewind_speed");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "recording"), "set_recording", "is_recording");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "rewinding", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "is_rewinding");

	ADD_SIGNAL(MethodInfo("rewind_started"));
	ADD_SIGNAL(MethodInfo("rewind_finished"));
}

// Frames are laid out for the current targets and properties, so changing either drops them.
void FrameBuffer::set_targets(const TypedArray<Node> &p_targets) {
	targets = p_targets;
	frames.clear();
}

void FrameBuffer::set_properties(const PackedStringArray &p_properties) {
	properties = p_properties;
	frames.clear();
}

void FrameBuffer::set_capacity(int64_t p_capacity) {
	capacity = p_capacity < 1 ? 1 : p_capacity;
	while ((int64_t)frames.size() > capacity) {
		frames.pop_front();
	}
}

void FrameBuffer::record() {
	Frame f;
	if (!spare.empty()) {
		f = std::move(spare.back());
		spare.pop_back();
	}
	f.values.clear();
	f.valid.clear();
	for (int i = 0; i < targets.size(); i++) {
		Variant t = targets[i];
		Object *o = t.get_validated_object();
		f.valid.push_back(o != nullptr);
		for (int p = 0; p < properties.size(); p++) {
			f.values.push_back(o ? o->get(properties[p]) : Variant());
		}
	}
	frames.push_back(std::move(f));
	if ((int64_t)frames.size() > capacity) {
		spare.push_back(std::move(frames.front()));
		frames.pop_front();
	}
}

// Apply the frame `ago` ticks back (0 = the newest) without removing anything.
bool FrameBuffer::apply(int64_t p_ago) {
	if (p_ago < 0 || p_ago >= (int64_t)frames.size()) {
		return false;
	}
	const Frame &f = frames[frames.size() - 1 - p_ago];
	size_t np = (size_t)properties.size();
	for (size_t i = 0; i < f.valid.size() && i < (size_t)targets.size(); i++) {
		Variant t = targets[(int)i];
		Object *o = t.get_validated_object();
		if (!f.valid[i] || !o) {
			continue;
		}
		for (size_t p = 0; p < np; p++) {
			o->set(properties[(int)p], f.values[i * np + p]);
		}
	}
	return true;
}

void FrameBuffer::start_rewind() {
	if (rewinding || frames.empty()) {
		return;
	}
	rewinding = true;
	emit_signal("rewind_started");
}

void FrameBuffer::stop_rewind() {
	if (rewinding) {
		rewinding = false;
		emit_signal("rewind_finished");
	}
}

void FrameBuffer::clear() {
	frames.clear();
}

// One tick of whatever mode is on. Public so a test or a custom loop can drive it.
void FrameBuffer::tick() {
	if (rewinding) {
		for (int64_t i = 0; i < rewind_speed && !frames.empty(); i++) {
			apply(0);
			frames.pop_back();
		}
		if (frames.empty()) {
			stop_rewind();
		}
	} else if (recording) {
		record();
	}
}

void FrameBuffer::_physics_process(double) {
	if (!Engine::get_singleton()->is_editor_hint()) {
		tick();
	}
}

} // namespace toolbox
