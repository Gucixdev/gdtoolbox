#pragma once

// CardGame: zones and moves of a card game, no rules baked in. A card is any Variant; the node
// only moves it between named piles: "deck", "hand", "discard", "board" and any you create.
//   game.setup(cards); game.draw(5); game.play(card); game.move(card, "hand", "discard")
// seed_value makes shuffles repeatable (same sequence as RandomNumberGenerator.seed).

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace toolbox {

using namespace godot;

class CardGame : public Node {
	GDCLASS(CardGame, Node)

	int64_t hand_limit = 0;
	bool reshuffle_discard = true;
	int64_t seed_value = 0;
	Dictionary zones;
	Ref<RandomNumberGenerator> rng;

protected:
	static void _bind_methods();

public:
	CardGame();

	void set_hand_limit(int64_t p_v) { hand_limit = p_v; }
	int64_t get_hand_limit() const { return hand_limit; }
	void set_reshuffle_discard(bool p_on) { reshuffle_discard = p_on; }
	bool get_reshuffle_discard() const { return reshuffle_discard; }
	void set_seed_value(int64_t p_v) { seed_value = p_v; }
	int64_t get_seed_value() const { return seed_value; }
	Dictionary get_zones() const { return zones; }

	Array zone(const StringName &p_zone);
	int64_t count(const StringName &p_zone);
	void setup(const Array &p_cards);
	void shuffle(const StringName &p_zone = "deck");
	Array draw(int64_t p_n = 1, const StringName &p_to = "hand");
	bool move(const Variant &p_card, const StringName &p_from, const StringName &p_to);
	bool play(const Variant &p_card, const StringName &p_to = "board");
	bool discard(const Variant &p_card, const StringName &p_from = "hand");
	void discard_hand();
	StringName find_zone(const Variant &p_card) const;

	void _ready() override;
};

} // namespace toolbox
