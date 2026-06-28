extends SceneTree

func _initialize() -> void:
	print("=== 星界前哨 逻辑测试 ===")
	var gs_script: GDScript = load("res://scripts/autoload/game_state.gd")
	var gs: Node = gs_script.new()
	gs._ready()

	gs.new_game()
	assert(gs.get_resource("credits") == 200)
	var check: Dictionary = gs.can_build("reactor")
	assert(check.ok, check.reason)
	assert(gs.build_or_upgrade("reactor"))
	assert(gs.get_building_level("reactor") == 1)
	gs.start_turn()
	print("回合: ", gs.turn)
	print("反应堆等级: ", gs.get_building_level("reactor"))
	print("测试通过 ✓")
	quit(0)
