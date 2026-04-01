extends Control

const Log := preload("res://scripts/core/debug/logger.gd")

var _controller := MatchController.new()
var _board_view := BoardView.new()

var _match_started := false
var _latest_result: Dictionary = {}
var _content_sections: Array[Dictionary] = []
var _local_turn_timer_remaining := 0.0
var _tracked_turn_signature := ""

var _viewer_player_id := ""
var _last_sensitive_player_id := ""
var _pass_overlay_visible := false
var _pass_overlay_target_player_id := ""
var _reveal_overrides: Dictionary = {}

var _pending_setup_vertex_id := ""
var _pending_setup_choices: Dictionary = {}
var _pending_action_mode := ""
var _pending_structure_type := ""
var _selected_source_vertex_id := ""
var _selected_target_vertex_id := ""
var _selected_target_edge_id := ""
var _pending_route_vertex_ids: Array[String] = []
var _inspected_vertex_id := ""
var _inspected_edge_id := ""

var _menu_layer := Control.new()
var _menu_validation_toggle := CheckBox.new()
var _seed_input := LineEdit.new()
var _menu_report := TextEdit.new()

var _match_shell := Control.new()
var _summary_label := Label.new()
var _phase_label := Label.new()
var _prompt_label := RichTextLabel.new()
var _selection_label := RichTextLabel.new()
var _common_areas_label := RichTextLabel.new()
var _top_player_panel := RichTextLabel.new()
var _bottom_player_panel := RichTextLabel.new()
var _action_panel := VBoxContainer.new()
var _combat_panel := RichTextLabel.new()
var _history_panel := TextEdit.new()
var _result_panel := TextEdit.new()

var _pass_overlay := ColorRect.new()
var _pass_overlay_label := RichTextLabel.new()
var _pass_overlay_button := Button.new()

func _ready() -> void:
	Log.log("Main screen ready started.", "scene")
	_build_layout()
	_seed_input.text = "104729"
	_controller.boot()
	set_process(true)
	_refresh()
	Log.log("Main screen ready completed.", "scene", {
		"boot_failed": _controller.get_match_state() == null,
		"boot_error_count": _controller.get_boot_errors().size(),
	})

func _process(delta: float) -> void:
	if not _match_started:
		return
	var match_state := _controller.get_match_state()
	if match_state == null:
		return
	var sensitive_player_id := _get_sensitive_player_id()
	var signature := "%s|%d|%d|%s|%s|%s" % [
		match_state.stage_state.stage_name,
		match_state.round_state.round_number,
		match_state.turn_state.turn_number,
		match_state.turn_state.active_player_id,
		match_state.turn_state.turn_phase,
		sensitive_player_id,
	]
	if signature != _tracked_turn_signature:
		_tracked_turn_signature = signature
		_local_turn_timer_remaining = float(match_state.turn_state.timer_state.max_seconds)
		_sync_sensitive_view(match_state)
		_refresh()
	if match_state.stage_state.stage_name == "setup" or match_state.stage_state.game_over:
		return
	if _pass_overlay_visible:
		return
	if match_state.turn_state.timer_state.expired or match_state.turn_state.timer_state.is_paused:
		return
	if match_state.turn_state.turn_phase == "game_over":
		return
	_local_turn_timer_remaining = maxf(0.0, _local_turn_timer_remaining - delta)
	if _local_turn_timer_remaining <= 0.0:
		var active_player_id: String = match_state.turn_state.active_player_id
		_set_result(_controller.apply_action(ActionTypes.EXPIRE_TURN_TIMER, active_player_id))
	else:
		_refresh_header(match_state)

func _build_layout() -> void:
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 16)
	root.add_theme_constant_override("margin_top", 16)
	root.add_theme_constant_override("margin_right", 16)
	root.add_theme_constant_override("margin_bottom", 16)
	add_child(root)

	var stack := Control.new()
	stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(stack)

	_menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_menu_layer)
	_build_menu()

	_match_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_match_shell)
	_build_match_shell()

	_pass_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass_overlay.color = Color(0.06, 0.07, 0.09, 0.96)
	stack.add_child(_pass_overlay)

	var overlay_center := CenterContainer.new()
	overlay_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass_overlay.add_child(overlay_center)

	var overlay_panel := PanelContainer.new()
	overlay_panel.custom_minimum_size = Vector2(520, 280)
	overlay_center.add_child(overlay_panel)

	var overlay_content := VBoxContainer.new()
	overlay_content.add_theme_constant_override("separation", 12)
	overlay_panel.add_child(overlay_content)

	var overlay_title := Label.new()
	overlay_title.text = "Pass Device"
	overlay_content.add_child(overlay_title)

	_pass_overlay_label.fit_content = true
	_pass_overlay_label.scroll_active = false
	overlay_content.add_child(_pass_overlay_label)

	_pass_overlay_button.text = "Reveal Next Seat"
	_pass_overlay_button.pressed.connect(_on_pass_overlay_confirmed)
	overlay_content.add_child(_pass_overlay_button)

func _build_menu() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 520)
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)

	var title := Label.new()
	title.text = "Doriand V1"
	content.add_child(title)

	var subtitle := RichTextLabel.new()
	subtitle.fit_content = true
	subtitle.scroll_active = false
	subtitle.text = "Local 2-player hotseat shell. The board stays central, hidden information is seat-gated, and the action history remains visible throughout the match."
	content.add_child(subtitle)

	var seed_row := HBoxContainer.new()
	content.add_child(seed_row)

	var seed_label := Label.new()
	seed_label.text = "Debug Seed"
	seed_row.add_child(seed_label)

	_seed_input.custom_minimum_size = Vector2(180, 0)
	seed_row.add_child(_seed_input)

	var start_button := Button.new()
	start_button.text = "Start New 2-Player Hotseat Match"
	start_button.pressed.connect(_on_start_match_pressed)
	seed_row.add_child(start_button)

	_menu_validation_toggle.text = "Show Content Validation Report"
	_menu_validation_toggle.toggled.connect(_on_menu_validation_toggled)
	content.add_child(_menu_validation_toggle)

	_menu_report.editable = false
	_menu_report.visible = false
	_menu_report.custom_minimum_size = Vector2(0, 320)
	content.add_child(_menu_report)

func _build_match_shell() -> void:
	var layout := VBoxContainer.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 10)
	_match_shell.add_child(layout)

	var header_panel := PanelContainer.new()
	layout.add_child(header_panel)

	var header_content := VBoxContainer.new()
	header_content.add_theme_constant_override("separation", 4)
	header_panel.add_child(header_content)
	header_content.add_child(_summary_label)
	header_content.add_child(_phase_label)
	header_content.add_child(_prompt_label)
	_prompt_label.fit_content = true
	_prompt_label.scroll_active = false

	var main_row := HSplitContainer.new()
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(main_row)

	var left_column := VBoxContainer.new()
	left_column.custom_minimum_size = Vector2(310, 0)
	left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_child(left_column)

	left_column.add_child(_build_titled_panel("Contextual View", _selection_label, 210))
	left_column.add_child(_build_titled_panel("Common Areas", _common_areas_label, 250))
	left_column.add_child(_build_titled_panel("Latest Result", _result_panel, 150))
	_selection_label.fit_content = true
	_common_areas_label.fit_content = true
	_result_panel.editable = false

	var center_column := VBoxContainer.new()
	center_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_child(center_column)

	center_column.add_child(_build_titled_panel("Seat North", _top_player_panel, 180))
	_top_player_panel.fit_content = true

	var board_panel := PanelContainer.new()
	board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_column.add_child(board_panel)

	var board_content := VBoxContainer.new()
	board_panel.add_child(board_content)
	var board_title := Label.new()
	board_title.text = "Board"
	board_content.add_child(board_title)

	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.custom_minimum_size = Vector2(760, 560)
	_board_view.vertex_selected.connect(_on_board_vertex_selected)
	_board_view.edge_selected.connect(_on_board_edge_selected)
	board_content.add_child(_board_view)

	center_column.add_child(_build_titled_panel("Seat South", _bottom_player_panel, 220))
	_bottom_player_panel.fit_content = true

	var right_column := VBoxContainer.new()
	right_column.custom_minimum_size = Vector2(360, 0)
	right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_child(right_column)

	var action_panel_container := PanelContainer.new()
	action_panel_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_child(action_panel_container)

	var action_shell := VBoxContainer.new()
	action_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_panel_container.add_child(action_shell)

	var action_title := Label.new()
	action_title.text = "Action Stack"
	action_shell.add_child(action_title)

	var action_scroll := ScrollContainer.new()
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_shell.add_child(action_scroll)
	action_scroll.add_child(_action_panel)

	right_column.add_child(_build_titled_panel("Combat Panel", _combat_panel, 180))
	_combat_panel.fit_content = true

	right_column.add_child(_build_titled_panel("Action History", _history_panel, 320))
	_history_panel.editable = false

