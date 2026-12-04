extends Control

# Resultado da partida: pontuacao, desempenho e ranking final da sala.
const ACCESS_SCENE_PATH := "res://scene/selecao_perfil.tscn"
const LOADING_SCENE_PATH := "res://scene/loading_screen.tscn"
const SCORE_ANIMATION_DURATION := 0.9
const HIGH_PERFORMANCE_THRESHOLD := 80
const MEDIUM_PERFORMANCE_THRESHOLD := 50

var columns: BoxContainer
var result_value: Label
var ranking_status: Label
var ranking_list: VBoxContainer
var botao_jogar_novamente: Button
var botao_menu_principal: Button
var actions: BoxContainer
var _final_score := 0
var _final_accuracy := 0


func _ready() -> void:
	SettingsManager.pause_tree_when_open = false
	SettingsManager.close_menu()
	AudioManager.play_menu_music()
	_final_score = GameState.score
	_final_accuracy = GameState.get_accuracy_percent()
	_build_ui()
	_update_responsive_layout()
	botao_jogar_novamente.grab_focus()
	if AccessibilityManager.is_reduced_motion():
		_update_score_value(float(_final_score))
	else:
		var tween := create_tween()
		tween.tween_method(_update_score_value, 0.0, float(_final_score), SCORE_ANIMATION_DURATION)
	_load_room_ranking()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and columns != null:
		_update_responsive_layout()


