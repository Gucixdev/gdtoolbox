class_name DevModule
extends Resource
## One thing a DevBot does. Subclass it, override `run` (a coroutine: use `await bot.step()` and write `bot.input`), return a result
## dictionary and say it in words in `report`. Being a Resource, modules sit in the bot's `modules` array in the Inspector, can be
## saved as .tres and reused between levels.

@export var enabled := true

func label() -> String:
	return "module"

func run(_bot: DevBot) -> Dictionary:
	return {}

## How many things this run found wrong. Counted into DevBot.problems() and the PASS/FAIL line of the report.
func problems() -> int:
	return 0

## False for a module whose result depends on the machine (timings): it is left out of the determinism check.
func deterministic() -> bool:
	return true

func report() -> PackedStringArray:
	return PackedStringArray()
