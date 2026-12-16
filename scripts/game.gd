extends Node2D

# Controlador da partida: turno, dado, pergunta, movimento, HUD e sincronizacao.
# As regras sao as mesmas de antes (28 casas, 4 niveis, casas-desafio, distribuicao
# do dado, ordem registro -> movimento). O que mudou foi a apresentacao:
# - o tabuleiro e desenhado pelo BoardView e se adapta a qualquer tela;
# - HUD e dado ficam em faixas proprias, fora da trilha;
# - a pergunta mostra a alternativa escolhida, o resultado, o estado do registro
#   no servidor e so entao o botao "Continuar".

const TOTAL_CASAS := 28
const HUD_LAYER := 20
const DIALOG_LAYER := 40
const ANSWER_SLOT_LABELS: Array[String] = ["A", "B", "C", "D"]
const DEFAULT_QUESTION_TIME_LIMIT := 30
const DICE_ANIMATION_STEPS := 11
const DICE_RESULT_HOLD_SECONDS := 1.0
const QUESTION_TIMER_WARNING_SECONDS := 10
const QUESTION_TIMER_DANGER_SECONDS := 5
const CHALLENGE_HOUSES: Array[int] = [5, 10, 15, 20, 25]
# 8 s reduz a carga do servidor (~0,33 -> ~0,13 req/s por aluno); a propria jogada atualiza na hora.
# No navegador, aba em segundo plano para o loop do Godot, entao o polling pausa sozinho.
const ROOM_PLAYERS_REFRESH_SECONDS := 8.0
const TOKEN_RATIO := 0.62
const REMOTE_PLAYER_TEXTURE_PATHS: Array[String] = [
	"res://imagens/personagens_animais/cachorro.png",
	"res://imagens/personagens_animais/leao.png",
	"res://imagens/personagens_animais/tartaruga.png",
	"res://imagens/personagens_animais/aguia.png",
	"res://imagens/personagens_animais/gato.png",
]
const DICE_TEXTURES: Array[Texture2D] = [
	preload("res://imagens/Dado/Dado/dieWhite_border1.png"),
	preload("res://imagens/Dado/Dado/dieWhite_border2.png"),
	preload("res://imagens/Dado/Dado/dieWhite_border3.png"),
	preload("res://imagens/Dado/Dado/dieWhite_border4.png"),
	preload("res://imagens/Dado/Dado/dieWhite_border5.png"),
	preload("res://imagens/Dado/Dado/dieWhite_border6.png"),
]

enum TurnState {
	WAITING_ROLL,
	ROLLING_DICE,
	SHOWING_QUESTION,
	MOVING_PLAYER,
	MOVING_TO_CHALLENGE,
	RETURNING_FROM_CHALLENGE,
	SYNCING,
}

enum SyncState { IDLE, PENDING, OK, FAILED, SKIPPED, DEFERRED }

@onready var board: BoardView = $Board
@onready var player = $Player
@onready var board_camera: Camera2D = $BoardCamera
@onready var hud_canvas: CanvasLayer = $HUD
@onready var hud_root: Control = $HUD/Root
@onready var settings_button: TextureButton = $HUD/BotaoConfiguracao

# HUD
var top_bar: PanelContainer
var top_layout: BoxContainer
var avatar_rect: TextureRect
var player_label: Label
var room_label: Label
var chips_flow: HFlowContainer
var house_chip: Label
var level_chip: Label
var score_chip: Label
var accuracy_chip: Label
var level_dot: TextureRect
var dock: PanelContainer
var dock_layout: BoxContainer
var dock_stack: VBoxContainer
var chip_panels: Array[PanelContainer] = []
var gear_spacer: Control
var chip_captions: Array[Label] = []
var dice_rect: TextureRect
var roll_status_label: Label
var feedback_label: Label
var roll_button: Button
var dock_sync_row: BoxContainer
var dock_retry_button: Button
var dock_skip_button: Button

# Pergunta
var dialog_layer: CanvasLayer
var dialog_root: Control
var dialog_panel: PanelContainer
var dialog_title_label: Label
var dialog_meta_label: Label
var timer_label: Label
var timer_icon: TextureRect
var timer_bar: ProgressBar
var question_scroll: ScrollContainer
var question_body: VBoxContainer
var question_label: Label
var question_hint_label: Label
var answers_box: VBoxContainer
var answer_buttons: Array[Button] = []
var result_box: PanelContainer
var sync_box: PanelContainer
var footer_actions: BoxContainer
var continue_button: Button
var retry_button: Button
var skip_button: Button

# Estado do turno
var board_positions: Array[Vector2] = []
var pending_target_house: int = 1
var pending_start_house: int = 1
var pending_is_challenge := false
var pending_correct_index: int = 0
var pending_option_order: Array[int] = []
var pending_selected_slot := -1
var pending_correct := false
var pending_original_option := -1
var current_roll: int = 0
var rng_roll := RandomNumberGenerator.new()
var accepting_roll: bool = true
var turn_state: int = TurnState.WAITING_ROLL
var answering_locked: bool = false
var sync_state: int = SyncState.IDLE
var question_time_limit := DEFAULT_QUESTION_TIME_LIMIT
var question_time_left := 0.0
var question_timer_running := false
var question_timer_color_state := -1
var view_rect := Rect2()
var camera_target := Vector2.ZERO
var _dock_sync_action := ""
var _layout_queued := false
var hud_compact := false

# Outros alunos da sala
var remote_players_root: Node2D
var remote_player_nodes: Dictionary = {}
var remote_players_snapshot: Array[Dictionary] = []
var room_players_refreshing := false
var room_players_timer: Timer


func _ready() -> void:
	randomize()
	SettingsManager.pause_tree_when_open = true
	SettingsManager.close_menu()
	hud_canvas.layer = HUD_LAYER
	_build_hud()
	_build_dialog()
	board_camera.enabled = true
	board_camera.make_current()

	player.z_index = 8
	_update_viewport_layout()
	player.setup(board.get_positions())
	player.set_token_height(board.tile_size * TOKEN_RATIO)
	player.step_reached.connect(_on_step_reached)
	player.movement_finished.connect(_on_movement_finished)
	_setup_room_players_sync()

	AudioManager.play_game_music()
	_refresh_hud()
	_hide_dialog()
	_set_turn_state(TurnState.WAITING_ROLL)
	_show_feedback("Toque em Rolar o dado para começar.", UITheme.STATUS_INFO)
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	SettingsManager.font_scale_changed.connect(_on_font_scale_changed)
	call_deferred("_update_viewport_layout")


