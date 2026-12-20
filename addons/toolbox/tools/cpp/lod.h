#pragma once

// Lod: level of detail by distance. Children are the levels, nearest detail first; only one is
// visible. `distances[i]` is where level i hands over to level i+1. A hysteresis band stops a
// node on the border from flickering between two levels. Beyond `cull_distance` nothing shows.
//   Lod
//   |- High   (visible under 20 m)
//   |- Medium (20 .. 60 m)
//   `- Low    (over 60 m)        distances = [20, 60]
//
// HierarchyLod groups: far away the whole group is replaced by one `proxy` child (a merged,
// cheap stand-in) and every other child stops processing; near, the real children return and
// their own Lod nodes pick their level. Groups nest, so a city can be a block, a block a house.

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>

namespace toolbox {

using namespace godot;

class Lod : public Node3D {
	GDCLASS(Lod, Node3D)

	PackedFloat32Array distances;
	double hysteresis = 0.1;
	double cull_distance = 0.0; // 0 = never cull
	double interval = 0.1; // seconds between checks
	int64_t target_id = 0; // 0 = the current 3D camera
	int64_t level = 0;
	bool culled = false;
	double timer = 0.0;

	void show_level();

protected:
	static void _bind_methods();

public:
	void set_distances(const PackedFloat32Array &p_v) { distances = p_v; }
	PackedFloat32Array get_distances() const { return distances; }
	void set_hysteresis(double p_v) { hysteresis = p_v; }
	double get_hysteresis() const { return hysteresis; }
	void set_cull_distance(double p_v) { cull_distance = p_v; }
	double get_cull_distance() const { return cull_distance; }
	void set_interval(double p_v) { interval = p_v; }
	double get_interval() const { return interval; }
	void set_target(Node3D *p_target) { target_id = p_target ? (int64_t)p_target->get_instance_id() : 0; }
	Node3D *get_target() const;
	int64_t get_level() const { return level; }
	bool is_culled() const { return culled; }

	// Pure: the level for `distance`, given the level shown now (hysteresis needs it).
	int64_t level_for(double p_distance, int64_t p_current) const;
	void update_now();
	void _process(double p_delta) override;
	void _ready() override;
};

class HierarchyLod : public Node3D {
	GDCLASS(HierarchyLod, Node3D)

	double proxy_distance = 100.0;
	double hysteresis = 0.1;
	double interval = 0.25;
	NodePath proxy_path;
	int64_t target_id = 0;
	bool proxied = false;
	double timer = 0.0;

	void apply();

protected:
	static void _bind_methods();

public:
	void set_proxy_distance(double p_v) { proxy_distance = p_v; }
	double get_proxy_distance() const { return proxy_distance; }
	void set_hysteresis(double p_v) { hysteresis = p_v; }
	double get_hysteresis() const { return hysteresis; }
	void set_interval(double p_v) { interval = p_v; }
	double get_interval() const { return interval; }
	void set_proxy_path(const NodePath &p_v) { proxy_path = p_v; }
	NodePath get_proxy_path() const { return proxy_path; }
	void set_target(Node3D *p_target) { target_id = p_target ? (int64_t)p_target->get_instance_id() : 0; }
	Node3D *get_target() const;
	bool is_proxied() const { return proxied; }

	bool proxied_for(double p_distance, bool p_current) const;
	void update_now();
	void _process(double p_delta) override;
	void _ready() override;
};

} // namespace toolbox
