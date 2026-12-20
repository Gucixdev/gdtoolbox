#pragma once

// FrameBuffer: ring buffer of recent physics frames for chosen nodes and properties. Rewind time,
// replay a ghost, kill-cam. Memory is capacity * targets * properties values, nothing else.

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <deque>
#include <vector>

namespace toolbox {

using namespace godot;

class FrameBuffer : public Node {
	GDCLASS(FrameBuffer, Node)

	struct Frame {
		std::vector<Variant> values; // targets.size() * properties.size(), target-major
		std::vector<bool> valid; // per target: it was alive when recorded
	};

	int64_t capacity = 300;
	TypedArray<Node> targets;
	PackedStringArray properties;
	int64_t rewind_speed = 1;
	bool recording = true;
	bool rewinding = false;
	std::deque<Frame> frames; // oldest first
	std::vector<Frame> spare; // recycled frames, so recording does not allocate once warm

protected:
	static void _bind_methods();

public:
	FrameBuffer();

	void set_capacity(int64_t p_capacity);
	int64_t get_capacity() const { return capacity; }
	void set_targets(const TypedArray<Node> &p_targets);
	TypedArray<Node> get_targets() const { return targets; }
	void set_properties(const PackedStringArray &p_properties);
	PackedStringArray get_properties() const { return properties; }
	void set_rewind_speed(int64_t p_speed) { rewind_speed = p_speed; }
	int64_t get_rewind_speed() const { return rewind_speed; }
	void set_recording(bool p_recording) { recording = p_recording; }
	bool is_recording() const { return recording; }
	bool is_rewinding() const { return rewinding; }

	int64_t frame_count() const { return (int64_t)frames.size(); }
	void record();
	bool apply(int64_t p_ago);
	void start_rewind();
	void stop_rewind();
	void clear();
	void tick();

	void _physics_process(double p_delta) override;
};

} // namespace toolbox
