#include "flecs_world.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <new>
#include <vector>

namespace flecs_plugin {

// Variant lifecycle for flecs. flecs derives copy_ctor / move_ctor / move_dtor from these four.
static void v_ctor(void *p, int32_t n, const ecs_type_info_t *) {
	for (int32_t i = 0; i < n; i++) {
		new (static_cast<Variant *>(p) + i) Variant();
	}
}
static void v_dtor(void *p, int32_t n, const ecs_type_info_t *) {
	for (int32_t i = 0; i < n; i++) {
		(static_cast<Variant *>(p) + i)->~Variant();
	}
}
static void v_copy(void *d, const void *s, int32_t n, const ecs_type_info_t *) {
	for (int32_t i = 0; i < n; i++) {
		static_cast<Variant *>(d)[i] = static_cast<const Variant *>(s)[i];
	}
}
static void v_move(void *d, void *s, int32_t n, const ecs_type_info_t *) {
	for (int32_t i = 0; i < n; i++) {
		static_cast<Variant *>(d)[i] = static_cast<Variant *>(s)[i];
		static_cast<Variant *>(s)[i] = Variant(); // source stays valid, flecs destructs it
	}
}

void FlecsWorld::_bind_methods() {
	ClassDB::bind_method(D_METHOD("create"), &FlecsWorld::create);
	ClassDB::bind_method(D_METHOD("destroy", "entity"), &FlecsWorld::destroy);
	ClassDB::bind_method(D_METHOD("alive", "entity"), &FlecsWorld::alive);
	ClassDB::bind_method(D_METHOD("count"), &FlecsWorld::count);
	ClassDB::bind_method(D_METHOD("entities"), &FlecsWorld::entities);
	ClassDB::bind_method(D_METHOD("clear"), &FlecsWorld::clear);
	ClassDB::bind_method(D_METHOD("set_component", "entity", "name", "value"), &FlecsWorld::set_component);
	ClassDB::bind_method(D_METHOD("get_component", "entity", "name", "default"), &FlecsWorld::get_component, DEFVAL(Variant()));
	ClassDB::bind_method(D_METHOD("has_component", "entity", "name"), &FlecsWorld::has_component);
	ClassDB::bind_method(D_METHOD("remove_component", "entity", "name"), &FlecsWorld::remove_component);
	ClassDB::bind_method(D_METHOD("components_of", "entity"), &FlecsWorld::components_of);
	ClassDB::bind_method(D_METHOD("query", "with", "without"), &FlecsWorld::query, DEFVAL(PackedStringArray()));
}

FlecsWorld::FlecsWorld() {
	world = ecs_mini();
}

FlecsWorld::~FlecsWorld() {
	if (world) {
		ecs_fini(world);
	}
}

ecs_entity_t FlecsWorld::comp_id(const String &p_name, bool p_create) {
	std::string key = p_name.utf8().get_data();
	auto it = comps.find(key);
	if (it != comps.end()) {
		return it->second;
	}
	if (!p_create) {
		return 0;
	}
	ecs_component_desc_t desc = {};
	desc.entity = ecs_new(world);
	desc.type.size = (ecs_size_t)sizeof(Variant);
	desc.type.alignment = (ecs_size_t)alignof(Variant);
	ecs_entity_t id = ecs_component_init(world, &desc);
	ecs_type_hooks_t hooks = {};
	hooks.ctor = v_ctor;
	hooks.dtor = v_dtor;
	hooks.copy = v_copy;
	hooks.move = v_move;
	ecs_set_hooks_id(world, id, &hooks);
	comps.emplace(key, id);
	return id;
}

int64_t FlecsWorld::create() {
	ecs_entity_t e = ecs_new(world);
	alive_set.insert(e);
	return (int64_t)e;
}

bool FlecsWorld::alive(int64_t p_entity) const {
	return alive_set.count((ecs_entity_t)p_entity) > 0 && ecs_is_alive(world, (ecs_entity_t)p_entity);
}

bool FlecsWorld::destroy(int64_t p_entity) {
	if (!alive(p_entity)) {
		return false;
	}
	ecs_delete(world, (ecs_entity_t)p_entity);
	alive_set.erase((ecs_entity_t)p_entity);
	return true;
}

int64_t FlecsWorld::count() const {
	return (int64_t)alive_set.size();
}

PackedInt64Array FlecsWorld::entities() const {
	std::vector<ecs_entity_t> all(alive_set.begin(), alive_set.end());
	std::sort(all.begin(), all.end());
	PackedInt64Array out;
	for (ecs_entity_t e : all) {
		out.push_back((int64_t)e);
	}
	return out;
}

void FlecsWorld::clear() {
	for (ecs_entity_t e : alive_set) {
		ecs_delete(world, e);
	}
	alive_set.clear();
}

bool FlecsWorld::set_component(int64_t p_entity, const String &p_name, const Variant &p_value) {
	if (!alive(p_entity)) {
		return false;
	}
	ecs_set_id(world, (ecs_entity_t)p_entity, comp_id(p_name, true), sizeof(Variant), &p_value);
	return true;
}

Variant FlecsWorld::get_component(int64_t p_entity, const String &p_name, const Variant &p_default) const {
	auto it = comps.find(p_name.utf8().get_data());
	if (it == comps.end() || !alive(p_entity)) {
		return p_default;
	}
	const void *v = ecs_get_id(world, (ecs_entity_t)p_entity, it->second);
	return v ? *static_cast<const Variant *>(v) : p_default;
}

bool FlecsWorld::has_component(int64_t p_entity, const String &p_name) const {
	auto it = comps.find(p_name.utf8().get_data());
	return it != comps.end() && alive(p_entity) && ecs_has_id(world, (ecs_entity_t)p_entity, it->second);
}

bool FlecsWorld::remove_component(int64_t p_entity, const String &p_name) {
	if (!has_component(p_entity, p_name)) {
		return false;
	}
	ecs_remove_id(world, (ecs_entity_t)p_entity, comps.at(p_name.utf8().get_data()));
	return true;
}

PackedStringArray FlecsWorld::components_of(int64_t p_entity) const {
	PackedStringArray out;
	if (!alive(p_entity)) {
		return out;
	}
	for (const auto &kv : comps) {
		if (ecs_has_id(world, (ecs_entity_t)p_entity, kv.second)) {
			out.push_back(String::utf8(kv.first.c_str()));
		}
	}
	return out;
}

// A real flecs query: `with` terms are required, `without` terms use the Not operator.
PackedInt64Array FlecsWorld::query(const PackedStringArray &p_with, const PackedStringArray &p_without) const {
	PackedInt64Array out;
	if (p_with.is_empty() || p_with.size() + p_without.size() > FLECS_TERM_COUNT_MAX) {
		return out;
	}
	ecs_query_desc_t desc = {};
	int term = 0;
	for (int i = 0; i < p_with.size(); i++) {
		auto it = comps.find(p_with[i].utf8().get_data());
		if (it == comps.end()) {
			return out; // nothing can have a component that was never set
		}
		desc.terms[term].id = it->second;
		desc.terms[term].inout = EcsInOutNone;
		term++;
	}
	for (int i = 0; i < p_without.size(); i++) {
		auto it = comps.find(p_without[i].utf8().get_data());
		if (it != comps.end()) {
			desc.terms[term].id = it->second;
			desc.terms[term].inout = EcsInOutNone;
			desc.terms[term].oper = EcsNot;
			term++;
		}
	}
	ecs_query_t *q = ecs_query_init(world, &desc);
	if (!q) {
		return out;
	}
	ecs_iter_t iter = ecs_query_iter(world, q);
	while (ecs_query_next(&iter)) {
		for (int32_t i = 0; i < iter.count; i++) {
			out.push_back((int64_t)iter.entities[i]);
		}
	}
	ecs_query_fini(q);
	out.sort();
	return out;
}

} // namespace flecs_plugin
