class_name CardGame
extends Node

## Zones and moves of a card game, with no rules baked in. A card is any Variant (a name, a
## Dictionary, a Resource); the node only moves it between named piles: "deck", "hand",
## "discard" and any others you create (board, exile, graveyard...).
##
##   game.setup(my_cards)            # puts them in "deck" and shuffles
##   game.draw(5)                    # deck -> hand, reshuffling the discard when the deck runs dry
##   game.play(card)                 # hand -> "board" by default
##   game.move(card, "hand", "discard")
##
## `seed_value` makes shuffles repeatable for tests and replays.

signal moved(card: Variant, from_zone: StringName, to_zone: StringName)
signal shuffled(zone: StringName)
signal deck_empty

@export var hand_limit := 0
@export var reshuffle_discard := true
@export var seed_value := 0

var zones: Dictionary = {&"deck": [], &"hand": [], &"discard": [], &"board": []}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

func zone(zone_name: StringName) -> Array:
	if not zones.has(zone_name):
		zones[zone_name] = []
	return zones[zone_name]

func count(zone_name: StringName) -> int:
	return zone(zone_name).size()

func setup(cards: Array) -> void:
	for z in zones:
		zones[z] = []
	zones[&"deck"] = cards.duplicate()
	shuffle(&"deck")

func shuffle(zone_name: StringName = &"deck") -> void:
	var pile := zone(zone_name)
	for i in range(pile.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = pile[i]
		pile[i] = pile[j]
		pile[j] = tmp
	shuffled.emit(zone_name)

## Draw up to n cards into the hand. Returns the cards actually drawn.
func draw(n: int = 1, to: StringName = &"hand") -> Array:
	var drawn: Array = []
	for i in n:
		if hand_limit > 0 and to == &"hand" and count(&"hand") >= hand_limit:
			break
		if count(&"deck") == 0:
			if reshuffle_discard and count(&"discard") > 0:
				zones[&"deck"] = zone(&"discard").duplicate()
				zones[&"discard"] = []
				shuffle(&"deck")
			else:
				deck_empty.emit()
				break
		var card = zone(&"deck").pop_back()
		zone(to).append(card)
		drawn.append(card)
		moved.emit(card, &"deck", to)
	return drawn

## Move a card between zones. False when it is not in `from`.
func move(card: Variant, from: StringName, to: StringName) -> bool:
	var pile := zone(from)
	var index := pile.find(card)
	if index < 0:
		return false
	pile.remove_at(index)
	zone(to).append(card)
	moved.emit(card, from, to)
	return true

func play(card: Variant, to: StringName = &"board") -> bool:
	return move(card, &"hand", to)

func discard(card: Variant, from: StringName = &"hand") -> bool:
	return move(card, from, &"discard")

func discard_hand() -> void:
	for card in zone(&"hand").duplicate():
		discard(card)

func find_zone(card: Variant) -> StringName:
	for z in zones:
		if zones[z].has(card):
			return z
	return &""