func _build_titled_panel(title: String, child: Control, minimum_height: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, minimum_height)
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	var label := Label.new()
	label.text = title
	content.add_child(label)
	child.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(child)
	return panel

func _on_menu_validation_toggled(pressed: bool) -> void:
	_menu_report.visible = pressed
	_refresh()

func _on_start_match_pressed() -> void:
	var seed_value := _seed_input.text.to_int()
	Log.log("Start match requested from UI.", "ui", {"seed": seed_value})
	_controller.rebuild_with_seed(seed_value)
	_match_started = true
	_viewer_player_id = ""
	_last_sensitive_player_id = ""
	_reveal_overrides.clear()
	_pending_setup_vertex_id = ""
	_pending_setup_choices.clear()
	_reset_board_action_state()
	_latest_result = {
		"result_type": "info",
		"summary": "Started a new hotseat match with seed %d." % seed_value,
	}
	_refresh()

func _refresh() -> void:
	_refresh_content_validation()
	_menu_layer.visible = not _match_started
	_match_shell.visible = _match_started
	if not _match_started:
		return
	var match_state := _controller.get_match_state()
	if match_state == null:
		Log.error("Main screen refresh detected a null match state.", "scene", {
			"boot_errors": _controller.get_boot_errors(),
		})
		_summary_label.text = "Content validation failed. Match boot aborted."
		_phase_label.text = ""
		_prompt_label.text = "\n".join(_controller.get_boot_errors())
		_selection_label.text = "Fix external data and return to the start flow."
		_common_areas_label.text = ""
		_top_player_panel.text = ""
		_bottom_player_panel.text = ""
		_combat_panel.text = ""
		_history_panel.text = ""
		_result_panel.text = ""
		_refresh_action_panel(null)
		return
	_sync_sensitive_view(match_state)
	_refresh_header(match_state)
	_board_view.set_board_context(match_state, _build_board_context(match_state), false)
	_refresh_player_panels(match_state)
	_refresh_selection_panel(match_state)
	_refresh_common_areas(match_state)
	_refresh_action_panel(match_state)
	_refresh_combat_panel(match_state)
	_refresh_history_panel(match_state)
	_result_panel.text = JSON.stringify(_latest_result, "\t")
	_refresh_pass_overlay()

func _refresh_content_validation() -> void:
	var catalog := _controller.get_card_catalog()
	_content_sections = catalog.get_debug_sections()
	var lines: Array[String] = []
	lines.append("Version: %s" % catalog.content_version)
	lines.append("Name: %s" % catalog.content_name)
	lines.append("")
	if catalog.validation_errors.is_empty():
		lines.append("Errors: none")
	else:
		lines.append("Errors:")
		for error_text in catalog.validation_errors:
			lines.append("- %s" % error_text)
	lines.append("")
	if catalog.validation_warnings.is_empty():
		lines.append("Warnings: none")
	else:
		lines.append("Warnings:")
		for warning_text in catalog.validation_warnings:
			lines.append("- %s" % warning_text)
	_menu_report.text = "\n".join(lines)

func _refresh_header(match_state: MatchState) -> void:
	var timer_text := "n/a"
	if match_state.stage_state.stage_name != "setup" and not match_state.stage_state.game_over:
		timer_text = "paused" if match_state.turn_state.timer_state.is_paused else str(int(ceil(_local_turn_timer_remaining)))
	var combat_text := "none"
	if match_state.combat_state.active:
		combat_text = "%s / %s" % [match_state.combat_state.mode, match_state.combat_state.phase]
	_summary_label.text = "Stage %d %s | Round %d | Turn %d | Active %s | Viewer %s | Seed %d" % [
		match_state.stage_state.stage_number,
		match_state.stage_state.stage_name,
		match_state.round_state.round_number,
		match_state.turn_state.turn_number,
		match_state.turn_state.active_player_id,
		_viewer_player_id if _viewer_player_id != "" else "neutral",
		match_state.setup_state.debug_seed,
	]
	_phase_label.text = "Phase %s | Timer %s | Combat %s | Mandatory uses %d/2" % [
		match_state.turn_state.turn_phase,
		timer_text,
		combat_text,
		match_state.turn_state.mandatory_cards_used_this_turn,
	]
	_prompt_label.text = _build_prompt_text(match_state)

func _sync_sensitive_view(match_state: MatchState) -> void:
	var sensitive_player_id := _get_sensitive_player_id()
	if sensitive_player_id == _last_sensitive_player_id:
		if sensitive_player_id == "":
			_pass_overlay_visible = false
		return
	_last_sensitive_player_id = sensitive_player_id
	_viewer_player_id = ""
	_reveal_overrides.clear()
	_pending_setup_vertex_id = ""
	_pending_setup_choices.clear()
	_reset_board_action_state()
	if sensitive_player_id == "":
		_pass_overlay_visible = false
		_pass_overlay_target_player_id = ""
	else:
		_pass_overlay_visible = true
		_pass_overlay_target_player_id = sensitive_player_id

func _refresh_pass_overlay() -> void:
	_pass_overlay.visible = _pass_overlay_visible
	if not _pass_overlay_visible:
		return
	_pass_overlay_label.text = "\n".join([
		"The previous seat has been concealed.",
		"Pass the device to %s." % _pass_overlay_target_player_id.capitalize(),
		"Private hand, grimoire, inventory, dungeon, cemetery, pact, and creature pile information stays hidden until you confirm.",
	])
	_pass_overlay_button.text = "Reveal %s Private View" % _pass_overlay_target_player_id.capitalize()

func _on_pass_overlay_confirmed() -> void:
	_viewer_player_id = _pass_overlay_target_player_id
	_pass_overlay_visible = false
	_refresh()

func _set_result(result: Dictionary) -> void:
	_latest_result = result.duplicate(true)
	var result_type := String(_latest_result.get("result_type", "unknown"))
	if result_type == "validation_failure":
		Log.warn("UI received validation failure result.", "ui_result", _latest_result)
	else:
		Log.log("UI updated latest result.", "ui_result", _latest_result)
	_refresh()

func _get_private_zone_visibility(player_id: String) -> Dictionary:
	var override := Dictionary(_reveal_overrides.get(player_id, {}))
	return {
		"hand": _viewer_player_id == player_id or bool(override.get("private_piles", false)),
		"grimoire": _viewer_player_id == player_id or bool(override.get("grimoire", false)),
		"private_piles": _viewer_player_id == player_id or bool(override.get("private_piles", false)),
	}

func _refresh_player_panels(match_state: MatchState) -> void:
	var player_ids := match_state.get_player_ids()
	if player_ids.size() < 2:
		_top_player_panel.text = ""
		_bottom_player_panel.text = ""
		return
	_top_player_panel.text = _build_player_panel_text(match_state, player_ids[1])
	_bottom_player_panel.text = _build_player_panel_text(match_state, player_ids[0])