# ---------------------------------------------------------------------------
# Construcao do HUD
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	top_bar = PanelContainer.new()
	top_bar.name = "TopBar"
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_style := UITheme._make_surface_style(Color(UITheme.SURFACE, 0.97), UITheme.LINE, 0, 0, 14, 8, Color(0.11, 0.09, 0.04, 0.12), 6)
	top_style.border_width_bottom = 1
	top_bar.add_theme_stylebox_override("panel", top_style)
	hud_root.add_child(top_bar)

	top_layout = BoxContainer.new()
	top_layout.add_theme_constant_override("separation", UITheme.SPACE_S)
	top_bar.add_child(top_layout)

	var identity := ScreenKit.hbox(UITheme.SPACE_S)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avatar_rect = TextureRect.new()
	avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_rect.custom_minimum_size = Vector2(40, 40)
	var texture_path := GameState.get_selected_character_texture_path()
	if ResourceLoader.exists(texture_path):
		avatar_rect.texture = load(texture_path)
	identity.add_child(avatar_rect)
	var names := ScreenKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_label = Label.new()
	player_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	player_label.custom_minimum_size.x = 80
	UITheme.apply_font_only(player_label, UITheme.TEXT_BODY)
	player_label.add_theme_color_override("font_color", UITheme.INK)
	names.add_child(player_label)
	room_label = Label.new()
	UITheme.apply_body_font(room_label, UITheme.TEXT_CAPTION, UITheme.INK_MUTED)
	names.add_child(room_label)
	identity.add_child(names)
	# No celular os indicadores ocupam a largura toda; so a linha da identidade
	# reserva espaco para o botao de configuracoes.
	gear_spacer = Control.new()
	gear_spacer.custom_minimum_size = Vector2(64, 0)
	gear_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(gear_spacer)
	top_layout.add_child(identity)

	chips_flow = HFlowContainer.new()
	chips_flow.add_theme_constant_override("h_separation", UITheme.SPACE_S)
	chips_flow.add_theme_constant_override("v_separation", UITheme.SPACE_XS)
	chips_flow.alignment = FlowContainer.ALIGNMENT_END
	chips_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_layout.add_child(chips_flow)
	var house_parts := _make_chip("Casa", true)
	house_chip = house_parts["value"]
	level_dot = house_parts["icon"]
	level_chip = _make_chip("Nível")["value"]
	score_chip = _make_chip("Pontos")["value"]
	accuracy_chip = _make_chip("Acertos")["value"]

	# Dock do dado: faixa inferior propria (ou lateral em paisagem baixa).
	dock = PanelContainer.new()
	dock.name = "ActionDock"
	dock.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(UITheme.SURFACE, 0.98), UITheme.RADIUS_L, UITheme.SPACE_M))
	hud_root.add_child(dock)
	dock_stack = ScreenKit.vbox(UITheme.SPACE_S)
	dock.add_child(dock_stack)
	dock_layout = BoxContainer.new()
	dock_layout.add_theme_constant_override("separation", UITheme.SPACE_M)
	dock_stack.add_child(dock_layout)
	dice_rect = TextureRect.new()
	dice_rect.texture = DICE_TEXTURES[0]
	dice_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dice_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dice_rect.custom_minimum_size = Vector2(60, 60)
	dice_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dice_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dock_layout.add_child(dice_rect)
	var dock_text := ScreenKit.vbox(2)
	dock_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll_status_label = Label.new()
	UITheme.apply_font_only(roll_status_label, UITheme.TEXT_BODY_L)
	roll_status_label.add_theme_color_override("font_color", UITheme.FOREST)
	dock_text.add_child(roll_status_label)
	feedback_label = Label.new()
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_font(feedback_label, UITheme.TEXT_BODY, UITheme.INK)
	dock_text.add_child(feedback_label)
	dock_layout.add_child(dock_text)
	roll_button = UITheme.make_button("Rolar o dado", UITheme.BUTTON_PRIMARY, UITheme.TEXT_TITLE_S)
	roll_button.name = "RollButton"
	Icons.set_button_icon(roll_button, "dice", UITheme.INK, 26)
	roll_button.custom_minimum_size = Vector2(200, 60)
	roll_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll_button.pressed.connect(roll_dice)
	dock_layout.add_child(roll_button)

	dock_sync_row = BoxContainer.new()
	dock_sync_row.add_theme_constant_override("separation", UITheme.SPACE_S)
	dock_sync_row.visible = false
	dock_stack.add_child(dock_sync_row)
	dock_retry_button = UITheme.make_button("Tentar novamente", UITheme.BUTTON_PRIMARY, UITheme.TEXT_BODY)
	Icons.set_button_icon(dock_retry_button, "refresh", UITheme.INK)
	dock_retry_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_retry_button.pressed.connect(_on_dock_retry_pressed)
	dock_sync_row.add_child(dock_retry_button)
	dock_skip_button = UITheme.make_button("Continuar sem registrar", UITheme.BUTTON_SURFACE, UITheme.TEXT_BODY)
	dock_skip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_skip_button.pressed.connect(_on_dock_skip_pressed)
	dock_sync_row.add_child(dock_skip_button)

	hud_canvas.move_child(settings_button, hud_canvas.get_child_count() - 1)
	# Quando o conteudo do HUD muda de altura (texto ampliado, mensagem longa), a area do tabuleiro acompanha.
	top_bar.minimum_size_changed.connect(_queue_layout)
	dock.minimum_size_changed.connect(_queue_layout)


func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	call_deferred("_run_queued_layout")


func _run_queued_layout() -> void:
	_layout_queued = false
	_update_viewport_layout()


func _make_chip(caption: String, with_icon: bool = false) -> Dictionary:
	# Indicador compacto: rotulo + valor, sempre em texto (nunca so cor).
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UITheme.make_pill_style(UITheme.SURFACE_ALT, UITheme.LINE, 12, 6))
	var row := ScreenKit.hbox(6)
	chip.add_child(row)
	var icon: TextureRect = null
	if with_icon:
		icon = Icons.rect("dot", 14, UITheme.level_color(1))
		row.add_child(icon)
	var label := Label.new()
	label.text = caption
	UITheme.apply_body_font(label, UITheme.TEXT_CAPTION, UITheme.INK_MUTED)
	row.add_child(label)
	var value := Label.new()
	UITheme.apply_font_only(value, UITheme.TEXT_BODY)
	value.add_theme_color_override("font_color", UITheme.INK)
	row.add_child(value)
	chips_flow.add_child(chip)
	chip_panels.append(chip)
	chip_captions.append(label)
	return {"value": value, "icon": icon}