func _build_ui() -> void:
	ScreenKit.add_backdrop(self)
	var page := ScreenKit.scroll_page(self, 1040.0)
	move_child($BotaoConfiguracao, get_child_count() - 1)
	var stack := ScreenKit.vbox(UITheme.SPACE_L)
	page["column"].add_child(stack)

	columns = BoxContainer.new()
	columns.add_theme_constant_override("separation", UITheme.SPACE_L)
	stack.add_child(columns)

	# Cartao do resultado
	var result_card := ScreenKit.card(UITheme.SPACE_XL)
	result_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(result_card)
	var result_stack := ScreenKit.vbox(UITheme.SPACE_M)
	result_card.add_child(result_stack)
	var hero := ScreenKit.hbox(UITheme.SPACE_L)
	result_stack.add_child(hero)
	var character := TextureRect.new()
	var texture_path := GameState.get_selected_character_texture_path()
	if ResourceLoader.exists(texture_path):
		character.texture = load(texture_path)
	character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	character.custom_minimum_size = Vector2(88, 104)
	hero.add_child(character)
	var hero_text := ScreenKit.vbox(UITheme.SPACE_XS)
	hero_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(hero_text)
	var eyebrow := Label.new()
	eyebrow.text = "Jornada concluída" if GameState.victory else "Partida encerrada"
	UITheme.apply_eyebrow(eyebrow)
	hero_text.add_child(eyebrow)
	var title := Label.new()
	var display := GameState.player_name if not GameState.player_name.is_empty() else "Aluno"
	title.text = ("%s chegou ao topo!" % display) if GameState.victory else ("Até a próxima, %s!" % display)
	UITheme.apply_title(title, UITheme.TEXT_TITLE)
	hero_text.add_child(title)

	var score_row := ScreenKit.hbox(UITheme.SPACE_M)
	result_stack.add_child(score_row)
	var score_box := ScreenKit.vbox(0)
	score_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_row.add_child(score_box)
	var score_caption := Label.new()
	score_caption.text = "Pontuação final"
	UITheme.apply_subtitle(score_caption, UITheme.TEXT_BODY)
	score_box.add_child(score_caption)
	result_value = Label.new()
	UITheme.apply_font_only(result_value, 56)
	result_value.add_theme_color_override("font_color", UITheme.FOREST)
	score_box.add_child(result_value)
	var seal := PanelContainer.new()
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.add_theme_stylebox_override("panel", UITheme.make_pill_style(_performance_color(), Color(0, 0, 0, 0), 16, 8))
	var seal_label := Label.new()
	seal_label.text = _performance_seal()
	UITheme.apply_font_only(seal_label, UITheme.TEXT_BODY_L)
	seal_label.add_theme_color_override("font_color", UITheme.INK)
	seal.add_child(seal_label)
	score_row.add_child(seal)

	var message := Label.new()
	message.text = _performance_message()
	UITheme.apply_subtitle(message, UITheme.TEXT_BODY_L, UITheme.INK)
	result_stack.add_child(message)

	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", UITheme.SPACE_S)
	stats.add_theme_constant_override("v_separation", UITheme.SPACE_S)
	result_stack.add_child(stats)
	_add_stat(stats, "target", "Aproveitamento", "%d%%" % _final_accuracy)
	_add_stat(stats, "book", "Respondidas", str(GameState.questions_answered))
	_add_stat(stats, "check", "Certas", str(GameState.correct_answers), UITheme.STATUS_SUCCESS)
	_add_stat(stats, "cross", "Erradas", str(GameState.wrong_answers), UITheme.STATUS_ERROR)
	_add_stat(stats, "mountain", "Casa alcançada", "%d de %d" % [GameState.current_house, GameState.TOTAL_CASAS])
	_add_stat(stats, "flag", "Nível", "%d · %s" % [GameState.level, UITheme.level_name(GameState.level)])
	if not GameState.sync_warning.is_empty():
		result_stack.add_child(ScreenKit.status_box("Parte das respostas não foi registrada no servidor por falta de conexão.", UITheme.STATUS_WARNING))

	# Ranking da sala
	var ranking_card := ScreenKit.card(UITheme.SPACE_L)
	ranking_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(ranking_card)
	var ranking_stack := ScreenKit.vbox(UITheme.SPACE_S)
	ranking_card.add_child(ranking_stack)
	var ranking_title := ScreenKit.hbox(UITheme.SPACE_S)
	ranking_title.add_child(Icons.rect("trophy", 26, UITheme.SUN_DARK))
	var ranking_label := Label.new()
	ranking_label.text = "Ranking da sala"
	UITheme.apply_title(ranking_label, UITheme.TEXT_TITLE_S)
	ranking_title.add_child(ranking_label)
	ranking_stack.add_child(ranking_title)
	ranking_status = Label.new()
	ranking_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_subtitle(ranking_status, UITheme.TEXT_BODY)
	ranking_stack.add_child(ranking_status)
	ranking_list = ScreenKit.vbox(UITheme.SPACE_XS)
	ranking_stack.add_child(ranking_list)

	actions = BoxContainer.new()
	actions.add_theme_constant_override("separation", UITheme.SPACE_M)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(actions)
	botao_jogar_novamente = UITheme.make_button("Jogar de novo", UITheme.BUTTON_PRIMARY, UITheme.TEXT_TITLE_S)
	Icons.set_button_icon(botao_jogar_novamente, "refresh", UITheme.INK, 24)
	botao_jogar_novamente.custom_minimum_size = Vector2(240, 60)
	botao_jogar_novamente.pressed.connect(_on_play_again_pressed)
	actions.add_child(botao_jogar_novamente)
	botao_menu_principal = UITheme.make_button("Voltar ao início", UITheme.BUTTON_SURFACE, UITheme.TEXT_BODY_L)
	Icons.set_button_icon(botao_menu_principal, "home", UITheme.INK)
	botao_menu_principal.custom_minimum_size = Vector2(220, 60)
	botao_menu_principal.pressed.connect(_on_main_menu_pressed)
	actions.add_child(botao_menu_principal)


