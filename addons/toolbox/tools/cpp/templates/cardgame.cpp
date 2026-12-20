#include "cardgame.h"

#include <godot_cpp/core/class_db.hpp>

namespace toolbox {

CardGame::CardGame() {
	rng.instantiate();
	zones[StringName("deck")] = Array();
	zones[StringName("hand")] = Array();
	zones[StringName("discard")] = Array();
	zones[StringName("board")] = Array();
}

void CardGame::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_hand_limit", "limit"), &CardGame::set_hand_limit);
	ClassDB::bind_method(D_METHOD("get_hand_limit"), &CardGame::get_hand_limit);
	ClassDB::bind_method(D_METHOD("set_reshuffle_discard", "on"), &CardGame::set_reshuffle_discard);
	ClassDB::bind_method(D_METHOD("get_reshuffle_discard"), &CardGame::get_reshuffle_discard);
	ClassDB::bind_method(D_METHOD("set_seed_value", "seed"), &CardGame::set_seed_value);
	ClassDB::bind_method(D_METHOD("get_seed_value"), &CardGame::get_seed_value);
	ClassDB::bind_method(D_METHOD("get_zones"), &CardGame::get_zones);
	ClassDB::bind_method(D_METHOD("zone", "zone"), &CardGame::zone);
	ClassDB::bind_method(D_METHOD("count", "zone"), &CardGame::count);
	ClassDB::bind_method(D_METHOD("setup", "cards"), &CardGame::setup);
	ClassDB::bind_method(D_METHOD("shuffle", "zone"), &CardGame::shuffle, DEFVAL(StringName("deck")));
	ClassDB::bind_method(D_METHOD("draw", "n", "to"), &CardGame::draw, DEFVAL(1), DEFVAL(StringName("hand")));
	ClassDB::bind_method(D_METHOD("move", "card", "from", "to"), &CardGame::move);
	ClassDB::bind_method(D_METHOD("play", "card", "to"), &CardGame::play, DEFVAL(StringName("board")));
	ClassDB::bind_method(D_METHOD("discard", "card", "from"), &CardGame::discard, DEFVAL(StringName("hand")));
	ClassDB::bind_method(D_METHOD("discard_hand"), &CardGame::discard_hand);
	ClassDB::bind_method(D_METHOD("find_zone", "card"), &CardGame::find_zone);

	ADD_PROPERTY(PropertyInfo(Variant::INT, "hand_limit", PROPERTY_HINT_RANGE, "0,100,1,or_greater"), "set_hand_limit", "get_hand_limit");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "reshuffle_discard"), "set_reshuffle_discard", "get_reshuffle_discard");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "seed_value"), "set_seed_value", "get_seed_value");
	ADD_PROPERTY(PropertyInfo(Variant::DICTIONARY, "zones", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NONE), "", "get_zones");

	ADD_SIGNAL(MethodInfo("moved", PropertyInfo(Variant::NIL, "card", PROPERTY_HINT_NONE, "", PROPERTY_USAGE_NIL_IS_VARIANT), PropertyInfo(Variant::STRING_NAME, "from_zone"), PropertyInfo(Variant::STRING_NAME, "to_zone")));
	ADD_SIGNAL(MethodInfo("shuffled", PropertyInfo(Variant::STRING_NAME, "zone")));
	ADD_SIGNAL(MethodInfo("deck_empty"));
}

void CardGame::_ready() {
	if (seed_value != 0) {
		rng->set_seed(seed_value);
	} else {
		rng->randomize();
	}
}

Array CardGame::zone(const StringName &p_zone) {
	if (!zones.has(p_zone)) {
		zones[p_zone] = Array();
	}
	return zones[p_zone];
}

int64_t CardGame::count(const StringName &p_zone) {
	return zone(p_zone).size();
}

void CardGame::setup(const Array &p_cards) {
	Array keys = zones.keys();
	for (int i = 0; i < keys.size(); i++) {
		zones[keys[i]] = Array();
	}
	zones[StringName("deck")] = p_cards.duplicate();
	shuffle("deck");
}

void CardGame::shuffle(const StringName &p_zone) {
	Array pile = zone(p_zone);
	for (int64_t i = pile.size() - 1; i > 0; i--) {
		int64_t j = rng->randi_range(0, i);
		Variant tmp = pile[i];
		pile[i] = pile[j];
		pile[j] = tmp;
	}
	emit_signal("shuffled", p_zone);
}

// Draw up to n cards into `to`. Returns the cards actually drawn.
Array CardGame::draw(int64_t p_n, const StringName &p_to) {
	Array drawn;
	for (int64_t i = 0; i < p_n; i++) {
		if (hand_limit > 0 && p_to == StringName("hand") && count("hand") >= hand_limit) {
			break;
		}
		if (count("deck") == 0) {
			if (reshuffle_discard && count("discard") > 0) {
				zones[StringName("deck")] = zone("discard").duplicate();
				zones[StringName("discard")] = Array();
				shuffle("deck");
			} else {
				emit_signal("deck_empty");
				break;
			}
		}
		Variant card = zone("deck").pop_back();
		zone(p_to).push_back(card);
		drawn.push_back(card);
		emit_signal("moved", card, StringName("deck"), p_to);
	}
	return drawn;
}

// Move a card between zones. False when it is not in `from`.
bool CardGame::move(const Variant &p_card, const StringName &p_from, const StringName &p_to) {
	Array pile = zone(p_from);
	int64_t index = pile.find(p_card);
	if (index < 0) {
		return false;
	}
	pile.remove_at(index);
	zone(p_to).push_back(p_card);
	emit_signal("moved", p_card, p_from, p_to);
	return true;
}

bool CardGame::play(const Variant &p_card, const StringName &p_to) {
	return move(p_card, "hand", p_to);
}

bool CardGame::discard(const Variant &p_card, const StringName &p_from) {
	return move(p_card, p_from, "discard");
}

void CardGame::discard_hand() {
	Array hand = zone("hand").duplicate();
	for (int i = 0; i < hand.size(); i++) {
		discard(hand[i]);
	}
}

StringName CardGame::find_zone(const Variant &p_card) const {
	Array keys = zones.keys();
	for (int i = 0; i < keys.size(); i++) {
		if (Array(zones[keys[i]]).has(p_card)) {
			return keys[i];
		}
	}
	return StringName();
}

} // namespace toolbox
