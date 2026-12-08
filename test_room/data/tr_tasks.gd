class_name TrTasks
extends RefCounted

## Test task list for the terminal "tasks" command. There is no quest system in
## the sandbox: a task is "done" when TrState (or a flag recorded by the terminal)
## says so, which is enough to exercise the UI.

const TASKS = [
	{
		"id": "boot",
		"title": "Перевірити термінал",
		"hint": "виконати команду status",
	},
	{
		"id": "sleep",
		"title": "Проспати ніч у ліжку",
		"hint": "ліжко в кутку кімнати, E",
	},
	{
		"id": "hunger",
		"title": "Тримати голод вище 50%",
		"hint": "голод падає з часом, F3 прискорює час",
	},
]

static func is_done(task_id: String, state: TrState, flags: Dictionary) -> bool:
	match task_id:
		"boot":
			return flags.get("status_used", false)
		"sleep":
			return state != null and state.slept_once
		"hunger":
			return state != null and state.get_stat(&"hunger") > 50.0
	return false

## Ready-to-print lines, BBCode coloured marks included.
static func get_lines(state: TrState, flags: Dictionary) -> Array:
	var lines: Array = []
	for task: Dictionary in TASKS:
		var done: bool = is_done(task["id"], state, flags)
		var mark: String = "[color=#7CFF9A][V][/color]" if done else "[color=#FF9A7C][ ][/color]"
		lines.append("%s %s [color=#8899AA]· %s[/color]" % [mark, task["title"], task["hint"]])
	return lines