func _build_player_panel_text(match_state: MatchState, player_id: String) -> String:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var visibility := _get_private_zone_visibility(player_id)
	var hand_visible := bool(visibility.get("hand", false))
	var grimoire_visible := bool(visibility.get("grimoire", false))
	var pile_visible := bool(visibility.get("private_piles", false))
	var resource_line := "Resources: %s" % JSON.stringify(player_state.resource_state.amounts)
	var relics: Array[String] = []
	for relic_id in player_state.relic_state.relic_ids:
		if player_state.relic_state.inactive_relic_ids.has(relic_id):
			relics.append("%s (inactive)" % relic_id)
		else:
			relics.append(relic_id)
	var banner_ids := player_state.banner_state.claimed_banner_ids.duplicate()
	for banner_id in player_state.banner_state.active_banner_ids:
		if not banner_ids.has(banner_id):
			banner_ids.append(banner_id)
	banner_ids.sort()
	var hand_line := "Hand: %s" % _format_card_fan(match_state, player_state.deck_state.hand_card_ids, hand_visible)
	var grimoire_line := "Grimoire: %s" % _format_card_list(match_state, player_state.deck_state.grimoire_card_ids, grimoire_visible)
	var draw_line := "Decks: draw %d | discard %d | active %d | pending draft %d" % [
		player_state.deck_state.draw_pile.size(),
		player_state.deck_state.discard_pile.size(),
		player_state.deck_state.active_card_ids.size(),
		player_state.pending_draft_hand_card_ids.size(),
	]
	var fortress_lines: Array[String] = []
	for fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[fortress_id]
		var occupant_text := _build_fortress_occupancy_text(match_state, player_id, fortress_id, pile_visible)
		fortress_lines.append("%s @ %s %s | occupants %s" % [
			fortress.fortress_type,
			fortress.vertex_id,
			"[relic]" if fortress.has_relic else "",
			occupant_text,
		])
	if fortress_lines.is_empty():
		fortress_lines.append("none")
	var private_piles := _build_private_pile_summary(match_state, player_id, pile_visible)
	return "\n".join([
		"%s%s" % [
			player_state.display_name,
			" [ACTIVE]" if player_id == match_state.turn_state.active_player_id else "",
		],
		"Kingdom: %s | VP %d | Relics: %s | Fortress seals %d" % [
			player_state.kingdom_id,
			player_state.victory_points,
			", ".join(relics) if not relics.is_empty() else "none",
			int(player_state.setup_assets.get("inventory_reserve_fortress_seals", 0)),
		],
		"Banners: %s" % (", ".join(banner_ids) if not banner_ids.is_empty() else "none"),
		resource_line,
		hand_line,
		grimoire_line,
		draw_line,
		"Fortresses: %s" % " || ".join(fortress_lines),
		private_piles,
	])

func _build_private_pile_summary(match_state: MatchState, player_id: String, visible: bool) -> String:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var inventory_ids := _cards_for_owner_zones(match_state, player_id, ["inventory"])
	var pact_ids := _cards_for_owner_zones(match_state, player_id, ["kingdom_pact", "pact"])
	var cemetery_ids := _cards_for_owner_zones(match_state, player_id, ["cemetery"])
	var dungeon_creatures := _creatures_for_location(player_state, "dungeon")
	var reserve_creatures := _creatures_for_location(player_state, "reserve")
	return "\n".join([
		"Inventory: %s" % _format_card_list(match_state, inventory_ids, visible),
		"Dungeon: %s" % _format_creature_list(match_state, dungeon_creatures, visible, false),
		"Cemetery: %s" % _format_card_list(match_state, cemetery_ids, visible),
		"Kingdom Pact: %s" % _format_card_list(match_state, pact_ids, visible),
		"Creature Reserve: %s" % _format_creature_list(match_state, reserve_creatures, visible, false),
	])

func _refresh_selection_panel(match_state: MatchState) -> void:
	_selection_label.text = _build_selection_text(match_state)

func _build_selection_text(match_state: MatchState) -> String:
	var lines: Array[String] = []
	if _inspected_vertex_id == "" and _inspected_edge_id == "":
		lines.append("Click a fortress, building, route edge, or setup vertex to inspect it.")
	else:
		if _inspected_vertex_id != "":
			lines.append("Vertex: %s" % _inspected_vertex_id)
			var structure_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, _inspected_vertex_id)
			if not structure_ref.is_empty():
				var kind := String(structure_ref.get("kind", ""))
				var owner_player_id := String(structure_ref.get("owner_player_id", ""))
				lines.append("Structure: %s owned by %s" % [kind, owner_player_id])
				if kind == "fortress":
					var fortress: FortressState = structure_ref.get("data")
					lines.append("Fortress type: %s | defense %d" % [fortress.fortress_type, fortress.defense_value])
					if owner_player_id == _viewer_player_id:
						lines.append("Production choices: %s" % JSON.stringify(fortress.production_choice_by_tile_id))
						lines.append("Occupants: %s" % _build_fortress_occupancy_text(match_state, owner_player_id, fortress.fortress_id, true))
					else:
						lines.append("Enemy fortress reveal: %s" % _build_fortress_occupancy_text(match_state, owner_player_id, fortress.fortress_id, true, true))
						lines.append("Attached hidden cards remain concealed.")
				elif kind == "building":
					var building: BuildingState = structure_ref.get("data")
					lines.append("Building type: %s | toll %d" % [building.building_type, building.stored_toll_ou])
			else:
				lines.append("No structure occupies this vertex.")
		if _inspected_edge_id != "":
			lines.append("Edge: %s" % _inspected_edge_id)
			var edge_ref := DomainRulesHelper.get_structure_reference_at_edge(match_state, _inspected_edge_id)
			if not edge_ref.is_empty():
				lines.append("Edge structure: %s owned by %s" % [
					String(edge_ref.get("type", "")),
					String(edge_ref.get("owner_player_id", "")),
				])
	var preview := _build_pending_action_preview(match_state)
	if not preview.is_empty():
		lines.append("")
		lines.append("Cost preview: %s" % JSON.stringify(preview.get("total_cost", {})))
		var payable := DomainRulesHelper.can_pay_cost(match_state.get_player_state(match_state.turn_state.active_player_id), Dictionary(preview.get("total_cost", {})))
		lines.append("Payable: %s" % ("yes" if payable else "no"))
		if bool(preview.get("permission_required", false)):
			lines.append("Bridge permissions: %s" % ", ".join(Array(preview.get("permission_owner_ids", []))))
		if int(preview.get("largest_siege_size", 0)) > 0:
			lines.append("Suppression preview: %d enclosed terrains." % int(preview.get("largest_siege_size", 0)))
		if not Array(preview.get("captured_structure_ids", [])).is_empty():
			lines.append("Takeover preview: %s" % ", ".join(Array(preview.get("captured_structure_ids", []))))
	return "\n".join(lines)

func _refresh_common_areas(match_state: MatchState) -> void:
	var reveal_lines := _build_recent_public_reveal_lines(match_state)
	_common_areas_label.text = "\n".join([
		"Standard draw pile: %d" % Array(match_state.common_decks.get("standard_draw_pile", [])).size(),
		"Common cemetery: %s" % _format_card_list(match_state, Array(match_state.common_decks.get("common_cemetery", [])), true),
		"Removed from game: %d" % match_state.removed_from_game_card_ids.size(),
		"Turn order: %s" % ", ".join(match_state.stage_state.stage_turn_order),
		"Public movement reveals:",
		"\n".join(reveal_lines) if not reveal_lines.is_empty() else "none",
	])

func _build_recent_public_reveal_lines(match_state: MatchState) -> Array[String]:
	var lines: Array[String] = []
	var log_size := match_state.action_log.size()
	for index in range(max(0, log_size - 8), log_size):
		var log_entry: ActionLogEntry = match_state.action_log[index]
		for detail_line in log_entry.detail_lines:
			if detail_line.begins_with("Card move:"):
				lines.append(detail_line)
	if lines.is_empty() and log_size > 0:
		var latest: ActionLogEntry = match_state.action_log.back()
		lines.append(latest.summary)
	return lines

func _refresh_action_panel(match_state: MatchState) -> void:
	for child in _action_panel.get_children():
		child.queue_free()
	if match_state == null:
		return
	if _pass_overlay_visible:
		_action_panel.add_child(_build_note("Waiting for pass-device confirmation."))
		return
	if match_state.combat_state.active:
		_refresh_combat_actions(match_state)
		return
	if not match_state.turn_state.pending_permission_request.is_empty():
		_refresh_permission_actions(match_state)
		return
	match match_state.setup_state.phase:
		"roll_order":
			_action_panel.add_child(_build_button("Resolve Setup Roll", _on_initial_roll_pressed))
		"place_camp", "place_tower":
			_refresh_setup_placement_actions(match_state)
		"choose_relic":
			_refresh_relic_choice_actions(match_state)
		"assign_relic_fortress":
			_refresh_relic_assignment_actions(match_state)
		_:
			_refresh_main_turn_actions(match_state)
	_add_reveal_override_actions(match_state)

func _refresh_setup_placement_actions(match_state: MatchState) -> void:
	_action_panel.add_child(_build_note("Legal setup vertices are highlighted. Click one to configure its production choices."))
	if _pending_setup_vertex_id == "":
		return
	_action_panel.add_child(_build_note("Pending %s at %s." % [match_state.setup_state.phase, _pending_setup_vertex_id]))
	for tile in _get_pending_setup_multi_option_tiles():
		var options := MatchRulesHelper.get_resource_options_for_tile(match_state.content_catalog, tile)
		var selected := String(_pending_setup_choices.get(tile.tile_id, ""))
		_action_panel.add_child(_build_note("%s options: %s | selected %s" % [tile.tile_id, ", ".join(options), selected]))
		for resource_id in options:
			_action_panel.add_child(_build_button("%s -> %s" % [tile.tile_id, resource_id], Callable(self, "_on_choose_pending_production").bind(tile.tile_id, resource_id)))
	if _has_all_pending_setup_choices():
		_action_panel.add_child(_build_button("Confirm Placement", _confirm_pending_setup_fortress))
	_action_panel.add_child(_build_button("Cancel Placement", _cancel_pending_setup_fortress))

