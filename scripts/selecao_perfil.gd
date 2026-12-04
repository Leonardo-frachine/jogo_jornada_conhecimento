extends Control

# Tela inicial: apresenta o jogo e separa os fluxos de aluno e professor.
# As duas entradas sao a acao principal; "Instalar jogo" aparece como acao
# secundaria somente quando o navegador oferece a instalacao.
const LOGO_TEXTURE := preload("res://imagens/logo_jogo/logo_jogo.png")
const STUDENT_ICON := preload("res://imagens/icons/perfil_aluno.png")
const TEACHER_ICON := preload("res://imagens/icons/perfil_professor.png")
const LOGO_BACKGROUND := Color("4a4540")

var layout_box: BoxContainer
var hero_panel: PanelContainer
var logo: TextureRect
var titulo: Label
var eyebrow: Label
var subtitulo: Label
var botao_aluno: Button
var botao_professor: Button
var botao_instalar: Button
var ios_hint: PanelContainer
var install_timer: Timer


func _ready() -> void:
	# Menu principal nao pausa arvore e inicia a trilha sonora de navegacao.
	SettingsManager.pause_tree_when_open = false
	SettingsManager.close_menu()
	AudioManager.play_menu_music()
	_build_ui()
	_update_responsive_layout()
	_refresh_install_offer()
	botao_aluno.grab_focus()
	# O navegador pode liberar a instalacao alguns segundos depois de abrir a pagina.
	install_timer = Timer.new()
	install_timer.wait_time = 1.0
	install_timer.autostart = true
	install_timer.timeout.connect(_refresh_install_offer)
	add_child(install_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and layout_box != null:
		_update_responsive_layout()


func _build_ui() -> void:
	ScreenKit.add_backdrop(self)
	var page := ScreenKit.scroll_page(self, 980.0)
	move_child($BotaoConfiguracao, get_child_count() - 1)

	layout_box = BoxContainer.new()
	layout_box.add_theme_constant_override("separation", UITheme.SPACE_XL)
	page["column"].add_child(layout_box)

	# Placa da marca: o logo original sobre fundo escuro do proprio arquivo.
	hero_panel = PanelContainer.new()
	hero_panel.add_theme_stylebox_override("panel", UITheme._make_surface_style(LOGO_BACKGROUND, Color(0, 0, 0, 0), 0, UITheme.RADIUS_L, 8, 8, Color(0.11, 0.09, 0.04, 0.18), 12))
	hero_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo = TextureRect.new()
	logo.texture = LOGO_TEXTURE
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_panel.add_child(logo)
	layout_box.add_child(hero_panel)

	var actions := ScreenKit.vbox(UITheme.SPACE_L)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout_box.add_child(actions)

	eyebrow = Label.new()
	eyebrow.text = "Expedição pelo conhecimento"
	UITheme.apply_eyebrow(eyebrow)
	actions.add_child(eyebrow)

	titulo = Label.new()
	titulo.text = "Pronto para a jornada?"
	UITheme.apply_title(titulo, UITheme.TEXT_DISPLAY)
	actions.add_child(titulo)

	subtitulo = Label.new()
	subtitulo.text = "Role o dado, responda às perguntas da sua turma e avance pelas 28 casas até o topo."
	UITheme.apply_subtitle(subtitulo, UITheme.TEXT_BODY_L)
	actions.add_child(subtitulo)

	actions.add_child(ScreenKit.spacer(4))
	botao_aluno = _make_entry_button("Entrar como aluno", STUDENT_ICON, UITheme.BUTTON_PRIMARY)
	botao_aluno.pressed.connect(_on_botao_aluno_pressed)
	actions.add_child(botao_aluno)

	botao_professor = _make_entry_button("Entrar como professor", TEACHER_ICON, UITheme.BUTTON_SECONDARY)
	botao_professor.pressed.connect(_on_botao_professor_pressed)
	actions.add_child(botao_professor)

	botao_instalar = UITheme.make_button("Instalar jogo", UITheme.BUTTON_GHOST, UITheme.TEXT_BODY)
	Icons.set_button_icon(botao_instalar, "download", UITheme.FOREST)
	botao_instalar.tooltip_text = "Adiciona um atalho que abre o jogo em janela própria"
	botao_instalar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_instalar.visible = false
	botao_instalar.pressed.connect(_on_botao_instalar_pressed)
	actions.add_child(botao_instalar)

	ios_hint = ScreenKit.status_box("Para instalar no iPhone ou iPad: toque em Compartilhar e depois em Adicionar à Tela de Início.", UITheme.STATUS_INFO)
	ios_hint.visible = false
	actions.add_child(ios_hint)

	# Ordem de foco coerente: aluno -> professor -> instalar -> configuracoes.
	botao_aluno.focus_neighbor_bottom = botao_aluno.get_path_to(botao_professor)
	botao_professor.focus_neighbor_top = botao_professor.get_path_to(botao_aluno)


func _make_entry_button(text: String, icon: Texture2D, variant: String) -> Button:
	var button := UITheme.make_button(text, variant, UITheme.TEXT_TITLE_S)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 36)
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button


func _update_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	# Paisagem larga: logo e acoes lado a lado. Retrato/estreito: empilhados.
	var side_by_side := viewport_size.x >= 820.0 and viewport_size.x > viewport_size.y
	layout_box.vertical = not side_by_side
	var column_width := minf(980.0, viewport_size.x - 32.0)
	if side_by_side:
		var hero_width := column_width * 0.5
		hero_panel.custom_minimum_size = Vector2(hero_width, clampf(hero_width * 0.66, 260.0, viewport_size.y - 140.0))
	else:
		# No celular o logo fica menor para as duas entradas aparecerem sem rolar.
		var hero_height := clampf(column_width * 0.5, 150.0, minf(320.0, viewport_size.y * 0.3))
		hero_panel.custom_minimum_size = Vector2(0, hero_height)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side_by_side else HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.horizontal_alignment = titulo.horizontal_alignment
	eyebrow.horizontal_alignment = titulo.horizontal_alignment
	UITheme.apply_title(titulo, UITheme.TEXT_DISPLAY if viewport_size.x >= 480.0 else UITheme.TEXT_TITLE)


func _refresh_install_offer() -> void:
	# Aberto pelo icone instalado: nenhum convite de instalacao.
	if PwaBridge.is_standalone():
		botao_instalar.visible = false
		ios_hint.visible = false
		if install_timer != null:
			install_timer.stop()
		return
	botao_instalar.visible = PwaBridge.can_install()
	ios_hint.visible = PwaBridge.needs_ios_hint()


func _on_botao_instalar_pressed() -> void:
	PwaBridge.prompt_install()


func _on_botao_aluno_pressed() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scene/tela_inicial.tscn")


func _on_botao_professor_pressed() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scene/acesso_professor.tscn")
