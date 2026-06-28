extends Node

signal event_ready(event_data: Dictionary)
signal no_event

var events: Array = []
var current_event: Dictionary = {}


func _ready() -> void:
	_load_events()

func _load_events() -> void:
	var file := FileAccess.open("res://data/events.json", FileAccess.READ)
	if not file:
		push_error("无法加载 events.json")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary and parsed.has("events"):
		events = parsed.events


func start_first_turn() -> void:
	GameState.start_turn()
	_pick_event_for_turn()


func advance_after_event() -> void:
	GameState.finish_event_phase()


func pick_event_for_current_turn() -> void:
	_pick_event_for_turn()


func _pick_event_for_turn() -> void:
	current_event = {}
	var turn: int = GameState.turn

	# Scripted events first
	for ev in events:
		if not _event_available(ev):
			continue
		if int(ev.get("trigger_turn", -1)) == turn:
			_trigger_event(ev)
			return

	# Random events after turn 4
	if turn > 4:
		var pool: Array = []
		for ev in events:
			if not _event_available(ev):
				continue
			if int(ev.get("trigger_turn", -1)) == -1:
				pool.append(ev)
		if pool.size() > 0 and randi() % 100 < 35:
			var chosen = pool[randi() % pool.size()]
			_trigger_event(chosen)
			return

	no_event.emit()


func _event_available(ev: Dictionary) -> bool:
	var id: String = str(ev.get("id", ""))
	if bool(ev.get("once", true)) and GameState.was_event_triggered(id):
		return false

	if ev.has("requires"):
		for key in ev.requires:
			if GameState.get_resource(str(key)) < int(ev.requires[key]):
				return false

	if ev.has("requires_flags"):
		for flag in ev.requires_flags:
			if not GameState.has_flag(str(flag)):
				return false

	return true


func _trigger_event(ev: Dictionary) -> void:
	current_event = ev
	event_ready.emit(ev)


func apply_choice(choice_index: int) -> void:
	if current_event.is_empty():
		return
	var choices: Array = current_event.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return

	var choice: Dictionary = choices[choice_index]
	if choice.has("requires"):
		for key in choice.requires:
			if GameState.get_resource(str(key)) < int(choice.requires[key]):
				return

	var effects: Dictionary = choice.get("effects", {})
	GameState.apply_effects(effects)

	for flag in choice.get("flags", []):
		GameState.add_flag(str(flag))

	var event_id: String = str(current_event.get("id", ""))
	if bool(current_event.get("once", true)):
		GameState.mark_event_triggered(event_id)

	current_event = {}
	advance_after_event()


func get_choice_availability(choice: Dictionary) -> Dictionary:
	var result := {"available": true, "reason": ""}
	if choice.has("requires"):
		for key in choice.requires:
			var need: int = int(choice.requires[key])
			var have: int = GameState.get_resource(str(key))
			if have < need:
				result.available = false
				result.reason = "需要 %s ≥ %d" % [_resource_label(str(key)), need]
				return result
	return result


func _resource_label(key: String) -> String:
	match key:
		"credits":
			return "信用点"
		"population":
			return "人口"
		"tech":
			return "科技"
		"influence":
			return "影响力"
		"stability":
			return "稳定度"
		"energy":
			return "能源"
		_:
			return key