func _refresh_relic_choice_actions(match_state: MatchState) -> void:
	if _viewer_player_id != match_state.setup_state.active_player_id:
		_action_panel.add_child(_build_note("Reveal the active player's seat before choosing a relic."))
		return
	for relic_id in _get_available_relic_ids():
		_action_panel.add_child(_build_button("Choose %s" % relic_id, Callable(self, "_on_choose_relic_pressed").bind(relic_id)))

func _refresh_relic_assignment_actions(match_state: MatchState) -> void:
	if _viewer_player_id != match_state.setup_state.active_player_id:
		_action_panel.add_child(_build_note("Reveal the active player's seat before assigning the relic fortress."))
		return
	var player_state: PlayerState = match_state.get_player_state(match_state.setup_state.active_player_id)
	for fortress_id in player_state.fortresses.keys():
		_action_panel.add_child(_build_button("Relic -> %s" % fortress_id, Callable(self, "_on_assign_relic_fortress_pressed").bind(fortress_id)))

func _refresh_main_turn_actions(match_state: MatchState) -> void:
	var active_player_id: String = match_state.turn_state.active_player_id
	if _viewer_player_id != active_player_id:
		_action_panel.add_child(_build_note("Reveal the active player's seat to act."))
		return
	match match_state.turn_state.turn_phase:
		"initial_roll":
			_action_panel.add_child(_build_button("Resolve Turn Roll", _on_turn_initial_roll_pressed))
		"standard_draw":
			_action_panel.add_child(_build_button("Standard Draw", _on_draw_pressed))
		"strategy", "mandatory_use", "end_turn_ready":
			_action_panel.add_child(_build_note("Click one of your own fortresses or buildings to open contextual board actions from that source."))
			_add_contextual_board_actions(match_state)
			if match_state.turn_state.turn_phase == "strategy":
				_action_panel.add_child(_build_button("Collect Guard Post Tolls", _on_collect_guard_post_tolls_pressed))
			var player_state: PlayerState = match_state.get_player_state(active_player_id)
			for card_instance_id in player_state.deck_state.hand_card_ids:
				var card_name := _card_name_for_id(match_state, card_instance_id)
				_action_panel.add_child(_build_button("Use %s" % card_name, Callable(self, "_on_use_card_pressed").bind(card_instance_id)))
			if _pending_action_mode != "":
				if _board_action_ready():
					var preview := _build_pending_action_preview(match_state)
					var payable := true
					if not preview.is_empty():
						payable = DomainRulesHelper.can_pay_cost(match_state.get_player_state(active_player_id), Dictionary(preview.get("total_cost", {})))
					if payable:
						_action_panel.add_child(_build_button("Confirm Board Action", _on_confirm_board_action_pressed))
					else:
						_action_panel.add_child(_build_note("Board action is selected but not currently payable."))
				_action_panel.add_child(_build_button("Cancel Board Action", _on_cancel_board_action_pressed))
			if not match_state.turn_state.timer_state.expired:
				_action_panel.add_child(_build_button("Expire Turn Timer", _on_expire_turn_timer_pressed))
			if match_state.turn_state.mandatory_cards_used_this_turn == 2 and player_state.deck_state.hand_card_ids.size() == match_state.turn_state.hand_size_target_at_turn_end:
				_action_panel.add_child(_build_button("End Turn", _on_end_turn_pressed))
		"game_over":
			_action_panel.add_child(_build_note("Game over."))

func _add_contextual_board_actions(match_state: MatchState) -> void:
	if _inspected_vertex_id == "":
		return
	var structure_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, _inspected_vertex_id)
	if structure_ref.is_empty():
		return
	if String(structure_ref.get("owner_player_id", "")) != match_state.turn_state.active_player_id:
		return
	_action_panel.add_child(_build_note("Source selected: %s" % _inspected_vertex_id))
	_action_panel.add_child(_build_button("Wall from Here", Callable(self, "_begin_context_action").bind("build_wall", "wall")))
	_action_panel.add_child(_build_button("Bridge from Here", Callable(self, "_begin_context_action").bind("build_bridge", "bridge")))
	_action_panel.add_child(_build_button("Guard Post from Here", Callable(self, "_begin_context_action").bind("build_guard_post", "guard_post")))
	_action_panel.add_child(_build_button("Camp from Here", Callable(self, "_begin_context_action").bind("build_camp", "camp")))
	_action_panel.add_child(_build_button("Tower Upgrade from Here", Callable(self, "_begin_context_action").bind("upgrade_tower", "tower")))
	_action_panel.add_child(_build_button("Castle Upgrade from Here", Callable(self, "_begin_context_action").bind("upgrade_castle", "castle")))
	_action_panel.add_child(_build_button("Expedition from Here", Callable(self, "_begin_context_action").bind("expedition", "")))
	_action_panel.add_child(_build_button("Explore Ruin from Here", Callable(self, "_begin_context_action").bind("explore", "")))
	_action_panel.add_child(_build_button("Conquest from Here", Callable(self, "_begin_context_action").bind("conquest", "")))

func _add_reveal_override_actions(match_state: MatchState) -> void:
	var sensitive_player_id := _get_sensitive_player_id()
	if sensitive_player_id == "" or _viewer_player_id != sensitive_player_id:
		return
	var active_player_id: String = sensitive_player_id
	_action_panel.add_child(_build_note("Reveal effects may temporarily expose an opponent's private pile or grimoire when the rules require it."))
	for player_id in match_state.get_player_ids():
		if player_id == active_player_id:
			continue
		_action_panel.add_child(_build_button("Reveal %s Private Piles" % player_id.capitalize(), Callable(self, "_set_reveal_override").bind(player_id, "private_piles", true)))
		_action_panel.add_child(_build_button("Reveal %s Grimoire" % player_id.capitalize(), Callable(self, "_set_reveal_override").bind(player_id, "grimoire", true)))
	_action_panel.add_child(_build_button("Clear Reveal Effects", _clear_reveal_overrides))

func _set_reveal_override(player_id: String, key: String, value: bool) -> void:
	var override := Dictionary(_reveal_overrides.get(player_id, {}))
	override[key] = value
	_reveal_overrides[player_id] = override
	_refresh()

func _clear_reveal_overrides() -> void:
	_reveal_overrides.clear()
	_refresh()

func _refresh_permission_actions(match_state: MatchState) -> void:
	var pending: Dictionary = match_state.turn_state.pending_permission_request
	var owner_ids: Array = Array(pending.get("bridge_owner_ids", []))
	var decisions := Dictionary(pending.get("decision_by_owner", {}))
	var next_owner_id := ""
	for owner_id in owner_ids:
		if not decisions.has(owner_id):
			next_owner_id = String(owner_id)
			break
	_action_panel.add_child(_build_note("Bridge passage permission is pending for route %s." % " -> ".join(Array(pending.get("route_vertex_ids", [])))))
	_action_panel.add_child(_build_note("Awaiting response from %s." % next_owner_id))
	_action_panel.add_child(_build_button("%s Accepts" % next_owner_id, Callable(self, "_on_bridge_permission_response").bind(next_owner_id, true)))
	_action_panel.add_child(_build_button("%s Refuses" % next_owner_id, Callable(self, "_on_bridge_permission_response").bind(next_owner_id, false)))

func _refresh_history_panel(match_state: MatchState) -> void:
	var lines: PackedStringArray = []
	for log_entry in match_state.action_log:
		lines.append("#%d | S%s R%s T%s | %s | %s" % [
			log_entry.sequence_id,
			log_entry.stage_name,
			log_entry.round_number,
			log_entry.turn_number,
			log_entry.action_type,
			log_entry.summary,
		])
		for detail_line in log_entry.detail_lines:
			lines.append("  %s" % detail_line)
	_history_panel.text = "\n".join(lines)

func _refresh_combat_panel(match_state: MatchState) -> void:
	if not match_state.combat_state.active:
		_combat_panel.text = "No combat is active."
		return
	_combat_panel.text = _build_combat_context_text(match_state)

