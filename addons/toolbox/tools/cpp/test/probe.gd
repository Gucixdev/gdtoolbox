extends FsmState
# state that logs every hook into the shared static log
static var log: Array = []
var hooks_to_change: String = ""
func _enter(prev: StringName, msg: Dictionary) -> void:
	log.append("enter %s<-%s %s" % [name, prev, msg.get("k", "")])
	if hooks_to_change != "":
		var to := hooks_to_change
		hooks_to_change = ""
		change(StringName(to))
func _exit(next: StringName) -> void:
	log.append("exit %s->%s" % [name, next])
func _update(delta: float) -> void:
	log.append("upd %s" % name)
func _handle_input(event: InputEvent) -> bool:
	log.append("in %s" % name)
	return name == &"Run"
