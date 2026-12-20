#include "entt_world.h"

#include <godot_cpp/core/class_db.hpp>

#include <vector>

namespace entt_plugin {

static entt::entity ent(int64_t p_id) {
	return static_cast<entt::entity>(static_cast<uint32_t>(p_id));
}

static int64_t num(entt::entity p_e) {
	return static_cast<int64_t>(entt::to_integral(p_e));
}

void EnttWorld::_bind_methods() {
	ClassDB::bind_method(D_METHOD("create"), &EnttWorld::create);
	ClassDB::bind_method(D_METHOD("destroy", "entity"), &EnttWorld::destroy);
	ClassDB::bind_method(D_METHOD("alive", "entity"), &EnttWorld::alive);
	ClassDB::bind_method(D_METHOD("count"), &EnttWorld::count);
	ClassDB::bind_method(D_METHOD("entities"), &EnttWorld::entities);
	ClassDB::bind_method(D_METHOD("clear"), &EnttWorld::clear);
	ClassDB::bind_method(D_METHOD("set_component", "entity", "name", "value"), &EnttWorld::set_component);
	ClassDB::bind_method(D_METHOD("get_component", "entity", "name", "default"), &EnttWorld::get_component, DEFVAL(Variant()));
	ClassDB::bind_method(D_METHOD("has_component", "entity", "name"), &EnttWorld::has_component);
	ClassDB::bind_method(D_METHOD("remove_component", "entity", "name"), &EnttWorld::remove_component);
	ClassDB::bind_method(D_METHOD("components_of", "entity"), &EnttWorld::components_of);
	ClassDB::bind_method(D_METHOD("query", "with", "without"), &EnttWorld::query, DEFVAL(PackedStringArray()));
}

entt::id_type EnttWorld::pool_id(const String &p_name, bool p_create) {
	std::string key = p_name.utf8().get_data();
	auto it = pools.find(key);
	if (it != pools.end()) {
		return it->second;
	}
	if (!p_create) {
		return 0;
	}
	entt::id_type id = static_cast<entt::id_type>(pools.size() + 1); // 0 means "no such component"
	pools.emplace(key, id);
	return id;
}

int64_t EnttWorld::create() {
	return num(registry.create());
}

bool EnttWorld::alive(int64_t p_entity) const {
	return registry.valid(ent(p_entity));
}

bool EnttWorld::destroy(int64_t p_entity) {
	if (!alive(p_entity)) {
		return false;
	}
	registry.destroy(ent(p_entity));
	return true;
}

int64_t EnttWorld::count() const {
	return (int64_t)registry.storage<entt::entity>()->free_list();
}

PackedInt64Array EnttWorld::entities() const {
	PackedInt64Array out;
	for (auto e : registry.view<entt::entity>()) {
		out.push_back(num(e));
	}
	return out;
}

void EnttWorld::clear() {
	registry.clear();
}

bool EnttWorld::set_component(int64_t p_entity, const String &p_name, const Variant &p_value) {
	if (!alive(p_entity)) {
		return false;
	}
	auto &pool = registry.storage<Variant>(pool_id(p_name, true));
	if (pool.contains(ent(p_entity))) {
		pool.get(ent(p_entity)) = p_value;
	} else {
		pool.emplace(ent(p_entity), p_value);
	}
	return true;
}

Variant EnttWorld::get_component(int64_t p_entity, const String &p_name, const Variant &p_default) const {
	auto it = pools.find(p_name.utf8().get_data());
	if (it == pools.end() || !alive(p_entity)) {
		return p_default;
	}
	auto *base = registry.storage(it->second);
	if (!base || !base->contains(ent(p_entity))) {
		return p_default;
	}
	return *static_cast<const Variant *>(base->value(ent(p_entity)));
}

bool EnttWorld::has_component(int64_t p_entity, const String &p_name) const {
	auto it = pools.find(p_name.utf8().get_data());
	if (it == pools.end() || !alive(p_entity)) {
		return false;
	}
	auto *base = registry.storage(it->second);
	return base && base->contains(ent(p_entity));
}

bool EnttWorld::remove_component(int64_t p_entity, const String &p_name) {
	if (!has_component(p_entity, p_name)) {
		return false;
	}
	registry.storage<Variant>(pools.at(p_name.utf8().get_data())).erase(ent(p_entity));
	return true;
}

PackedStringArray EnttWorld::components_of(int64_t p_entity) const {
	PackedStringArray out;
	if (!alive(p_entity)) {
		return out;
	}
	for (const auto &kv : pools) {
		auto *base = registry.storage(kv.second);
		if (base && base->contains(ent(p_entity))) {
			out.push_back(String::utf8(kv.first.c_str()));
		}
	}
	return out;
}

// Entities that have every component in `with` and none in `without`. Walks the smallest pool.
PackedInt64Array EnttWorld::query(const PackedStringArray &p_with, const PackedStringArray &p_without) const {
	PackedInt64Array out;
	if (p_with.is_empty()) {
		return out;
	}
	std::vector<const entt::sparse_set *> need;
	for (int i = 0; i < p_with.size(); i++) {
		auto it = pools.find(p_with[i].utf8().get_data());
		auto *base = it == pools.end() ? nullptr : registry.storage(it->second);
		if (!base) {
			return out;
		}
		need.push_back(base);
	}
	std::vector<const entt::sparse_set *> deny;
	for (int i = 0; i < p_without.size(); i++) {
		auto it = pools.find(p_without[i].utf8().get_data());
		if (auto *base = it == pools.end() ? nullptr : registry.storage(it->second)) {
			deny.push_back(base);
		}
	}
	const entt::sparse_set *smallest = need[0];
	for (auto *s : need) {
		if (s->size() < smallest->size()) {
			smallest = s;
		}
	}
	for (auto e : *smallest) {
		bool ok = true;
		for (auto *s : need) {
			ok = ok && s->contains(e);
		}
		for (auto *s : deny) {
			ok = ok && !s->contains(e);
		}
		if (ok) {
			out.push_back(num(e));
		}
	}
	out.sort(); // pools iterate newest first; sorted keeps the result stable
	return out;
}

} // namespace entt_plugin