func _build_button(label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(callback)
	return button

func _build_note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _on_board_vertex_selected(vertex_id: String) -> void:
	var match_state := _controller.get_match_state()
	if match_state == null:
		return
	_inspected_vertex_id = vertex_id
	_inspected_edge_id = ""
	match match_state.setup_state.phase:
		"place_camp", "place_tower":
			_pending_setup_vertex_id = vertex_id
			_pending_setup_choices.clear()
			if _get_pending_setup_multi_option_tiles().is_empty():
				_confirm_pending_setup_fortress()
			else:
				_refresh()
		_:
			_handle_strategy_vertex_click(match_state, vertex_id)

func _on_board_edge_selected(edge_id: String) -> void:
	var match_state := _controller.get_match_state()
	if match_state == null:
		return
	_inspected_edge_id = edge_id
	_inspected_vertex_id = ""
	_handle_strategy_edge_click(match_state, edge_id)

func _begin_context_action(mode: String, structure_type: String) -> void:
	_set_board_action_mode(mode, structure_type)
	if _inspected_vertex_id != "":
		_selected_source_vertex_id = _inspected_vertex_id
		_pending_route_vertex_ids = [_inspected_vertex_id]
	_refresh()

func _on_initial_roll_pressed() -> void:
	_set_result(_controller.apply_action(ActionTypes.INITIAL_ROLL))

func _on_turn_initial_roll_pressed() -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.TURN_INITIAL_ROLL, active_player_id))

func _set_board_action_mode(mode: String, structure_type: String) -> void:
	_reset_board_action_state()
	_pending_action_mode = mode
	_pending_structure_type = structure_type
	_refresh()

func _on_choose_relic_pressed(relic_id: String) -> void:
	var active_player_id: String = _controller.get_match_state().setup_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.CHOOSE_INITIAL_RELIC, active_player_id, {"relic_id": relic_id}))

func _on_assign_relic_fortress_pressed(fortress_id: String) -> void:
	var active_player_id: String = _controller.get_match_state().setup_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.ASSIGN_INITIAL_RELIC_FORTRESS, active_player_id, {"fortress_id": fortress_id}))

func _on_draw_pressed() -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.STANDARD_DRAW, active_player_id))

func _on_use_card_pressed(card_instance_id: String) -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.MANDATORY_CARD_USE, active_player_id, {"card_instance_id": card_instance_id}))

func _on_expire_turn_timer_pressed() -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.EXPIRE_TURN_TIMER, active_player_id))

func _on_end_turn_pressed() -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.END_TURN, active_player_id))

func _on_collect_guard_post_tolls_pressed() -> void:
	var active_player_id: String = _controller.get_match_state().turn_state.active_player_id
	_set_result(_controller.apply_action(ActionTypes.COLLECT_GUARD_POST_TOLLS, active_player_id))

func _on_confirm_board_action_pressed() -> void:
	var match_state := _controller.get_match_state()
	var active_player_id: String = match_state.turn_state.active_player_id
	var payload := {
		"source_vertex_id": _selected_source_vertex_id,
		"route_vertex_ids": _pending_route_vertex_ids.duplicate() if _pending_route_vertex_ids.size() > 1 else [],
	}
	var action_type := ActionTypes.EXPEDITION
	match _pending_action_mode:
		"build_wall", "build_bridge":
			action_type = ActionTypes.BUILD_STRUCTURE
			payload["structure_type"] = _pending_structure_type
			payload["target_edge_id"] = _selected_target_edge_id
		"build_guard_post", "build_camp":
			action_type = ActionTypes.BUILD_STRUCTURE
			payload["structure_type"] = _pending_structure_type
			payload["target_vertex_id"] = _selected_target_vertex_id
			if _pending_structure_type == "camp":
				payload["production_choices"] = _build_default_runtime_production_choices(match_state, _selected_target_vertex_id)
		"upgrade_tower", "upgrade_castle":
			action_type = ActionTypes.UPGRADE_STRUCTURE
			payload["structure_type"] = _pending_structure_type
			payload["target_vertex_id"] = _selected_target_vertex_id
		"expedition":
			action_type = ActionTypes.EXPEDITION
		"explore":
			action_type = ActionTypes.EXPLORATORY_CAMPAIGN
			payload["target_vertex_id"] = _selected_target_vertex_id
		"conquest":
			action_type = ActionTypes.CONQUEST_CAMPAIGN
			payload["target_vertex_id"] = _selected_target_vertex_id
	var response := _controller.apply_action(action_type, active_player_id, payload)
	_reset_board_action_state()
	_set_result(response)

func _on_cancel_board_action_pressed() -> void:
	_reset_board_action_state()
	_refresh()

func _on_bridge_permission_response(owner_id: String, accepted: bool) -> void:
	_set_result(_controller.apply_action(ActionTypes.RESPOND_BRIDGE_PERMISSION, owner_id, {"accepted": accepted}))

func _on_choose_pending_production(tile_id: String, resource_id: String) -> void:
	_pending_setup_choices[tile_id] = resource_id
	_refresh()

func _confirm_pending_setup_fortress() -> void:
	var match_state := _controller.get_match_state()
	var active_setup_player_id: String = match_state.setup_state.active_player_id
	var payload := {
		"vertex_id": _pending_setup_vertex_id,
		"production_choices": _pending_setup_choices.duplicate(true),
	}
	var action_type := ActionTypes.PLACE_SETUP_CAMP if match_state.setup_state.phase == "place_camp" else ActionTypes.PLACE_SETUP_TOWER
	_pending_setup_vertex_id = ""
	_pending_setup_choices.clear()
	_set_result(_controller.apply_action(action_type, active_setup_player_id, payload))

func _cancel_pending_setup_fortress() -> void:
	_pending_setup_vertex_id = ""
	_pending_setup_choices.clear()
	_refresh()

func _reset_board_action_state() -> void:
	_pending_action_mode = ""
	_pending_structure_type = ""
	_selected_source_vertex_id = ""
	_selected_target_vertex_id = ""
	_selected_target_edge_id = ""
	_pending_route_vertex_ids.clear()

func _handle_strategy_vertex_click(match_state: MatchState, vertex_id: String) -> void:
	if _pending_action_mode == "":
		_refresh()
		return
	if _selected_source_vertex_id == "":
		var source_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, vertex_id)
		if source_ref.is_empty() or String(source_ref.get("owner_player_id", "")) != match_state.turn_state.active_player_id:
			return
		_selected_source_vertex_id = vertex_id
		_pending_route_vertex_ids = [vertex_id]
		_refresh()
		return
	if _pending_route_vertex_ids.is_empty():
		_pending_route_vertex_ids = [_selected_source_vertex_id]
	var last_vertex_id := _pending_route_vertex_ids[_pending_route_vertex_ids.size() - 1]
	if vertex_id == last_vertex_id:
		_selected_target_vertex_id = vertex_id
		_refresh()
		return
	var step_edge_id := DomainRulesHelper.get_edge_between_vertices(match_state.board_state, last_vertex_id, vertex_id)
	if step_edge_id != "":
		_pending_route_vertex_ids.append(vertex_id)
		_selected_target_vertex_id = vertex_id
		_refresh()
		return
	if _pending_route_vertex_ids.size() > 1 and vertex_id == _pending_route_vertex_ids[_pending_route_vertex_ids.size() - 2]:
		_pending_route_vertex_ids.pop_back()
		_selected_target_vertex_id = _pending_route_vertex_ids[_pending_route_vertex_ids.size() - 1]
		_refresh()

func _handle_strategy_edge_click(match_state: MatchState, edge_id: String) -> void:
	if _pending_action_mode == "" or _selected_source_vertex_id == "":
		_refresh()
		return
	if not ["build_wall", "build_bridge"].has(_pending_action_mode):
		return
	var edge: EdgeState = match_state.board_state.get_edge(edge_id)
	if edge == null:
		return
	var last_vertex_id := _pending_route_vertex_ids[_pending_route_vertex_ids.size() - 1] if not _pending_route_vertex_ids.is_empty() else _selected_source_vertex_id
	if edge.get_vertex_ids().has(last_vertex_id):
		_selected_target_edge_id = edge_id
		_refresh()

