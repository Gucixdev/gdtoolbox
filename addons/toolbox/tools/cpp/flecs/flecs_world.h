#pragma once

// FlecsWorld: a flecs world for GDScript, same calls as EnttWorld (entt/) so a game can switch
// between the two. Entities are ints, components are Variants stored under a name; each name
// becomes a real flecs component with Variant lifecycle hooks, so flecs queries see it.
//   var w := FlecsWorld.new()
//   var e := w.create()
//   w.set_component(e, "hp", 10)
//   for id in w.query(["hp"], ["dead"]): ...

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/variant.hpp>

#define FLECS_NO_CPP // only the C API is used here
#include "flecs.h"

#include <string>
#include <unordered_map>
#include <unordered_set>

namespace flecs_plugin {

using namespace godot;

class FlecsWorld : public RefCounted {
	GDCLASS(FlecsWorld, RefCounted)

	ecs_world_t *world = nullptr;
	std::unordered_map<std::string, ecs_entity_t> comps;
	std::unordered_set<ecs_entity_t> alive_set;

	ecs_entity_t comp_id(const String &p_name, bool p_create);

protected:
	static void _bind_methods();

public:
	FlecsWorld();
	~FlecsWorld();

	int64_t create();
	bool destroy(int64_t p_entity);
	bool alive(int64_t p_entity) const;
	int64_t count() const;
	PackedInt64Array entities() const;
	void clear();

	bool set_component(int64_t p_entity, const String &p_name, const Variant &p_value);
	Variant get_component(int64_t p_entity, const String &p_name, const Variant &p_default = Variant()) const;
	bool has_component(int64_t p_entity, const String &p_name) const;
	bool remove_component(int64_t p_entity, const String &p_name);
	PackedStringArray components_of(int64_t p_entity) const;
	PackedInt64Array query(const PackedStringArray &p_with, const PackedStringArray &p_without = PackedStringArray()) const;
};

} // namespace flecs_plugin