# ---------------------------------------------------------------------------
# Construcao do dialogo de pergunta
# ---------------------------------------------------------------------------
func _build_dialog() -> void:
	dialog_layer = CanvasLayer.new()
	dialog_layer.name = "QuestionLayer"
	dialog_layer.layer = DIALOG_LAYER
	add_child(dialog_layer)
	dialog_root = Control.new()
	dialog_root.name = "JanelaPergunta"
	dialog_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_root.mouse_filter = Control.MOUSE_FILTER_STOP
	dialog_layer.add_child(dialog_root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(UITheme.INK, 0.62)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_root.add_child(backdrop)

	dialog_panel = PanelContainer.new()
	dialog_panel.name = "QuestionPanel"
	dialog_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SURFACE, UITheme.RADIUS_L, UITheme.SPACE_L))
	dialog_root.add_child(dialog_panel)
	var layout := ScreenKit.vbox(UITheme.SPACE_M)
	dialog_panel.add_child(layout)

	var header := ScreenKit.hbox(UITheme.SPACE_M)
	layout.add_child(header)
	var titles := ScreenKit.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	dialog_meta_label = Label.new()
	UITheme.apply_eyebrow(dialog_meta_label)
	titles.add_child(dialog_meta_label)
	dialog_title_label = Label.new()
	UITheme.apply_title(dialog_title_label, UITheme.TEXT_TITLE_S)
	titles.add_child(dialog_title_label)
	var timer_pill := PanelContainer.new()
	timer_pill.add_theme_stylebox_override("panel", UITheme.make_pill_style(UITheme.SURFACE_ALT, UITheme.LINE, 12, 6))
	timer_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var timer_row := ScreenKit.hbox(6)
	timer_pill.add_child(timer_row)
	timer_icon = Icons.rect("clock", 20, UITheme.INK)
	timer_row.add_child(timer_icon)
	timer_label = Label.new()
	timer_label.custom_minimum_size.x = 44
	UITheme.apply_font_only(timer_label, UITheme.TEXT_BODY)
	timer_row.add_child(timer_label)
	header.add_child(timer_pill)

	timer_bar = ProgressBar.new()
	timer_bar.show_percentage = false
	timer_bar.custom_minimum_size = Vector2(0, 8)
	layout.add_child(timer_bar)

	question_scroll = ScrollContainer.new()
	question_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	question_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	question_scroll.follow_focus = true
	layout.add_child(question_scroll)
	question_body = ScreenKit.vbox(UITheme.SPACE_M)
	question_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question_scroll.add_child(question_body)
	question_label = Label.new()
	question_label.name = "QuestionLabel"
	question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_font(question_label, UITheme.TEXT_BODY_L + 1, UITheme.INK)
	question_body.add_child(question_label)
	question_hint_label = Label.new()
	question_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_font(question_hint_label, UITheme.TEXT_CAPTION + 1, UITheme.INK_MUTED)
	question_body.add_child(question_hint_label)
	answers_box = ScreenKit.vbox(UITheme.SPACE_S + 2)
	answers_box.name = "Answers"
	question_body.add_child(answers_box)
	for slot in 4:
		var button := _make_answer_button(slot)
		answers_box.add_child(button)
		answer_buttons.append(button)

	result_box = ScreenKit.status_box()
	result_box.name = "ResultBox"
	layout.add_child(result_box)
	sync_box = ScreenKit.status_box()
	sync_box.name = "SyncBox"
	layout.add_child(sync_box)
	footer_actions = BoxContainer.new()
	footer_actions.add_theme_constant_override("separation", UITheme.SPACE_S)
	footer_actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(footer_actions)
	retry_button = UITheme.make_button("Tentar novamente", UITheme.BUTTON_PRIMARY)
	Icons.set_button_icon(retry_button, "refresh", UITheme.INK)
	retry_button.pressed.connect(_on_retry_sync_pressed)
	footer_actions.add_child(retry_button)
	skip_button = UITheme.make_button("Continuar sem registrar", UITheme.BUTTON_SURFACE)
	skip_button.pressed.connect(_on_skip_sync_pressed)
	footer_actions.add_child(skip_button)
	continue_button = UITheme.make_button("Continuar", UITheme.BUTTON_PRIMARY, UITheme.TEXT_TITLE_S)
	continue_button.name = "ContinueButton"
	Icons.set_button_icon(continue_button, "arrow_right", UITheme.INK, 24)
	continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_button.custom_minimum_size = Vector2(200, 56)
	continue_button.pressed.connect(_on_continue_pressed)
	footer_actions.add_child(continue_button)
	dialog_root.visible = false