func _build_board_context(match_state: MatchState) -> Dictionary:
	if match_state.setup_state.phase in ["place_camp", "place_tower"]:
		return {"valid_vertex_ids": SetupRulesHelper.get_valid_setup_vertices(match_state, match_state.setup_state.active_player_id)}
	var context := {
		"valid_vertex_ids": [],
		"valid_edge_ids": [],
		"route_vertex_ids": _pending_route_vertex_ids.duplicate(),
		"route_edge_ids": _get_pending_route_edge_ids(match_state),
		"preview_edge_ids": [],
		"preview_vertex_ids": [],
	}
	if _pending_action_mode == "":
		if not match_state.turn_state.pending_permission_request.is_empty():
			context["route_vertex_ids"] = Array(match_state.turn_state.pending_permission_request.get("route_vertex_ids", [])).duplicate()
			context["route_edge_ids"] = Array(match_state.turn_state.pending_permission_request.get("route_edge_ids", [])).duplicate()
		elif _inspected_vertex_id != "":
			context["preview_vertex_ids"] = [_inspected_vertex_id]
		elif _inspected_edge_id != "":
			context["preview_edge_ids"] = [_inspected_edge_id]
		return context
	var active_player_id: String = match_state.turn_state.active_player_id
	if _selected_source_vertex_id == "":
		context["valid_vertex_ids"] = DomainRulesHelper.get_owned_source_vertex_ids(match_state, active_player_id)
		return context
	var current_vertex_id := _pending_route_vertex_ids[_pending_route_vertex_ids.size() - 1] if not _pending_route_vertex_ids.is_empty() else _selected_source_vertex_id
	var neighbor_vertices: Array[String] = []
	for neighbor_id in BoardGraphUtilities.get_adjacent_vertex_ids(match_state.board_state, current_vertex_id):
		var candidate_route := _pending_route_vertex_ids.duplicate()
		if candidate_route.is_empty():
			candidate_route = [_selected_source_vertex_id]
		candidate_route.append(neighbor_id)
		var candidate_analysis := DomainRulesHelper.analyze_route(match_state, active_player_id, _selected_source_vertex_id, candidate_route)
		if bool(candidate_analysis.get("ok", false)):
			neighbor_vertices.append(neighbor_id)
	context["valid_vertex_ids"] = neighbor_vertices
	if ["build_wall", "build_bridge"].has(_pending_action_mode):
		var valid_edge_ids: Array[String] = []
		for edge_id in match_state.board_state.get_vertex(current_vertex_id).adjacent_edge_ids:
			var edge: EdgeState = match_state.board_state.get_edge(edge_id)
			if edge.occupant_building_id != "":
				continue
			if _pending_structure_type == "bridge" and not DomainRulesHelper.is_water_water_edge(match_state, edge_id):
				continue
			if _pending_structure_type == "wall" and DomainRulesHelper.is_water_water_edge(match_state, edge_id):
				continue
			valid_edge_ids.append(edge_id)
		context["valid_edge_ids"] = valid_edge_ids
		if _selected_target_edge_id != "":
			context["preview_edge_ids"] = [_selected_target_edge_id]
			context["preview_vertex_ids"] = match_state.board_state.get_edge(_selected_target_edge_id).get_vertex_ids()
	else:
		context["preview_vertex_ids"] = [_selected_target_vertex_id] if _selected_target_vertex_id != "" else [current_vertex_id]
	return context

func _get_pending_route_edge_ids(match_state: MatchState) -> Array[String]:
	var edge_ids: Array[String] = []
	for index in range(max(0, _pending_route_vertex_ids.size() - 1)):
		var edge_id := DomainRulesHelper.get_edge_between_vertices(match_state.board_state, _pending_route_vertex_ids[index], _pending_route_vertex_ids[index + 1])
		if edge_id != "":
			edge_ids.append(edge_id)
	return edge_ids

func _build_pending_action_preview(match_state: MatchState) -> Dictionary:
	if _pending_action_mode == "" or _selected_source_vertex_id == "":
		return {}
	var structure_type := _pending_structure_type
	var route_analysis := {}
	if _pending_route_vertex_ids.size() > 1:
		route_analysis = DomainRulesHelper.analyze_route(match_state, match_state.turn_state.active_player_id, _selected_source_vertex_id, _pending_route_vertex_ids)
	if _pending_action_mode == "expedition":
		if route_analysis.is_empty() or not bool(route_analysis.get("ok", false)):
			return {}
		return {
			"total_cost": route_analysis.get("costs", {}),
			"permission_required": route_analysis.get("permission_required", false),
			"permission_owner_ids": route_analysis.get("permission_owner_ids", []),
		}
	if _pending_action_mode in ["explore", "conquest"]:
		if not route_analysis.is_empty() and bool(route_analysis.get("ok", false)):
			return {
				"total_cost": route_analysis.get("costs", {}),
				"permission_required": route_analysis.get("permission_required", false),
				"permission_owner_ids": route_analysis.get("permission_owner_ids", []),
			}
		return {"total_cost": {}}
	if structure_type == "":
		return {}
	var total_cost := DomainRulesHelper.get_structure_cost(structure_type)
	if not route_analysis.is_empty() and bool(route_analysis.get("ok", false)):
		total_cost = DomainRulesHelper.add_costs(total_cost, Dictionary(route_analysis.get("costs", {})))
	var preview := {
		"total_cost": total_cost,
		"permission_required": route_analysis.get("permission_required", false) if not route_analysis.is_empty() else false,
		"permission_owner_ids": route_analysis.get("permission_owner_ids", []) if not route_analysis.is_empty() else [],
	}
	if _selected_target_edge_id != "" and ["wall", "bridge"].has(structure_type):
		var suppression := DomainRulesHelper.preview_suppression_for_edge(match_state, match_state.turn_state.active_player_id, _selected_target_edge_id)
		preview["largest_siege_size"] = suppression.get("largest_siege_size", 0)
		preview["captured_structure_ids"] = suppression.get("captured_structure_ids", [])
	return preview

func _board_action_ready() -> bool:
	match _pending_action_mode:
		"build_wall", "build_bridge":
			return _selected_source_vertex_id != "" and _selected_target_edge_id != ""
		"build_guard_post", "build_camp", "upgrade_tower", "upgrade_castle":
			return _selected_source_vertex_id != "" and _selected_target_vertex_id != ""
		"expedition":
			return _selected_source_vertex_id != "" and _pending_route_vertex_ids.size() > 1
		"explore", "conquest":
			return _selected_source_vertex_id != "" and _selected_target_vertex_id != ""
		_:
			return false

func _get_sensitive_player_id() -> String:
	var match_state := _controller.get_match_state()
	if match_state == null:
		return ""
	if match_state.combat_state.active:
		return match_state.combat_state.current_prompt_player_id
	if not match_state.turn_state.pending_permission_request.is_empty():
		var decisions := Dictionary(match_state.turn_state.pending_permission_request.get("decision_by_owner", {}))
		for owner_id in Array(match_state.turn_state.pending_permission_request.get("bridge_owner_ids", [])):
			if not decisions.has(owner_id):
				return String(owner_id)
	if match_state.stage_state.stage_name == "setup" and match_state.setup_state.phase in ["choose_relic", "assign_relic_fortress", "place_camp", "place_tower"]:
		return match_state.setup_state.active_player_id
	if match_state.stage_state.stage_name != "setup":
		return match_state.turn_state.active_player_id
	return ""

func _get_available_relic_ids() -> Array[String]:
	var match_state := _controller.get_match_state()
	var taken: Dictionary = {}
	for player_id in match_state.setup_state.selected_relic_by_player.keys():
		taken[String(match_state.setup_state.selected_relic_by_player[player_id])] = true
	var relic_ids: Array[String] = []
	for relic_id in match_state.content_catalog.setup_relic_ids:
		if not taken.has(relic_id):
			relic_ids.append(relic_id)
	return relic_ids

func _get_pending_setup_multi_option_tiles() -> Array[TileState]:
	var match_state := _controller.get_match_state()
	var pending_tiles: Array[TileState] = []
	if _pending_setup_vertex_id == "":
		return pending_tiles
	var pending_fortress := FortressState.new()
	pending_fortress.vertex_id = _pending_setup_vertex_id
	for tile in MatchRulesHelper.get_adjacent_tiles_for_fortress(match_state, pending_fortress):
		if MatchRulesHelper.get_resource_options_for_tile(match_state.content_catalog, tile).size() > 1:
			pending_tiles.append(tile)
	return pending_tiles

func _build_default_runtime_production_choices(match_state: MatchState, vertex_id: String) -> Dictionary:
	var fortress := FortressState.new()
	fortress.vertex_id = vertex_id
	MatchRulesHelper.configure_default_production_choices(match_state, fortress)
	return fortress.production_choice_by_tile_id.duplicate(true)

