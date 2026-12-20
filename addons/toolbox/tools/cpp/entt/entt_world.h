#pragma once

// EnttWorld: an EnTT registry for GDScript. Entities are ints, components are Variants stored
// under a name, one sparse-set pool per name:
//   var w := EnttWorld.new()
//   var e := w.create()
//   w.set_component(e, "hp", 10); w.set_component(e, "enemy", true)
//   for id in w.query(["hp"], ["dead"]): w.set_component(id, "hp", w.get_component(id, "hp") - 1)

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/variant.hpp>

#include <entt/entt.hpp>

#include <string>
#include <unordered_map>

namespace entt_plugin {

using namespace godot;

class EnttWorld : public RefCounted {
	GDCLASS(EnttWorld, RefCounted)

	entt::registry registry;
	std::unordered_map<std::string, entt::id_type> pools;

	entt::id_type pool_id(const String &p_name, bool p_create);

protected:
	static void _bind_methods();

public:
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

} // namespace entt_plugin
