extends Node

signal resources_changed
signal buildings_changed
signal turn_advanced
signal game_over(victory: bool, message: String)
signal phase_changed(phase: String)

const MAX_TURNS := 20
const WIN_POPULATION := 400
const WIN_STABILITY := 40

enum Phase { EVENT, MANAGEMENT, END_TURN }

var turn: int = 0
var phase: Phase = Phase.EVENT
var game_active: bool = false
var victory: bool = false

var resources := {
	"credits": 200,
	"population": 120,
	"tech": 10,
	"influence": 5,
	"stability": 60,
	"energy": 10,
}

var buildings: Dictionary = {}
var flags: Array[String] = []
var triggered_events: Array[String] = []
var building_defs: Dictionary = {}

var action_taken_this_turn: bool = false


func _ready() -> void:
	_load_buildings()


func _load_buildings() -> void:
	var file := FileAccess.open("res://data/buildings.json", FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			building_defs = parsed


func new_game() -> void:
	turn = 0
	phase = Phase.EVENT
	game_active = true
	victory = false
	action_taken_this_turn = false
	resources = {
		"credits": 200,
		"population": 120,
		"tech": 10,
		"influence": 5,
		"stability": 60,
		"energy": 10,
	}
	buildings = {}
	flags.clear()
	triggered_events.clear()
	resources_changed.emit()
	buildings_changed.emit()


func get_resource(key: String) -> int:
	return int(resources.get(key, 0))


func apply_effects(effects: Dictionary) -> void:
	for key in effects:
		if resources.has(key):
			resources[key] = clampi(int(resources[key]) + int(effects[key]), _min_for(key), _max_for(key))
	resources_changed.emit()
	_check_game_over()


func _min_for(key: String) -> int:
	match key:
		"stability", "tech", "influence", "energy", "population":
			return 0
		"credits":
			return -500
		_:
			return 0


func _max_for(key: String) -> int:
	match key:
		"stability":
			return 100
		_:
			return 9999


func add_flag(flag: String) -> void:
	if flag != "" and flag not in flags:
		flags.append(flag)


func has_flag(flag: String) -> bool:
	return flag in flags


func mark_event_triggered(event_id: String) -> void:
	if event_id not in triggered_events:
		triggered_events.append(event_id)


func was_event_triggered(event_id: String) -> bool:
	return event_id in triggered_events


func get_building_level(building_id: String) -> int:
	return int(buildings.get(building_id, 0))


func can_build(building_id: String) -> Dictionary:
	var result := {"ok": false, "reason": ""}
	if not building_defs.has(building_id):
		result.reason = "未知建筑"
		return result
	if action_taken_this_turn:
		result.reason = "本回合已执行建设行动"
		return result

	var def: Dictionary = building_defs[building_id]
	var level: int = get_building_level(building_id)
	var max_level: int = int(def.get("max_level", 1))
	if level >= max_level:
		result.reason = "已达最高等级"
		return result

	if def.has("requires"):
		for req_id in def.requires:
			if get_building_level(str(req_id)) < int(def.requires[req_id]):
				var req_name: String = building_defs.get(str(req_id), {}).get("name", str(req_id))
				result.reason = "需要先建造 %s" % req_name
				return result

	var cost: int = int(def.get("cost", 0))
	if get_resource("credits") < cost:
		result.reason = "信用点不足（需要 %d）" % cost
		return result

	var energy_cost: int = int(def.get("energy_cost", 0))
	var future_energy: int = get_resource("energy") + _preview_energy_gain(building_id)
	var used_energy: int = _total_energy_usage() + energy_cost
	if used_energy > future_energy and get_building_level(building_id) == 0:
		result.reason = "能源不足（需要 %d 能源容量）" % energy_cost
		return result

	result.ok = true
	return result


func _preview_energy_gain(building_id: String) -> int:
	var def: Dictionary = building_defs.get(building_id, {})
	var effects: Dictionary = def.get("effects", {})
	return int(effects.get("energy", 0))


func _total_energy_usage() -> int:
	var total := 0
	for bid in buildings:
		var level: int = int(buildings[bid])
		if level <= 0:
			continue
		var def: Dictionary = building_defs.get(bid, {})
		total += int(def.get("energy_cost", 0)) * level
	return total


func build_or_upgrade(building_id: String) -> bool:
	var check := can_build(building_id)
	if not check.ok:
		return false

	var def: Dictionary = building_defs[building_id]
	resources["credits"] -= int(def.get("cost", 0))
	buildings[building_id] = get_building_level(building_id) + 1
	action_taken_this_turn = true
	resources_changed.emit()
	buildings_changed.emit()
	return true


func start_turn() -> void:
	turn += 1
	action_taken_this_turn = false
	_apply_building_production()
	phase = Phase.EVENT
	phase_changed.emit(_phase_name())
	resources_changed.emit()
	turn_advanced.emit(turn)


func finish_event_phase() -> void:
	phase = Phase.MANAGEMENT
	phase_changed.emit(_phase_name())


func end_turn() -> void:
	_apply_upkeep()
	_check_game_over()
	if not game_active:
		return
	if turn >= MAX_TURNS:
		_resolve_endgame()
		return
	start_turn()


func _apply_building_production() -> void:
	for bid in buildings:
		var level: int = int(buildings[bid])
		if level <= 0:
			continue
		var def: Dictionary = building_defs.get(bid, {})
		var effects: Dictionary = def.get("effects", {})
		for key in effects:
			if key == "energy":
				continue
			if resources.has(key):
				resources[key] = clampi(int(resources[key]) + int(effects[key]) * level, _min_for(key), _max_for(key))


func _apply_upkeep() -> void:
	var usage := _total_energy_usage()
	var energy := get_resource("energy")
	if usage > energy:
		resources["stability"] = clampi(get_resource("stability") - 5, 0, 100)
		resources["credits"] = get_resource("credits") - 10

	# Population consumes credits
	var upkeep: int = maxi(0, get_resource("population") / 50)
	resources["credits"] -= upkeep

	resources_changed.emit()


func _check_game_over() -> void:
	if not game_active:
		return
	if get_resource("stability") <= 0:
		game_active = false
		game_over.emit(false, "殖民地陷入全面暴动，前哨秩序彻底崩溃。")
	elif get_resource("population") <= 0:
		game_active = false
		game_over.emit(false, "最后一名殖民者离开了泰拉边缘星，基地沦为死城。")
	elif get_resource("credits") <= -500:
		game_active = false
		game_over.emit(false, "财政彻底破产，舰队与供应商纷纷离去。")


func _resolve_endgame() -> void:
	var pop_ok := get_resource("population") >= WIN_POPULATION
	var stab_ok := get_resource("stability") >= WIN_STABILITY
	var has_victory_flag := has_flag("victory_tech") or has_flag("victory_diplomacy") or has_flag("victory_evacuation")

	game_active = false
	if pop_ok and stab_ok and has_victory_flag:
		victory = true
		game_over.emit(true, "你成功守护了知识的火种。心理史学预言：这座前哨将成为银河新秩序的起点。")
	elif pop_ok or stab_ok:
		victory = true
		game_over.emit(true, "基地勉强存续下来。文明复兴的道路依然漫长，但希望尚未熄灭。")
	else:
		game_over.emit(false, "二十年过去，前哨未能通过终极考验。帝国的阴影中，又一盏文明之灯熄灭了。")


func get_energy_status() -> Dictionary:
	var usage := _total_energy_usage()
	return {
		"usage": usage,
		"capacity": get_resource("energy"),
		"ok": usage <= get_resource("energy"),
	}


func _phase_name() -> String:
	match phase:
		Phase.EVENT:
			return "event"
		Phase.MANAGEMENT:
			return "management"
		_:
			return "unknown"