func _has_all_pending_setup_choices() -> bool:
	for tile in _get_pending_setup_multi_option_tiles():
		if String(_pending_setup_choices.get(tile.tile_id, "")) == "":
			return false
	return true

func _card_name_for_id(match_state: MatchState, card_instance_id: String) -> String:
	var card_state: CardState = match_state.card_states.get(card_instance_id)
	if card_state == null:
		return card_instance_id
	var catalog := _controller.get_card_catalog()
	var definition := catalog.get_definition(card_state.definition_id)
	return "%s L%d [%s]" % [String(definition.get("name", card_state.definition_id)), card_state.stage_level, card_instance_id]

func _card_names_for_ids(match_state: MatchState, card_ids: Array[String]) -> Array[String]:
	var names: Array[String] = []
	for card_instance_id in card_ids:
		names.append(_card_name_for_id(match_state, card_instance_id))
	return names

func _format_card_fan(match_state: MatchState, card_ids: Array[String], visible: bool) -> String:
	if card_ids.is_empty():
		return "empty"
	if visible:
		return " | ".join(_card_names_for_ids(match_state, card_ids))
	var backs: Array[String] = []
	for _card_id in card_ids:
		backs.append("[card back]")
	return "%s (%d)" % [" ".join(backs), card_ids.size()]

func _format_card_list(match_state: MatchState, card_ids: Array, visible: bool) -> String:
	var ids: Array[String] = []
	for card_id in card_ids:
		ids.append(String(card_id))
	if ids.is_empty():
		return "empty"
	if visible:
		return ", ".join(_card_names_for_ids(match_state, ids))
	return "%d hidden cards" % ids.size()

func _format_creature_list(match_state: MatchState, creature_ids: Array[String], visible: bool, include_artifacts: bool) -> String:
	if creature_ids.is_empty():
		return "empty"
	if not visible:
		return "%d hidden creatures" % creature_ids.size()
	var names: Array[String] = []
	var owner_player_id := ""
	if not creature_ids.is_empty():
		var card_state: CardState = match_state.card_states.get(creature_ids[0])
		if card_state != null:
			owner_player_id = card_state.owner_player_id
	var owner_state: PlayerState = match_state.get_player_state(owner_player_id)
	for creature_id in creature_ids:
		var line := _card_name_for_id(match_state, creature_id)
		if include_artifacts and owner_state != null:
			var record := Dictionary(owner_state.creature_records.get(creature_id, {}))
			var artifact_names := _card_names_for_ids(match_state, Array(record.get("equipped_artifact_ids", [])))
			if not artifact_names.is_empty():
				line += " + [" + ", ".join(artifact_names) + "]"
		names.append(line)
	return ", ".join(names)

