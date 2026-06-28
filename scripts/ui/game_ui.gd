extends Control

@onready var turn_label: Label = $MainLayout/TopBar/TurnLabel
@onready var phase_label: Label = $MainLayout/TopBar/PhaseLabel
@onready var credits_label: Label = $MainLayout/TopBar/Resources/Credits
@onready var population_label: Label = $MainLayout/TopBar/Resources/Population
@onready var tech_label: Label = $MainLayout/TopBar/Resources/Tech
@onready var influence_label: Label = $MainLayout/TopBar/Resources/Influence
@onready var stability_label: Label = $MainLayout/TopBar/Resources/Stability
@onready var energy_label: Label = $MainLayout/TopBar/Resources/Energy

@onready var event_panel: PanelContainer = $MainLayout/Content/EventPanel
@onready var event_title: Label = $MainLayout/Content/EventPanel/EventVBox/EventTitle
@onready var event_text: RichTextLabel = $MainLayout/Content/EventPanel/EventVBox/EventText
@onready var choices_box: VBoxContainer = $MainLayout/Content/EventPanel/EventVBox/ChoicesBox
@onready var no_event_label: Label = $MainLayout/Content/EventPanel/EventVBox/NoEventLabel

@onready var colony_panel: PanelContainer = $MainLayout/Content/ColonyPanel
@onready var buildings_list: VBoxContainer = $MainLayout/Content/ColonyPanel/ColonyVBox/BuildingsScroll/BuildingsList
@onready var flags_label: RichTextLabel = $MainLayout/Content/ColonyPanel/ColonyVBox/FlagsLabel
@onready var energy_status: Label = $MainLayout/Content/ColonyPanel/ColonyVBox/EnergyStatus

@onready var end_turn_button: Button = $MainLayout/BottomBar/EndTurnButton
@onready var log_label: RichTextLabel = $MainLayout/BottomBar/LogLabel

@onready var game_over_panel: PanelContainer = $GameOverPanel
@onready var game_over_title: Label = $GameOverPanel/GameOverVBox/Title
@onready var game_over_text: Label = $GameOverPanel/GameOverVBox/Text
@onready var restart_button: Button = $GameOverPanel/GameOverVBox/RestartButton
@onready var menu_button: Button = $GameOverPanel/GameOverVBox/MenuButton

var _awaiting_event: bool = true