func _add_stat(grid: GridContainer, icon: String, caption: String, value: String, color: Color = UITheme.INK) -> void:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UITheme.make_inset_style(UITheme.SURFACE_ALT, UITheme.RADIUS_M, UITheme.SPACE_M))
	var row := ScreenKit.hbox(UITheme.SPACE_S)
	cell.add_child(row)
	row.add_child(Icons.rect(icon, 22, color))
	var texts := ScreenKit.vbox(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var caption_label := Label.new()
	caption_label.text = caption
	UITheme.apply_body_font(caption_label, UITheme.TEXT_CAPTION, UITheme.INK_MUTED)
	texts.add_child(caption_label)
	var value_label := Label.new()
	value_label.text = value
	UITheme.apply_font_only(value_label, UITheme.TEXT_BODY_L)
	value_label.add_theme_color_override("font_color", color)
	texts.add_child(value_label)
	grid.add_child(cell)


func _update_responsive_layout() -> void:
	var width := get_viewport_rect().size.x
	columns.vertical = width < 860.0
	actions.vertical = width < 560.0
	for button in [botao_jogar_novamente, botao_menu_principal]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if actions.vertical else Control.SIZE_SHRINK_CENTER


func _update_score_value(value: float) -> void:
	result_value.text = str(int(round(value)))


func _load_room_ranking() -> void:
	_clear_ranking()
	if GameState.resolved_room_id <= 0:
		ranking_status.text = "O ranking aparece quando a partida está ligada a uma sala."
		return
	ranking_status.text = "Carregando quem já terminou…"
	var response: Dictionary = await ApiClient.fetch_room_ranking(GameState.resolved_room_id)
	if not is_inside_tree():
		return
	if not response.get("ok", false):
		ranking_status.text = "Não foi possível carregar o ranking agora. %s" % response.get("error", "")
		return
	var payload: Dictionary = response.get("data", {})
	_render_room_ranking(_extract_ranking(payload.get("ranking", [])))


func _render_room_ranking(items: Array[Dictionary]) -> void:
	_clear_ranking()
	var finalizados: Array[Dictionary] = []
	var vistos := {}
	for item in items:
		if str(item.get("statusPartida", "")).to_lower() != "finalizado":
			continue
		var jogador_id := int(item.get("jogadorId", 0))
		if jogador_id <= 0 or vistos.has(jogador_id):
			continue
		vistos[jogador_id] = true
		finalizados.append(item)
	if finalizados.is_empty():
		ranking_status.text = "Ninguém terminou a jornada nesta sala ainda."
		return
	ranking_status.text = "1 aluno terminou a jornada." if finalizados.size() == 1 else "%d alunos terminaram a jornada." % finalizados.size()
	for item in finalizados:
		ranking_list.add_child(_create_ranking_row(item))


func _create_ranking_row(item: Dictionary) -> PanelContainer:
	var is_current := int(item.get("jogadorId", 0)) == GameState.player_id
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme._make_surface_style(UITheme.WARNING_BG if is_current else UITheme.SURFACE, UITheme.SUN_DARK if is_current else UITheme.LINE, 2 if is_current else 1, UITheme.RADIUS_S, 12, 8, Color(0, 0, 0, 0), 0))
	var row := ScreenKit.hbox(UITheme.SPACE_M)
	panel.add_child(row)
	var place := Label.new()
	place.text = "%dº" % int(item.get("posicao", 0))
	place.custom_minimum_size.x = 40
	UITheme.apply_font_only(place, UITheme.TEXT_BODY_L)
	row.add_child(place)
	var name_label := Label.new()
	var display_name := str(item.get("nome", "Aluno")).strip_edges()
	name_label.text = display_name + (" (você)" if is_current else "")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = display_name
	UITheme.apply_body_font(name_label, UITheme.TEXT_BODY, UITheme.INK)
	row.add_child(name_label)
	var score := Label.new()
	score.text = "%d pts" % int(item.get("pontuacao", 0))
	UITheme.apply_font_only(score, UITheme.TEXT_BODY)
	row.add_child(score)
	return panel


func _clear_ranking() -> void:
	for child in ranking_list.get_children():
		ranking_list.remove_child(child)
		child.queue_free()


func _extract_ranking(payload: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if payload is Array:
		for item in payload:
			if item is Dictionary:
				result.append(item)
	return result


func _performance_message() -> String:
	if _final_accuracy >= HIGH_PERFORMANCE_THRESHOLD:
		return "Excelente! Você acertou quase tudo."
	if _final_accuracy >= MEDIUM_PERFORMANCE_THRESHOLD:
		return "Bom trabalho! Mais uma rodada e você melhora ainda mais."
	return "Cada rodada ensina algo novo. Que tal tentar de novo?"


func _performance_seal() -> String:
	if _final_accuracy >= HIGH_PERFORMANCE_THRESHOLD:
		return "Ótimo"
	if _final_accuracy >= MEDIUM_PERFORMANCE_THRESHOLD:
		return "Bom"
	return "Continue"


func _performance_color() -> Color:
	if _final_accuracy >= HIGH_PERFORMANCE_THRESHOLD:
		return Color("fde6a8")
	if _final_accuracy >= MEDIUM_PERFORMANCE_THRESHOLD:
		return UITheme.INFO_BG
	return UITheme.SURFACE_ALT


func _on_play_again_pressed() -> void:
	var player_name := GameState.player_name
	var room_code := GameState.room_code
	SettingsManager.close_menu()
	GameState.start_session(player_name, room_code)
	get_tree().change_scene_to_file.call_deferred(LOADING_SCENE_PATH)


func _on_main_menu_pressed() -> void:
	SettingsManager.close_menu()
	GameState.reset_run_stats()
	get_tree().change_scene_to_file.call_deferred(ACCESS_SCENE_PATH)