func _cards_for_owner_zones(match_state: MatchState, player_id: String, zones: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	for card_instance_id in match_state.card_states.keys():
		var card_state: CardState = match_state.card_states[card_instance_id]
		if card_state.owner_player_id != player_id:
			continue
		if zones.has(String(card_state.zone)):
			ids.append(String(card_instance_id))
	ids.sort()
	return ids

func _creatures_for_location(player_state: PlayerState, location_kind: String, location_id: String = "") -> Array[String]:
	var ids: Array[String] = []
	for creature_id in player_state.creature_records.keys():
		var record := Dictionary(player_state.creature_records[creature_id])
		if String(record.get("location_kind", "")) != location_kind:
			continue
		if location_id != "" and String(record.get("location_id", "")) != location_id:
			continue
		ids.append(String(creature_id))
	ids.sort()
	return ids

func _build_fortress_occupancy_text(match_state: MatchState, owner_player_id: String, fortress_id: String, include_artifacts: bool, enemy_peek: bool = false) -> String:
	var player_state: PlayerState = match_state.get_player_state(owner_player_id)
	var creature_ids := _creatures_for_location(player_state, "fortress", fortress_id)
	return _format_creature_list(match_state, creature_ids, true, include_artifacts and not enemy_peek)

func _build_prompt_text(match_state: MatchState) -> String:
	if match_state.stage_state.game_over:
		return "Match complete. Winners: %s." % ", ".join(match_state.stage_state.winner_player_ids)
	if match_state.combat_state.active:
		return _build_combat_prompt_text(match_state)
	if match_state.stage_state.stage_name == "setup":
		return match_state.setup_state.current_prompt
	if not match_state.turn_state.pending_permission_request.is_empty():
		return "A bridge-permission decision is pending. Listed bridge owners must accept or the route is cancelled."
	return "Board actions open from clicked structures. Valid targets and routes are highlighted before confirmation."

func _build_combat_prompt_text(match_state: MatchState) -> String:
	var combat := match_state.combat_state
	match combat.phase:
		"participation":
			return "Combat participation: %s chooses attackers or defenders now." % combat.current_prompt_player_id
		"bravery":
			return "Bravery conversion: %s assigns combat markers." % combat.current_prompt_player_id
		"betting_round_1", "betting_round_2":
			return "PVP betting round %d: %s may bet or pass." % [combat.betting_round, combat.current_prompt_player_id]
		"tie_prompt":
			return "Tie resolution: %s must choose among the tied outcomes." % combat.current_prompt_player_id
		"combat_round":
			return "Combat round %d: %s acts." % [combat.combat_round, combat.active_participant_id]
		"structure_attack":
			return "Structure attack: choose the attacking creature and resolve three attack rolls."
		"treasure_resolution":
			return "Sentinel spoils: resolve the treasure roll."
		_:
			return "Combat is active."

func _build_combat_context_text(match_state: MatchState) -> String:
	var combat := match_state.combat_state
	var lines: Array[String] = [
		"Combat mode: %s" % combat.mode,
		"Phase: %s" % combat.phase,
		"Prompted seat: %s" % combat.current_prompt_player_id,
		"Target: %s (%s)" % [combat.target_id, combat.target_kind],
		"Attackers: %s" % ", ".join(Array(combat.attacker_player_ids)),
		"Defenders: %s" % ", ".join(Array(combat.defender_player_ids)),
	]
	if not combat.turn_order.is_empty():
		lines.append("Turn order: %s" % ", ".join(Array(combat.turn_order)))
	if combat.active_participant_id != "":
		lines.append("Active participant: %s" % combat.active_participant_id)
	if not combat.bet_audit_log.is_empty():
		lines.append("Latest bet: %s" % combat.bet_audit_log.back())
	if not combat.pending_spoils.is_empty():
		lines.append("Pending spoils: %s" % JSON.stringify(combat.pending_spoils))
	if not combat.tie_break_state.is_empty():
		lines.append("Tie break: %s" % JSON.stringify(combat.tie_break_state))
	for side in ["attackers", "defenders"]:
		for participant_id in Array(combat.participants_by_side.get(side, [])):
			var participant := Dictionary(combat.participant_states.get(participant_id, {}))
			if participant.is_empty():
				continue
			lines.append("%s | %s | L %d/%d | D %d/%d | markers %s" % [
				side,
				String(participant.get("name", participant_id)),
				int(participant.get("life_current", 0)),
				CombatRulesHelper.get_total_life(participant),
				int(participant.get("defense_current", 0)),
				CombatRulesHelper.get_total_defense(participant),
				JSON.stringify(participant.get("markers", {})),
			])
	return "\n".join(lines)

func _refresh_combat_actions(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	match combat.phase:
		"participation":
			_refresh_combat_participation_actions(match_state)
		"bravery":
			_refresh_combat_bravery_actions(match_state)
		"betting_round_1", "betting_round_2":
			_refresh_combat_betting_actions(match_state)
		"tie_prompt":
			_refresh_combat_tie_actions(match_state)
		"combat_round":
			_refresh_combat_round_actions(match_state)
		"structure_attack":
			_refresh_structure_attack_actions(match_state)
		"treasure_resolution":
			_action_panel.add_child(_build_button("Resolve Treasure Roll", _on_treasure_roll_pressed))
		_:
			_action_panel.add_child(_build_note("Combat phase has no authored controls."))

func _refresh_combat_participation_actions(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	var player_id: String = combat.current_prompt_player_id
	var side := "defenders" if combat.defender_player_ids.has(player_id) else "attackers"
	var selection := Dictionary(Dictionary(combat.participation.get("selected_by_player", {})).get(player_id, {}))
	_action_panel.add_child(_build_note("%s is selecting %s. Reinforcement choices are represented here." % [player_id, side]))
	_action_panel.add_child(_build_note("Combatants: %s | Squires: %s" % [
		JSON.stringify(selection.get("combatants", [])),
		JSON.stringify(selection.get("squires", [])),
	]))
	for creature_id in CombatRulesHelper.available_creature_ids(match_state, player_id, side == "defenders"):
		var card_name := _card_name_for_id(match_state, creature_id)
		_action_panel.add_child(_build_button("Combatant: %s" % card_name, Callable(self, "_on_combat_select_participant").bind(side, creature_id, "combatant")))
		_action_panel.add_child(_build_button("Squire: %s" % card_name, Callable(self, "_on_combat_select_participant").bind(side, creature_id, "squire")))
		_action_panel.add_child(_build_button("Bench: %s" % card_name, Callable(self, "_on_combat_select_participant").bind(side, creature_id, "none")))
	_action_panel.add_child(_build_button("Confirm Participants", _on_combat_confirm_pressed))

func _refresh_combat_bravery_actions(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	var player_id: String = combat.current_prompt_player_id
	var remaining := Dictionary(combat.pending_context.get("bravery_remaining_by_participant", {}))
	_action_panel.add_child(_build_note("%s is converting bravery into markers." % player_id))
	for participant_id in combat.participant_states.keys():
		var participant := Dictionary(combat.participant_states[participant_id])
		if String(participant.get("owner_player_id", "")) != player_id:
			continue
		var pool := int(remaining.get(participant_id, 0))
		_action_panel.add_child(_build_note("%s bravery pool: %d" % [participant.get("name", participant_id), pool]))
		if pool <= 0:
			continue
		for marker_type in ["life", "cure", "defense", "attack", "agility", "intelligence", "vulnerability", "weakness", "bleeding"]:
			_action_panel.add_child(_build_button("%s -> %s" % [participant.get("name", participant_id), marker_type], Callable(self, "_on_combat_assign_bravery_marker").bind(participant_id, marker_type)))
	_action_panel.add_child(_build_button("Confirm Bravery", _on_combat_confirm_pressed))

func _refresh_combat_betting_actions(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	var player_id: String = combat.current_prompt_player_id
	var player_state: PlayerState = match_state.get_player_state(player_id)
	_action_panel.add_child(_build_note("%s may bet advanced resources." % player_id))
	for side in ["attackers", "defenders"]:
		for resource_id in CombatRulesHelper.ADVANCED_RESOURCE_VALUES.keys():
			if int(player_state.resource_state.amounts.get(resource_id, 0)) <= 0:
				continue
			_action_panel.add_child(_build_button("+1 %s on %s" % [resource_id, side], Callable(self, "_on_combat_place_bet").bind(side, resource_id, 1)))
	_action_panel.add_child(_build_button("Pass Betting", _on_combat_pass_betting_pressed))

func _refresh_combat_tie_actions(match_state: MatchState) -> void:
	var tie_state := Dictionary(match_state.combat_state.tie_break_state)
	_action_panel.add_child(_build_note("Tie-break decision required. Options: %s" % JSON.stringify(tie_state.get("candidate_ids", []))))
	for option_id in Array(tie_state.get("candidate_ids", [])):
		_action_panel.add_child(_build_button("Choose %s" % option_id, Callable(self, "_on_resolve_combat_tie").bind(String(option_id))))

func _refresh_combat_round_actions(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	if participant.is_empty():
		_action_panel.add_child(_build_note("No active participant."))
		return
	var enemies := _combat_targets_for_side(match_state, "defenders" if String(participant.get("side", "")) == "attackers" else "attackers")
	var allies := _combat_targets_for_side(match_state, String(participant.get("side", "")))
	_action_panel.add_child(_build_note("%s is acting." % participant.get("name", participant_id)))
	for target_id in enemies:
		var target := Dictionary(combat.participant_states.get(target_id, {}))
		var preview := CombatRulesHelper.preview_damage_range(participant, target, false)
		_action_panel.add_child(_build_button("Attack %s (%d-%d)" % [target.get("name", target_id), int(preview.get("min_damage", 0)), int(preview.get("max_damage", 0))], Callable(self, "_on_attack_roll_pressed").bind(target_id)))
	for virtue_id in CombatRulesHelper.get_kingdom_virtue_ids(match_state, combat.current_prompt_player_id):
		_action_panel.add_child(_build_button("Use Virtue %s" % virtue_id, Callable(self, "_on_combat_use_virtue").bind(virtue_id, participant_id)))
	for artifact_id in Array(participant.get("equipped_artifact_ids", [])):
		_action_panel.add_child(_build_button("Use Artifact %s" % artifact_id, Callable(self, "_on_combat_use_artifact").bind(artifact_id, participant_id)))
		for ally_id in allies:
			if ally_id == participant_id:
				continue
			_action_panel.add_child(_build_button("Transfer %s -> %s" % [artifact_id, ally_id], Callable(self, "_on_combat_transfer_artifact").bind(artifact_id, ally_id)))
	for magic_id in CombatRulesHelper.get_owned_combat_magic_ids(match_state, combat.current_prompt_player_id):
		_action_panel.add_child(_build_button("Cast %s" % magic_id, Callable(self, "_on_combat_activate_magic").bind(magic_id)))
	_action_panel.add_child(_build_button("Flee", _on_flee_pressed))
	_action_panel.add_child(_build_button("End Sub-turn", _on_combat_end_subturn_pressed))

func _refresh_structure_attack_actions(match_state: MatchState) -> void:
	_action_panel.add_child(_build_note("Choose one surviving attacker for the 3-roll structure assault."))
	for participant_id in _combat_targets_for_side(match_state, "attackers"):
		_action_panel.add_child(_build_button("Strike with %s" % participant_id, Callable(self, "_on_structure_attack_pressed").bind(participant_id)))

func _combat_targets_for_side(match_state: MatchState, side: String) -> Array[String]:
	var combat := match_state.combat_state
	var ids: Array[String] = []
	for participant_id in Array(combat.participants_by_side.get(side, [])):
		var participant := Dictionary(combat.participant_states.get(String(participant_id), {}))
		if participant.is_empty() or bool(participant.get("defeated", false)) or bool(participant.get("fled", false)):
			continue
		ids.append(String(participant_id))
	return ids

func _on_combat_select_participant(side: String, card_instance_id: String, role: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_SELECT_PARTICIPANT, player_id, {
		"side": side,
		"card_instance_id": card_instance_id,
		"role": role,
	}))

func _on_combat_confirm_pressed() -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_CONFIRM_SIDE, player_id))

func _on_combat_assign_bravery_marker(participant_id: String, marker_type: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_ASSIGN_BRAVERY_MARKER, player_id, {
		"participant_id": participant_id,
		"marker_type": marker_type,
	}))

func _on_combat_place_bet(side: String, resource_id: String, amount: int) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_PLACE_BET, player_id, {
		"side": side,
		"resource_id": resource_id,
		"amount": amount,
	}))

func _on_combat_pass_betting_pressed() -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_PASS_BETTING, player_id))

func _on_resolve_combat_tie(chosen_option_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.RESOLVE_COMBAT_TIE, player_id, {"chosen_option_id": chosen_option_id}))

func _on_attack_roll_pressed(target_participant_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.ATTACK_ROLL, player_id, {"target_participant_id": target_participant_id}))

func _on_structure_attack_pressed(attacker_participant_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.ATTACK_ROLL, player_id, {"attacker_participant_id": attacker_participant_id}))

func _on_combat_use_virtue(virtue_id: String, target_participant_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_USE_VIRTUE, player_id, {
		"virtue_id": virtue_id,
		"target_participant_id": target_participant_id,
	}))

func _on_combat_use_artifact(artifact_id: String, target_participant_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_USE_ARTIFACT, player_id, {
		"artifact_id": artifact_id,
		"target_participant_id": target_participant_id,
	}))

func _on_combat_transfer_artifact(artifact_id: String, target_participant_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_TRANSFER_ARTIFACT, player_id, {
		"artifact_id": artifact_id,
		"target_participant_id": target_participant_id,
	}))

func _on_combat_activate_magic(card_instance_id: String) -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_ACTIVATE_MAGIC, player_id, {"card_instance_id": card_instance_id}))

func _on_flee_pressed() -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.FLEE, player_id))

func _on_combat_end_subturn_pressed() -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.COMBAT_END_SUBTURN, player_id))

func _on_treasure_roll_pressed() -> void:
	var player_id: String = _controller.get_match_state().combat_state.current_prompt_player_id
	_set_result(_controller.apply_action(ActionTypes.TREASURE_ROLL, player_id))