func _ready() -> void:
	_apply_theme()
	game_over_panel.visible = false
	event_panel.visible = true
	colony_panel.visible = false
	no_event_label.visible = false

	end_turn_button.pressed.connect(_on_end_turn_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	GameState.resources_changed.connect(_refresh_resources)
	GameState.buildings_changed.connect(_refresh_buildings)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.game_over.connect(_on_game_over)
	StoryManager.event_ready.connect(_show_event)
	StoryManager.no_event.connect(_show_no_event)

	GameState.new_game()
	_refresh_all()
	StoryManager.start_first_turn()


func _apply_theme() -> void:
	var bg := Color(0.04, 0.08, 0.14)
	var panel := Color(0.08, 0.14, 0.22)
	var accent := Color(0.31, 0.76, 0.97)
	var gold := Color(1.0, 0.84, 0.31)

	$Background.color = bg
	for node in [event_panel, colony_panel, game_over_panel]:
		var style := StyleBoxFlat.new()
		style.bg_color = panel
		style.border_color = accent
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 12
		style.content_margin_bottom = 12
		node.add_theme_stylebox_override("panel", style)

	event_title.add_theme_color_override("font_color", gold)
	turn_label.add_theme_color_override("font_color", accent)


func _refresh_all() -> void:
	_refresh_resources()
	_refresh_buildings()
	_refresh_flags()
	_update_turn_ui()


func _refresh_resources() -> void:
	credits_label.text = "信用点: %d" % GameState.get_resource("credits")
	population_label.text = "人口: %d" % GameState.get_resource("population")
	tech_label.text = "科技: %d" % GameState.get_resource("tech")
	influence_label.text = "影响力: %d" % GameState.get_resource("influence")
	stability_label.text = "稳定度: %d" % GameState.get_resource("stability")
	energy_label.text = "能源: %d" % GameState.get_resource("energy")

	var est := GameState.get_energy_status()
	energy_status.text = "能源负荷: %d / %d %s" % [
		est.usage, est.capacity, "✓" if est.ok else "⚠ 超负荷"
	]


func _refresh_buildings() -> void:
	for child in buildings_list.get_children():
		child.queue_free()

	for bid in GameState.building_defs:
		var def: Dictionary = GameState.building_defs[bid]
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_lbl := Label.new()
		var level: int = GameState.get_building_level(bid)
		name_lbl.text = "%s  Lv.%d / %d" % [def.name, level, int(def.get("max_level", 1))]
		name_lbl.add_theme_font_size_override("font_size", 16)
		var desc_lbl := Label.new()
		desc_lbl.text = def.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
		desc_lbl.add_theme_font_size_override("font_size", 13)
		info.add_child(name_lbl)
		info.add_child(desc_lbl)

		var btn := Button.new()
		var check := GameState.can_build(bid)
		btn.text = "建造/升级 (%d)" % int(def.get("cost", 0))
		btn.disabled = not check.ok or GameState.phase != GameState.Phase.MANAGEMENT
		btn.tooltip_text = check.reason if not check.ok else def.description
		btn.pressed.connect(_on_build_pressed.bind(bid))

		row.add_child(info)
		row.add_child(btn)
		buildings_list.add_child(row)


func _refresh_flags() -> void:
	if GameState.flags.is_empty():
		flags_label.text = "[color=#8899aa]关键决策记录：尚无[/color]"
	else:
		var lines: PackedStringArray = []
		for f in GameState.flags:
			lines.append("• " + _flag_label(f))
		flags_label.text = "[color=#aabbcc]关键决策记录：[/color]\n" + "\n".join(lines)


func _flag_label(flag: String) -> String:
	var labels := {
		"chose_archive": "优先保存典籍",
		"chose_reactor": "优先保障能源",
		"scouted": "勘察了周边",
		"feigned_loyalty": "表面臣服帝国",
		"defied_empire": "拒绝帝国效忠",
		"bribed_envoy": "贿赂帝国使节",
		"bought_blueprint": "购入走私蓝图",
		"allied_rebels": "结盟反抗军",
		"seldon_path": "追随谢顿预言",
		"droid_rights": "赋予机器人权利",
		"secret_route": "保密超空间航道",
		"victory_tech": "以科技赢得终局",
		"victory_diplomacy": "以外交赢得终局",
		"victory_evacuation": "战略疏散赢得终局",
	}
	return labels.get(flag, flag)


func _update_turn_ui() -> void:
	turn_label.text = "第 %d / %d 回合" % [GameState.turn, GameState.MAX_TURNS]
	match GameState.phase:
		GameState.Phase.EVENT:
			phase_label.text = "阶段：剧情事件"
		GameState.Phase.MANAGEMENT:
			phase_label.text = "阶段：基地建设"
	end_turn_button.disabled = GameState.phase != GameState.Phase.MANAGEMENT


func _on_phase_changed(phase_name: String) -> void:
	_awaiting_event = phase_name == "event"
	event_panel.visible = phase_name == "event"
	colony_panel.visible = phase_name == "management"
	_update_turn_ui()
	_refresh_buildings()


func _show_event(event_data: Dictionary) -> void:
	no_event_label.visible = false
	event_title.text = str(event_data.get("title", "事件"))
	event_text.text = str(event_data.get("text", ""))

	for child in choices_box.get_children():
		child.queue_free()

	var choices: Array = event_data.get("choices", [])
	for i in choices.size():
		var choice: Dictionary = choices[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = _format_choice(choice)
		var avail := StoryManager.get_choice_availability(choice)
		btn.disabled = not avail.available
		if not avail.available:
			btn.tooltip_text = avail.reason
		btn.pressed.connect(_on_choice_pressed.bind(i))
		choices_box.add_child(btn)

	_append_log("[剧情] %s" % event_data.get("title", ""))


func _format_choice(choice: Dictionary) -> String:
	var text: String = str(choice.get("text", ""))
	var effects: Dictionary = choice.get("effects", {})
	if effects.is_empty():
		return text
	var parts: PackedStringArray = []
	for key in effects:
		var val: int = int(effects[key])
		var sign := "+" if val >= 0 else ""
		parts.append("%s%s %s" % [sign, val, _res_short(key)])
	return "%s  (%s)" % [text, ", ".join(parts)]


func _res_short(key: String) -> String:
	match key:
		"credits": return "信用点"
		"population": return "人口"
		"tech": return "科技"
		"influence": return "影响力"
		"stability": return "稳定"
		"energy": return "能源"
		_: return key


func _show_no_event() -> void:
	event_title.text = "平静的一回合"
	event_text.text = "殖民地的日常运转井然有序。官员们汇报一切正常，你可以专注于基地建设。"
	for child in choices_box.get_children():
		child.queue_free()
	no_event_label.visible = true
	no_event_label.text = "本回合无特殊剧情事件，请管理基地后结束回合。"
	StoryManager.advance_after_event()


func _on_choice_pressed(index: int) -> void:
	StoryManager.apply_choice(index)
	_refresh_all()


func _on_build_pressed(building_id: String) -> void:
	if GameState.build_or_upgrade(building_id):
		var name: String = GameState.building_defs[building_id].name
		_append_log("[建设] 升级 %s 至 Lv.%d" % [name, GameState.get_building_level(building_id)])
		_refresh_all()


func _on_end_turn_pressed() -> void:
	_append_log("[系统] 结束第 %d 回合" % GameState.turn)
	GameState.end_turn()
	if GameState.game_active:
		_refresh_all()
		if GameState.phase == GameState.Phase.EVENT:
			StoryManager.pick_event_for_current_turn()


func _on_game_over(won: bool, message: String) -> void:
	game_over_panel.visible = true
	game_over_title.text = "胜利！" if won else "游戏结束"
	game_over_title.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5) if won else Color(0.95, 0.4, 0.4))
	game_over_text.text = message


func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _append_log(line: String) -> void:
	var current := log_label.text
	if current.length() > 800:
		current = current.substr(current.length() - 600)
	log_label.text = current + line + "\n"