func _make_answer_button(slot: int) -> Button:
	# Alternativa: letra em destaque + texto com quebra de linha. A altura acompanha
	# o texto, entao enunciados e alternativas longas nunca sao cortados.
	var button := Button.new()
	button.name = "Button%s" % ANSWER_SLOT_LABELS[slot]
	button.focus_mode = Control.FOCUS_ALL
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"keep_wrap", true)
	button.custom_minimum_size = Vector2(0, 60)
	var margin := MarginContainer.new()
	margin.name = "Content"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12 if side in ["margin_top", "margin_bottom"] else 14)
	button.add_child(margin)
	var row := ScreenKit.hbox(UITheme.SPACE_M)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var badge := PanelContainer.new()
	badge.name = "Badge"
	badge.custom_minimum_size = Vector2(36, 36)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)
	var letter := Label.new()
	letter.name = "Letter"
	letter.text = ANSWER_SLOT_LABELS[slot]
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_font_only(letter, UITheme.TEXT_BODY_L)
	badge.add_child(letter)
	var mark := TextureRect.new()
	mark.name = "Mark"
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.visible = false
	badge.add_child(mark)
	var texts := ScreenKit.vbox(2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var text := Label.new()
	text.name = "Text"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_body_font(text, UITheme.TEXT_BODY_L, UITheme.INK)
	texts.add_child(text)
	var state := Label.new()
	state.name = "State"
	state.visible = false
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_font_only(state, UITheme.TEXT_CAPTION + 1)
	texts.add_child(state)
	margin.minimum_size_changed.connect(_sync_answer_height.bind(button))
	button.resized.connect(_sync_answer_height.bind(button))
	button.pressed.connect(_on_answer_button_pressed.bind(slot))
	button.focus_entered.connect(func(): question_scroll.ensure_control_visible(button))
	_style_answer(button, "idle")
	return button


func _sync_answer_height(button: Button) -> void:
	var content := button.get_node("Content") as Control
	var needed := maxf(60.0, content.get_combined_minimum_size().y)
	if not is_equal_approx(button.custom_minimum_size.y, needed):
		button.custom_minimum_size.y = needed


func _style_answer(button: Button, state: String) -> void:
	# Estados: idle, selected, correct, wrong, reveal (certa nao escolhida), dimmed.
	var background := Color.WHITE
	var border := UITheme.LINE_STRONG
	var border_width := 2
	var badge_bg := UITheme.SURFACE_ALT
	var badge_fg := UITheme.INK
	var state_text := ""
	var state_color := UITheme.INK
	var mark := ""
	match state:
		"selected":
			background = UITheme.INFO_BG
			border = UITheme.SKY
			border_width = 3
			badge_bg = UITheme.SKY
			badge_fg = UITheme.TEXT_INVERSE
			state_text = "Sua resposta"
			state_color = UITheme.SKY
		"correct":
			background = UITheme.SUCCESS_BG
			border = UITheme.STATUS_SUCCESS
			border_width = 3
			badge_bg = UITheme.STATUS_SUCCESS
			badge_fg = UITheme.TEXT_INVERSE
			state_text = "Sua resposta · Certa"
			state_color = UITheme.STATUS_SUCCESS
			mark = "check"
		"wrong":
			background = UITheme.ERROR_BG
			border = UITheme.STATUS_ERROR
			border_width = 3
			badge_bg = UITheme.STATUS_ERROR
			badge_fg = UITheme.TEXT_INVERSE
			state_text = "Sua resposta · Errada"
			state_color = UITheme.STATUS_ERROR
			mark = "cross"
		"reveal":
			background = UITheme.SUCCESS_BG
			border = UITheme.STATUS_SUCCESS
			border_width = 2
			badge_bg = UITheme.STATUS_SUCCESS
			badge_fg = UITheme.TEXT_INVERSE
			state_text = "Resposta certa"
			state_color = UITheme.STATUS_SUCCESS
			mark = "check"
		"dimmed":
			background = Color(1, 1, 1, 0.6)
			border = UITheme.LINE
	var normal := UITheme._make_surface_style(background, border, border_width, UITheme.RADIUS_M, 0, 0, Color(0, 0, 0, 0), 0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("pressed", UITheme._make_surface_style(UITheme.INFO_BG, UITheme.SKY, 3, UITheme.RADIUS_M, 0, 0, Color(0, 0, 0, 0), 0))
	var hover := UITheme._make_surface_style(UITheme.SURFACE_ALT if state == "idle" else background, UITheme.FOREST_LIGHT if state == "idle" else border, maxi(border_width, 2), UITheme.RADIUS_M, 0, 0, Color(0, 0, 0, 0), 0)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("focus", UITheme.make_focus_style(UITheme.RADIUS_M))
	var badge := button.get_node("Content").get_child(0).get_node("Badge") as PanelContainer
	badge.add_theme_stylebox_override("panel", UITheme.make_pill_style(badge_bg, Color(0, 0, 0, 0), 0, 0))
	var letter := badge.get_node("Letter") as Label
	letter.add_theme_color_override("font_color", badge_fg)
	letter.visible = mark.is_empty()
	var mark_rect := badge.get_node("Mark") as TextureRect
	mark_rect.visible = not mark.is_empty()
	if not mark.is_empty():
		mark_rect.texture = Icons.texture(mark, 48, badge_fg, 3.0)
	var texts := button.get_node("Content").get_child(0).get_child(1)
	var text_label := texts.get_node("Text") as Label
	text_label.add_theme_color_override("font_color", UITheme.INK if state != "dimmed" else UITheme.INK_MUTED)
	var state_label := texts.get_node("State") as Label
	state_label.text = state_text
	state_label.visible = not state_text.is_empty()
	state_label.add_theme_color_override("font_color", state_color)


# ---------------------------------------------------------------------------
# Layout responsivo
# ---------------------------------------------------------------------------
func _on_viewport_size_changed() -> void:
	_update_viewport_layout()


func _on_font_scale_changed(_value: float) -> void:
	call_deferred("_update_viewport_layout")


func _update_viewport_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var compact := viewport_size.x < 720.0
	var short_landscape := viewport_size.y < 560.0 and viewport_size.x > viewport_size.y
	var gear_space := 76.0

	# Faixa superior: identidade + indicadores. No celular, os indicadores descem
	# para uma unica linha curta (casa, nivel e pontos); o aproveitamento fica no resultado.
	top_layout.vertical = compact
	chip_panels[3].visible = not (compact or short_landscape)
	hud_compact = compact or short_landscape
	# Rotulos: "Casa" sempre visivel; nivel e pontos levam o rotulo dentro do valor no celular.
	for index in chip_captions.size():
		chip_captions[index].visible = not hud_compact and index != 1
	if level_dot != null:
		level_dot.visible = not compact
	gear_spacer.visible = compact
	for chip in chip_panels:
		var pill := chip.get_theme_stylebox("panel") as StyleBoxFlat
		if pill != null:
			pill.content_margin_left = 8 if compact else 12
			pill.content_margin_right = 8 if compact else 12
	avatar_rect.custom_minimum_size = Vector2(32, 32) if hud_compact else Vector2(40, 40)
	chips_flow.alignment = FlowContainer.ALIGNMENT_BEGIN if compact else FlowContainer.ALIGNMENT_END
	var top_style := top_bar.get_theme_stylebox("panel") as StyleBoxFlat
	if top_style != null:
		top_style.content_margin_right = 12 if compact else gear_space
		top_style.content_margin_top = 8
		top_style.content_margin_bottom = 8
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(viewport_size.x, 0)
	top_bar.reset_size()
	top_bar.size.x = viewport_size.x
	var top_height := top_bar.get_combined_minimum_size().y

	# Dock: embaixo (padrao) ou na lateral direita em paisagem baixa (celular deitado).
	var margin := 10.0 if compact else 16.0
	var dock_width: float
	if short_landscape:
		dock_layout.vertical = false
		dock_width = clampf(viewport_size.x * 0.3, 220.0, 300.0)
		roll_button.custom_minimum_size = Vector2(0, 56)
		dice_rect.custom_minimum_size = Vector2(52, 52)
	else:
		dock_layout.vertical = false
		dock_width = minf(640.0, viewport_size.x - margin * 2.0)
		roll_button.custom_minimum_size = Vector2(0 if compact else 210, 58)
		dice_rect.custom_minimum_size = Vector2(48, 48) if compact else Vector2(64, 64)
	# Celular: dado e mensagem numa linha, botao largo logo abaixo (facil de alcancar com o polegar).
	var button_below := compact or short_landscape
	var wanted_parent: Node = dock_stack if button_below else dock_layout
	if roll_button.get_parent() != wanted_parent:
		roll_button.reparent(wanted_parent, false)
		wanted_parent.move_child(roll_button, 1 if button_below else wanted_parent.get_child_count() - 1)
	dock_sync_row.vertical = compact or short_landscape
	roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if (compact or short_landscape) else Control.SIZE_SHRINK_CENTER
	dock.size = Vector2(dock_width, 0)
	dock.reset_size()
	dock.size.x = dock_width
	var dock_height := dock.get_combined_minimum_size().y
	if short_landscape:
		dock.position = Vector2(viewport_size.x - dock_width - margin, top_height + margin)
		view_rect = Rect2(Vector2(0, top_height), Vector2(viewport_size.x - dock_width - margin * 2.0, viewport_size.y - top_height))
	else:
		dock.position = Vector2((viewport_size.x - dock_width) * 0.5, viewport_size.y - dock_height - margin)
		view_rect = Rect2(Vector2(0, top_height), Vector2(viewport_size.x, viewport_size.y - top_height - dock_height - margin * 2.0))

	# Tabuleiro ocupa apenas a area livre: HUD e dado nunca cobrem a trilha.
	board.configure(view_rect)
	board.set_current_house(GameState.current_house)
	board_positions = board.get_positions()
	if player != null and player.has_method("update_board_positions"):
		player.update_board_positions(board_positions)
		player.set_token_height(board.tile_size * TOKEN_RATIO)
	_apply_remote_players_snapshot(false)
	_update_camera(true)
	_layout_dialog()
	_refresh_hud()


func _update_camera(immediate: bool) -> void:
	var viewport_size := get_viewport_rect().size
	board_camera.zoom = Vector2.ONE
	var center := viewport_size * 0.5
	if not board.overflow:
		camera_target = center
	else:
		# Tabuleiro maior que a tela: a camera segue o peao dentro dos limites da trilha.
		var offset := view_rect.get_center() - center
		var target: Vector2 = player.global_position - offset
		var bounds := board.board_rect.grow(12.0)
		var min_y := bounds.position.y + center.y - view_rect.position.y
		var max_y := bounds.end.y + center.y - view_rect.end.y
		var min_x := bounds.position.x + center.x - view_rect.position.x
		var max_x := bounds.end.x + center.x - view_rect.end.x
		target.y = clampf(target.y, minf(min_y, max_y), maxf(min_y, max_y))
		target.x = clampf(target.x, minf(min_x, max_x), maxf(min_x, max_x))
		if bounds.size.x <= view_rect.size.x:
			target.x = center.x
		camera_target = target
	if immediate or AccessibilityManager.is_reduced_motion():
		board_camera.global_position = camera_target


func _process(delta: float) -> void:
	if board != null and board.overflow:
		_update_camera(false)
		board_camera.global_position = board_camera.global_position.lerp(camera_target, minf(1.0, delta * 8.0))
	# Contagem regressiva para quando o jogo pausa (menu de configuracoes aberto).
	if question_timer_running and turn_state == TurnState.SHOWING_QUESTION:
		question_time_left = maxf(0.0, question_time_left - delta)
		_update_question_timer_visual(question_time_left)
		if question_time_left <= 0.0:
			question_timer_running = false
			_on_question_timeout()


func _layout_dialog() -> void:
	if dialog_panel == null:
		return
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 720.0
	var margin := 8.0 if compact else 24.0
	var width := minf(780.0, viewport_size.x - margin * 2.0)
	var max_height := viewport_size.y - margin * 2.0
	footer_actions.vertical = viewport_size.x < 520.0
	for button in [continue_button, retry_button, skip_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if footer_actions.vertical else Control.SIZE_SHRINK_END
	dialog_panel.size = Vector2(width, 0)
	# Altura: o necessario para o conteudo, limitado a tela (o enunciado rola se preciso).
	var chrome := dialog_panel.get_combined_minimum_size().y
	var body := question_body.get_combined_minimum_size().y
	var height := clampf(chrome + body, 320.0, max_height)
	if compact:
		height = max_height
	dialog_panel.size = Vector2(width, height)
	dialog_panel.position = (viewport_size - dialog_panel.size) * 0.5


func _relayout_dialog_deferred() -> void:
	# Duas passadas: a primeira mede o texto quebrado na largura final.
	await get_tree().process_frame
	_layout_dialog()
	await get_tree().process_frame
	_layout_dialog()


# ---------------------------------------------------------------------------
# Jogadores da sala
# ---------------------------------------------------------------------------
func _setup_room_players_sync() -> void:
	if GameState.resolved_room_id <= 0:
		return
	remote_players_root = Node2D.new()
	remote_players_root.name = "RemotePlayers"
	remote_players_root.z_index = 7
	add_child(remote_players_root)
	room_players_timer = Timer.new()
	room_players_timer.name = "RoomPlayersRefreshTimer"
	room_players_timer.wait_time = ROOM_PLAYERS_REFRESH_SECONDS
	room_players_timer.timeout.connect(_refresh_room_players)
	add_child(room_players_timer)
	room_players_timer.start()
	call_deferred("_refresh_room_players")


func _refresh_room_players() -> void:
	if room_players_refreshing or GameState.resolved_room_id <= 0:
		return
	room_players_refreshing = true
	var response: Dictionary = await ApiClient.fetch_room_players(GameState.resolved_room_id)
	room_players_refreshing = false
	if not is_inside_tree() or not response.get("ok", false):
		return
	remote_players_snapshot.clear()
	var payload: Variant = response.get("data", [])
	if payload is Array:
		for item in payload:
			if item is Dictionary:
				remote_players_snapshot.append(item)
	_apply_remote_players_snapshot(true)


func _refresh_room_players_after_answer() -> void:
	while room_players_refreshing and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		await _refresh_room_players()


func _apply_remote_players_snapshot(animate_changes: bool) -> void:
	if remote_players_root == null or board_positions.is_empty():
		return
	var active_player_ids := {}
	var occupants_per_house := {}
	var show_names := board.tile_size >= 90.0
	for aluno in remote_players_snapshot:
		var jogador_id := int(aluno.get("jogadorId", 0))
		if jogador_id <= 0 or jogador_id == GameState.player_id:
			continue
		var casa_atual := clampi(int(aluno.get("casaAtual", 1)), 1, board_positions.size())
		var occupant_index := int(occupants_per_house.get(casa_atual, 0))
		occupants_per_house[casa_atual] = occupant_index + 1
		active_player_ids[jogador_id] = true
		var avatar := remote_player_nodes.get(jogador_id) as Node2D
		if avatar == null:
			avatar = _create_remote_player(jogador_id)
			remote_player_nodes[jogador_id] = avatar
		_size_remote_player(avatar, show_names)
		var name_label := avatar.get_node_or_null("NameLabel") as Label
		if name_label != null:
			name_label.text = str(aluno.get("nome", "Aluno"))
		var target_position := board_positions[casa_atual - 1] + _get_remote_player_offset(occupant_index)
		var previous_house := int(avatar.get_meta("casa_atual", 0))
		avatar.set_meta("casa_atual", casa_atual)
		if animate_changes and previous_house > 0 and previous_house != casa_atual and not AccessibilityManager.is_reduced_motion():
			create_tween().tween_property(avatar, "global_position", target_position, 0.24).set_trans(Tween.TRANS_SINE)
		else:
			avatar.global_position = target_position
	for jogador_id in remote_player_nodes.keys():
		if active_player_ids.has(jogador_id):
			continue
		var stale_avatar := remote_player_nodes[jogador_id] as Node2D
		remote_player_nodes.erase(jogador_id)
		if stale_avatar != null:
			stale_avatar.queue_free()


func _create_remote_player(jogador_id: int) -> Node2D:
	var avatar := Node2D.new()
	avatar.name = "RemotePlayer_%d" % jogador_id
	remote_players_root.add_child(avatar)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = load(REMOTE_PLAYER_TEXTURE_PATHS[jogador_id % REMOTE_PLAYER_TEXTURE_PATHS.size()]) as Texture2D
	sprite.modulate = Color(1, 1, 1, 0.85)
	avatar.add_child(sprite)
	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", UITheme.INK)
	name_label.add_theme_color_override("font_outline_color", UITheme.SURFACE)
	name_label.add_theme_constant_override("outline_size", 6)
	avatar.add_child(name_label)
	return avatar


func _size_remote_player(avatar: Node2D, show_names: bool) -> void:
	var sprite := avatar.get_node_or_null("Sprite") as Sprite2D
	var height := board.tile_size * 0.34
	if sprite != null and sprite.texture != null:
		sprite.scale = Vector2.ONE * height / maxf(float(sprite.texture.get_height()), 1.0)
	var name_label := avatar.get_node_or_null("NameLabel") as Label
	if name_label != null:
		name_label.visible = show_names
		name_label.size = Vector2(board.tile_size * 0.9, 20)
		name_label.position = Vector2(-board.tile_size * 0.45, -height * 0.5 - 20)


func _get_remote_player_offset(occupant_index: int) -> Vector2:
	# Outros alunos ficam nos cantos da casa, sem esconder o peao local nem o numero.
	var corners := [Vector2(0.3, 0.28), Vector2(-0.3, 0.28), Vector2(0.3, -0.05), Vector2(-0.3, -0.05)]
	var corner: Vector2 = corners[occupant_index % corners.size()]
	return corner * board.tile_size + Vector2(float(occupant_index / 4) * 6.0, 0)


# ---------------------------------------------------------------------------
# Turno
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if dialog_root.visible:
		# Atalhos 1-4 ou A-D escolhem a alternativa; Enter continua quando liberado.
		if event is InputEventKey and event.pressed and not event.echo and not answering_locked and turn_state == TurnState.SHOWING_QUESTION:
			var slot := -1
			match event.keycode:
				KEY_1, KEY_A: slot = 0
				KEY_2, KEY_B: slot = 1
				KEY_3, KEY_C: slot = 2
				KEY_4, KEY_D: slot = 3
			if slot >= 0 and slot < answer_buttons.size() and answer_buttons[slot].visible:
				_on_answer_button_pressed(slot)
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") and accepting_roll:
		roll_dice()
		get_viewport().set_input_as_handled()


func _set_turn_state(new_state: int) -> void:
	turn_state = new_state
	accepting_roll = new_state == TurnState.WAITING_ROLL
	roll_button.disabled = not accepting_roll
	match new_state:
		TurnState.WAITING_ROLL:
			roll_button.text = "Rolar o dado"
			_set_roll_status("Sua vez", UITheme.FOREST)
			if not dialog_root.visible and not get_tree().paused:
				roll_button.grab_focus.call_deferred()
		TurnState.ROLLING_DICE:
			roll_button.text = "Rolando…"
			_set_roll_status("Rolando o dado…", UITheme.STATUS_INFO)
		TurnState.MOVING_PLAYER, TurnState.MOVING_TO_CHALLENGE:
			_set_roll_status("Andando…", UITheme.STATUS_INFO)
		TurnState.RETURNING_FROM_CHALLENGE:
			_set_roll_status("Voltando…", UITheme.STATUS_ERROR)
		TurnState.SYNCING:
			_set_roll_status("Registrando…", UITheme.STATUS_INFO)
	# Configuracoes so abrem entre turnos, para nao interromper movimento ou registro.
	settings_button.disabled = new_state != TurnState.WAITING_ROLL


func _set_roll_status(text_value: String, color_value: Color) -> void:
	roll_status_label.text = text_value
	roll_status_label.add_theme_color_override("font_color", color_value)


func roll_dice() -> void:
	if turn_state != TurnState.WAITING_ROLL or player == null:
		return
	if dialog_root.visible or get_tree().paused:
		return
	_set_turn_state(TurnState.ROLLING_DICE)
	_show_feedback("Boa sorte!", UITheme.STATUS_INFO)
	AudioManager.play_dice_sfx()
	rng_roll.randomize()
	# Distribuicao original: 50% para 1 e 10% para cada valor de 2 a 6.
	var roll_chance: float = rng_roll.randf()
	if roll_chance <= 0.1: current_roll = 6
	elif roll_chance <= 0.2: current_roll = 5
	elif roll_chance <= 0.3: current_roll = 4
	elif roll_chance <= 0.4: current_roll = 3
	elif roll_chance <= 0.5: current_roll = 2
	else: current_roll = 1

	pending_start_house = player.current_house
	pending_target_house = mini(pending_start_house + current_roll, TOTAL_CASAS)
	pending_is_challenge = _is_challenge_house(pending_target_house)

	await _animate_dice_roll(current_roll)
	if not is_inside_tree():
		return
	_show_dice_result(current_roll)
	await get_tree().create_timer(DICE_RESULT_HOLD_SECONDS).timeout
	if not is_inside_tree():
		return

	# Casa-desafio: o peao vai ate ela antes da pergunta (regra original).
	if pending_is_challenge:
		_set_turn_state(TurnState.MOVING_TO_CHALLENGE)
		_show_feedback("Casa desafio! A pergunta vale mais, mas errar faz voltar %d %s." % [current_roll, _plural_casas(current_roll)], UITheme.STATUS_WARNING)
		await player.move_to_house(pending_target_house)
		if not is_inside_tree():
			return

	_set_turn_state(TurnState.SHOWING_QUESTION)
	_present_question(pending_target_house)


func _animate_dice_roll(result: int) -> void:
	dice_rect.pivot_offset = dice_rect.size * 0.5
	dice_rect.rotation = 0.0
	dice_rect.scale = Vector2.ONE
	var reduced := AccessibilityManager.is_reduced_motion()
	var steps := 4 if reduced else DICE_ANIMATION_STEPS
	var previous_face := -1
	for step in steps:
		var face_index := rng_roll.randi_range(0, DICE_TEXTURES.size() - 1)
		if face_index == previous_face:
			face_index = (face_index + 1) % DICE_TEXTURES.size()
		previous_face = face_index
		dice_rect.texture = DICE_TEXTURES[face_index]
		var step_duration := 0.045 + float(step) * 0.004
		if reduced:
			await get_tree().create_timer(0.08).timeout
		else:
			var target_angle := deg_to_rad(16.0 if step % 2 == 0 else -16.0)
			var step_tween := create_tween().set_parallel(true)
			step_tween.tween_property(dice_rect, "rotation", target_angle, step_duration).set_trans(Tween.TRANS_SINE)
			step_tween.tween_property(dice_rect, "scale", Vector2(1.12, 1.12), step_duration).set_trans(Tween.TRANS_SINE)
			await step_tween.finished
	dice_rect.texture = DICE_TEXTURES[clampi(result - 1, 0, DICE_TEXTURES.size() - 1)]
	if reduced:
		dice_rect.rotation = 0.0
		dice_rect.scale = Vector2.ONE
		return
	var settle := create_tween().set_parallel(true)
	settle.tween_property(dice_rect, "rotation", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settle.tween_property(dice_rect, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await settle.finished


func _show_dice_result(result: int) -> void:
	_set_roll_status("Você tirou %d" % result, UITheme.FOREST)
	roll_button.text = "Saiu %d" % result
	if pending_is_challenge:
		_show_feedback("Casa %d é uma casa desafio." % pending_target_house, UITheme.STATUS_WARNING)
	else:
		_show_feedback("Acerte a pergunta para ir até a casa %d." % pending_target_house, UITheme.STATUS_INFO)


func _is_challenge_house(house_index: int) -> bool:
	return CHALLENGE_HOUSES.has(house_index)


func _get_challenge_return_house() -> int:
	return maxi(1, pending_target_house - current_roll)


func _plural_casas(amount: int) -> String:
	return "casa" if amount == 1 else "casas"


# ---------------------------------------------------------------------------
# Pergunta
# ---------------------------------------------------------------------------
func _present_question(house_index: int) -> void:
	var question: Dictionary
	if pending_is_challenge:
		question = GameState.get_challenge_question_for_house(house_index)
	else:
		question = GameState.get_question_for_house(house_index)
	var options: Array = question.get("options", [])
	if options.is_empty():
		push_error("Pergunta selecionada sem alternativas.")
		if pending_is_challenge:
			call_deferred("_cancel_unavailable_challenge")
		else:
			_finalize_turn()
		return

	var order: Array[int] = []
	for index in options.size():
		order.append(index)
	order.shuffle()
	pending_option_order = order.duplicate()
	pending_correct_index = order.find(int(question.get("correct_index", 0)))
	pending_selected_slot = -1
	pending_correct = false
	pending_original_option = -1
	sync_state = SyncState.IDLE

	var question_level := int(question.get("difficulty", GameState.get_level_for_house(house_index)))
	var question_points := int(question.get("points", question_level * 100))
	var wrong_penalty := int(round(float(question_points) / 2.0))
	if pending_is_challenge:
		dialog_meta_label.text = "Casa desafio %d · Nível %d · %s" % [house_index, question_level, UITheme.level_name(question_level)]
		dialog_meta_label.add_theme_color_override("font_color", UITheme.SUN_DARK)
		dialog_title_label.text = "Acerte e fique aqui. Erre e volte %d %s." % [current_roll, _plural_casas(current_roll)]
	else:
		dialog_meta_label.text = "Casa %d · Nível %d · %s" % [house_index, question_level, UITheme.level_name(question_level)]
		dialog_meta_label.add_theme_color_override("font_color", UITheme.FOREST_LIGHT)
		dialog_title_label.text = "Acerte para avançar %d %s." % [current_roll, _plural_casas(current_roll)]
	question_label.text = str(question.get("text", ""))
	var hints: Array[String] = []
	var subject := str(question.get("subject", "")).strip_edges()
	if not subject.is_empty():
		hints.append(subject)
	hints.append("Acerto: +%d pontos" % question_points)
	hints.append("Erro: −%d pontos" % wrong_penalty)
	question_hint_label.text = "  ·  ".join(hints)

	for index in answer_buttons.size():
		var button := answer_buttons[index]
		if index < order.size():
			var text_label := button.get_node("Content").get_child(0).get_child(1).get_node("Text") as Label
			text_label.text = str(options[order[index]])
			button.tooltip_text = "Alternativa %s" % ANSWER_SLOT_LABELS[index]
			button.show()
		else:
			button.hide()
		_style_answer(button, "idle")
		button.disabled = false

	ScreenKit.set_status(result_box, "")
	ScreenKit.set_status(sync_box, "")
	continue_button.hide()
	retry_button.hide()
	skip_button.hide()
	question_scroll.scroll_vertical = 0
	_show_dialog()
	_start_question_timer(_get_question_time_limit(question))


func _cancel_unavailable_challenge() -> void:
	_set_turn_state(TurnState.RETURNING_FROM_CHALLENGE)
	_show_feedback("Não há pergunta de desafio disponível. Voltando para a casa anterior.", UITheme.STATUS_WARNING)
	if player != null:
		await player.move_to_house(_get_challenge_return_house())
	_finalize_turn()


func _get_question_time_limit(question: Dictionary) -> int:
	var configured_limit := int(question.get("time_limit", 0))
	return configured_limit if configured_limit > 0 else DEFAULT_QUESTION_TIME_LIMIT


func _show_dialog() -> void:
	dialog_root.show()
	answering_locked = false
	_layout_dialog()
	_relayout_dialog_deferred()
	for button in answer_buttons:
		if button.visible:
			button.grab_focus.call_deferred()
			break


func _hide_dialog() -> void:
	_stop_question_timer()
	dialog_root.hide()
	answering_locked = false


func _start_question_timer(time_limit: int) -> void:
	question_time_limit = maxi(time_limit, 1)
	question_time_left = float(question_time_limit)
	question_timer_color_state = -1
	question_timer_running = true
	_update_question_timer_visual(question_time_left)


func _stop_question_timer() -> void:
	question_timer_running = false


func _update_question_timer_visual(remaining_seconds: float) -> void:
	timer_label.text = "%d s" % ceili(remaining_seconds)
	timer_bar.max_value = float(question_time_limit)
	timer_bar.value = remaining_seconds
	var color_state := 2 if remaining_seconds <= QUESTION_TIMER_DANGER_SECONDS else (1 if remaining_seconds <= QUESTION_TIMER_WARNING_SECONDS else 0)
	if color_state == question_timer_color_state:
		return
	question_timer_color_state = color_state
	var timer_color := UITheme.STATUS_ERROR if color_state == 2 else (UITheme.STATUS_WARNING if color_state == 1 else UITheme.FOREST_LIGHT)
	timer_label.add_theme_color_override("font_color", timer_color if color_state > 0 else UITheme.INK)
	timer_icon.texture = Icons.texture("clock", 40, timer_color if color_state > 0 else UITheme.INK)
	timer_bar.add_theme_stylebox_override("fill", UITheme.make_pill_style(timer_color, Color(0, 0, 0, 0), 0, 0))


func _on_question_timeout() -> void:
	if answering_locked or not dialog_root.visible or turn_state != TurnState.SHOWING_QUESTION:
		return
	timer_label.text = "0 s"
	_lock_and_resolve(-1, false, true)


func _on_answer_button_pressed(answer_slot: int) -> void:
	if turn_state != TurnState.SHOWING_QUESTION or not dialog_root.visible or answering_locked:
		return
	var original_option_index := -1
	if answer_slot >= 0 and answer_slot < pending_option_order.size():
		original_option_index = pending_option_order[answer_slot]
	_lock_and_resolve(answer_slot, answer_slot == pending_correct_index, false, original_option_index)


func _lock_and_resolve(slot: int, correct: bool, timed_out: bool, original_option_index: int = -1) -> void:
	# 1) trava as alternativas e mostra qual foi escolhida e qual era a certa.
	answering_locked = true
	_stop_question_timer()
	pending_selected_slot = slot
	pending_correct = correct
	pending_original_option = original_option_index
	for index in answer_buttons.size():
		var button := answer_buttons[index]
		if not button.visible:
			continue
		button.disabled = true
		if index == slot:
			_style_answer(button, "correct" if correct else "wrong")
		elif index == pending_correct_index:
			_style_answer(button, "reveal")
		else:
			_style_answer(button, "dimmed")

	# 2) pontuacao local (mesma regra de antes) e mensagem de resultado.
	var score_delta := GameState.register_answer(correct, pending_target_house)
	var points_text := "%+d pontos" % score_delta
	points_text = points_text.replace("-", "−")
	var correct_letter := ANSWER_SLOT_LABELS[clampi(pending_correct_index, 0, 3)]
	var message := ""
	if timed_out:
		message = "Tempo esgotado. %s. A resposta certa era a %s." % [points_text, correct_letter]
	elif correct:
		message = "Resposta certa! %s." % points_text
	else:
		message = "Não foi dessa vez. %s. A resposta certa era a %s." % [points_text, correct_letter]
	if correct and not pending_is_challenge:
		message += " Você avança até a casa %d." % pending_target_house
	elif correct and pending_is_challenge:
		message += " Desafio vencido: você fica na casa %d." % pending_target_house
	elif pending_is_challenge:
		message += " Você volta %d %s." % [current_roll, _plural_casas(current_roll)]
	else:
		message += " Você continua na casa %d." % GameState.current_house
	ScreenKit.set_status(result_box, message, UITheme.STATUS_SUCCESS if correct else UITheme.STATUS_ERROR)
	if correct:
		AudioManager.play_correct_sfx()
	else:
		AudioManager.play_wrong_sfx()
	GameState.last_feedback = message
	_refresh_hud()
	_relayout_dialog_deferred()

	# 3) registro no servidor. Desafio errado registra depois de voltar (ordem original).
	if pending_is_challenge and not correct:
		sync_state = SyncState.DEFERRED
		ScreenKit.set_status(sync_box, "Sua resposta será registrada assim que o peão voltar.", UITheme.STATUS_INFO)
		_show_continue()
		return
	await _submit_from_dialog()


func _submit_from_dialog() -> void:
	sync_state = SyncState.PENDING
	continue_button.hide()
	retry_button.hide()
	skip_button.hide()
	ScreenKit.set_status(sync_box, "Registrando sua resposta…", UITheme.STATUS_INFO)
	_relayout_dialog_deferred()
	var response: Dictionary = await GameState.submit_answer_result(pending_correct, pending_target_house, pending_original_option)
	if not is_inside_tree():
		return
	_refresh_hud()
	if response.get("ok", false):
		sync_state = SyncState.OK
		ScreenKit.set_status(sync_box, "Resposta registrada.", UITheme.STATUS_SUCCESS)
		call_deferred("_refresh_room_players_after_answer")
		_show_continue()
	else:
		sync_state = SyncState.FAILED
		ScreenKit.set_status(sync_box, "Sem conexão com o servidor: sua resposta ainda não foi registrada. Verifique a internet e toque em Tentar novamente. Se continuar sem registrar, os pontos desta resposta não contam.", UITheme.STATUS_ERROR)
		continue_button.hide()
		retry_button.show()
		skip_button.show()
		retry_button.grab_focus.call_deferred()
	_relayout_dialog_deferred()


func _show_continue() -> void:
	continue_button.show()
	continue_button.grab_focus.call_deferred()
	_relayout_dialog_deferred()


func _on_retry_sync_pressed() -> void:
	if sync_state == SyncState.FAILED:
		await _submit_from_dialog()


func _on_skip_sync_pressed() -> void:
	if sync_state != SyncState.FAILED:
		return
	sync_state = SyncState.SKIPPED
	_on_continue_pressed()


func _on_continue_pressed() -> void:
	# 4) fecha a pergunta e executa o movimento conforme a regra original.
	if sync_state == SyncState.PENDING or sync_state == SyncState.FAILED:
		return
	_hide_dialog()
	_show_feedback(GameState.last_feedback, UITheme.STATUS_SUCCESS if pending_correct else UITheme.STATUS_ERROR)
	if pending_is_challenge and not pending_correct:
		_set_turn_state(TurnState.RETURNING_FROM_CHALLENGE)
		if player != null:
			await player.move_to_house(_get_challenge_return_house())
		await _submit_from_dock()
		return
	if pending_correct and not pending_is_challenge:
		_set_turn_state(TurnState.MOVING_PLAYER)
		if player != null:
			await player.move_to_house(pending_target_house)
		return
	_refresh_hud()
	_finalize_turn()


func _submit_from_dock() -> void:
	# Registro apos voltar da casa-desafio, com estado e nova tentativa no painel do dado.
	_set_turn_state(TurnState.SYNCING)
	_dock_sync_action = "answer"
	dock_sync_row.visible = false
	_show_feedback("Registrando sua resposta…", UITheme.STATUS_INFO)
	var response: Dictionary = await GameState.submit_answer_result(false, pending_target_house, pending_original_option)
	if not is_inside_tree():
		return
	_refresh_hud()
	if response.get("ok", false):
		call_deferred("_refresh_room_players_after_answer")
		_show_feedback("Resposta registrada. Você voltou para a casa %d." % GameState.current_house, UITheme.STATUS_SUCCESS)
		_finalize_turn()
	else:
		_show_dock_sync_failure("Sem conexão: sua resposta ainda não foi registrada. Tente novamente quando a internet voltar.")


func _show_dock_sync_failure(message: String) -> void:
	_show_feedback(message, UITheme.STATUS_ERROR)
	_set_roll_status("Não registrado", UITheme.STATUS_ERROR)
	dock_sync_row.visible = true
	dock_skip_button.text = "Ver resultado" if _dock_sync_action == "finish" else "Continuar sem registrar"
	dock_retry_button.grab_focus.call_deferred()
	call_deferred("_update_viewport_layout")


func _on_dock_retry_pressed() -> void:
	dock_sync_row.visible = false
	if _dock_sync_action == "finish":
		await _finish_and_show_result()
	else:
		await _submit_from_dock()


func _on_dock_skip_pressed() -> void:
	dock_sync_row.visible = false
	call_deferred("_update_viewport_layout")
	if _dock_sync_action == "finish":
		get_tree().change_scene_to_file.call_deferred("res://scene/end_game_screen.tscn")
		return
	_show_feedback("Resposta não registrada. Os pontos desta jogada não contam.", UITheme.STATUS_WARNING)
	_finalize_turn()


func _on_step_reached(house_index: int) -> void:
	GameState.update_progress(house_index)
	board.set_current_house(house_index)
	_refresh_hud()
	AudioManager.play_move_sfx()


func _on_movement_finished() -> void:
	board.set_current_house(GameState.current_house)
	if turn_state == TurnState.MOVING_PLAYER:
		_finalize_turn()


func _finalize_turn() -> void:
	current_roll = 0
	answering_locked = false
	pending_is_challenge = false
	pending_start_house = GameState.current_house
	GameState.current_question.clear()
	_refresh_hud()
	if GameState.current_house >= TOTAL_CASAS:
		GameState.finish_session(true)
		await _finish_and_show_result()
		return
	_set_turn_state(TurnState.WAITING_ROLL)
	if not dock_sync_row.visible:
		_show_feedback("Você está na casa %d. Role o dado para seguir." % GameState.current_house, UITheme.STATUS_INFO)
	call_deferred("_update_viewport_layout")


func _finish_and_show_result() -> void:
	_set_turn_state(TurnState.SYNCING)
	_dock_sync_action = "finish"
	_show_feedback("Você chegou ao topo! Registrando o fim da partida…", UITheme.STATUS_SUCCESS)
	var response: Dictionary = await GameState.sync_finished_session(true)
	if not is_inside_tree():
		return
	if response.get("ok", false):
		get_tree().change_scene_to_file.call_deferred("res://scene/end_game_screen.tscn")
	else:
		_show_dock_sync_failure("Sem conexão: o fim da partida ainda não foi registrado.")


func _show_feedback(text_value: String, _color_value: Color) -> void:
	feedback_label.text = text_value


func _refresh_hud() -> void:
	player_label.text = GameState.player_name if not GameState.player_name.is_empty() else "Aluno"
	room_label.text = "Sala %s" % (GameState.room_code.to_upper() if not GameState.room_code.is_empty() else "—")
	house_chip.text = ("Casa %d/%d" % [GameState.current_house, TOTAL_CASAS]) if hud_compact else ("%d de %d" % [GameState.current_house, TOTAL_CASAS])
	var level := GameState.get_level_for_house(GameState.current_house)
	level_chip.text = ("Nível %d" % level) if hud_compact else ("Nível %d · %s" % [level, UITheme.level_name(level)])
	if level_dot != null:
		level_dot.texture = Icons.texture("dot", 28, UITheme.level_color(level))
	score_chip.text = ("%s pts" % _format_hud_number(GameState.score)) if hud_compact else _format_hud_number(GameState.score)
	accuracy_chip.text = "%d%%" % GameState.get_accuracy_percent()


func _format_hud_number(value: int) -> String:
	var digits := str(absi(value))
	var formatted := ""
	while digits.length() > 3:
		formatted = ".%s%s" % [digits.right(3), formatted]
		digits = digits.left(digits.length() - 3)
	formatted = digits + formatted
	return "−%s" % formatted if value < 0 else formatted


func _notification(what: int) -> void:
	# Fechar a janela encerra apenas o estado local; nao finaliza a partida na API.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.finish_session(false)
