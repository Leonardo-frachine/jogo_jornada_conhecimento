extends Node2D
class_name BoardView

# Desenha o tabuleiro de 28 casas como uma trilha em serpentina:
# - paisagem: 7 colunas x 4 fileiras (cada fileira e uma faixa de dificuldade);
# - retrato: 4 colunas x 7 fileiras, com casas grandes o bastante para ler o numero.
# O inicio fica embaixo e a chegada no topo ("subir a montanha"). Setas entre as
# casas mostram o sentido. Quando o tabuleiro nao cabe sem encolher demais,
# ele mantem o tamanho minimo e a camera acompanha o peao.

const TOTAL_CASAS := 28
const CHALLENGE_HOUSES: Array[int] = [5, 10, 15, 20, 25]
const MIN_TILE := 56.0
const MAX_TILE := 124.0
const GAP_RATIO := 0.26

var positions: Array[Vector2] = []
var tile_size := 96.0
var board_rect := Rect2()
var columns := 7
var rows := 4
var current_house := 1
var overflow := false

var _brand_font: Font = UITheme.FONT_RESOURCE
var _body_font: Font = ThemeDB.fallback_font
var _star: Texture2D
var _flag: Texture2D
var _arrow_cache := {}


func configure(view_rect: Rect2) -> void:
	# Escolhe a grade (7x4 ou 4x7) que deixa as casas maiores na area livre (fora do HUD).
	var pad := 12.0
	var fit_wide := _fit_tile(view_rect.size, 7, 4, pad)
	var fit_tall := _fit_tile(view_rect.size, 4, 7, pad)
	var landscape := fit_wide >= fit_tall
	columns = 7 if landscape else 4
	rows = 4 if landscape else 7
	var width_units := float(columns) + GAP_RATIO * float(columns - 1)
	var height_units := float(rows) + GAP_RATIO * float(rows - 1)
	var fit := maxf(fit_wide, fit_tall)
	tile_size = clampf(fit, MIN_TILE, MAX_TILE)
	overflow = fit < MIN_TILE
	var gap := tile_size * GAP_RATIO
	var board_size := Vector2(width_units, height_units) * tile_size
	# Centraliza na area livre; se nao couber, alinha ao topo e a camera acompanha.
	var origin := view_rect.position + (view_rect.size - board_size) * 0.5
	if board_size.x > view_rect.size.x:
		origin.x = view_rect.position.x + pad
	if board_size.y > view_rect.size.y:
		origin.y = view_rect.position.y + pad
	board_rect = Rect2(origin, board_size)
	positions.clear()
	for index in TOTAL_CASAS:
		var row := index / columns
		var column := index % columns
		# Fileiras impares voltam no sentido contrario (serpentina).
		if row % 2 == 1:
			column = columns - 1 - column
		var x := origin.x + float(column) * (tile_size + gap) + tile_size * 0.5
		# Fileira 0 fica embaixo: o caminho sobe ate a chegada.
		var y := origin.y + board_size.y - (float(row) * (tile_size + gap) + tile_size * 0.5)
		positions.append(Vector2(x, y))
	var icon_px := int(clampf(tile_size * 0.3, 16.0, 40.0)) * 2
	_star = Icons.texture("star", icon_px, Color("8a5d08"))
	_flag = Icons.texture("flag", icon_px, UITheme.INK)
	queue_redraw()


func _fit_tile(area: Vector2, cols: int, row_count: int, pad: float) -> float:
	var width_units := float(cols) + GAP_RATIO * float(cols - 1)
	var height_units := float(row_count) + GAP_RATIO * float(row_count - 1)
	return minf((area.x - pad * 2.0) / width_units, (area.y - pad * 2.0) / height_units)


func get_positions() -> Array[Vector2]:
	return positions.duplicate()


func set_current_house(house: int) -> void:
	if house == current_house:
		return
	current_house = clampi(house, 1, TOTAL_CASAS)
	queue_redraw()


func level_for_house(house: int) -> int:
	return clampi((house - 1) / 7 + 1, 1, 4)


func _draw() -> void:
	if positions.size() < TOTAL_CASAS:
		return
	_draw_road()
	for index in TOTAL_CASAS:
		_draw_tile(index + 1, positions[index])


func _draw_road() -> void:
	# Estrada de terra ligando as casas, com borda escura para contraste no papel.
	var road_width := tile_size * 0.34
	var points := PackedVector2Array(positions)
	draw_polyline(points, Color(0.42, 0.33, 0.18, 0.35), road_width + 6.0, true)
	draw_polyline(points, Color("ead9b0"), road_width, true)
	# Setas no meio de cada ligacao mostram o sentido da jornada.
	var arrow_size := clampf(tile_size * 0.16, 9.0, 18.0)
	for index in TOTAL_CASAS - 1:
		var from := positions[index]
		var to := positions[index + 1]
		var middle := (from + to) * 0.5
		var direction := (to - from).normalized()
		var normal := Vector2(-direction.y, direction.x)
		var tip := middle + direction * arrow_size * 0.6
		var base := middle - direction * arrow_size * 0.6
		draw_colored_polygon(PackedVector2Array([tip, base + normal * arrow_size * 0.6, base - normal * arrow_size * 0.6]), Color(0.36, 0.27, 0.12, 0.85))


func _draw_tile(house: int, center: Vector2) -> void:
	var level := level_for_house(house)
	var band := UITheme.level_color(level)
	var is_challenge := CHALLENGE_HOUSES.has(house)
	var is_start := house == 1
	var is_finish := house == TOTAL_CASAS
	var is_current := house == current_house
	var rect := Rect2(center - Vector2.ONE * tile_size * 0.5, Vector2.ONE * tile_size)
	var radius := int(tile_size * 0.2)

	if is_current:
		# Anel dourado largo: a casa do jogador e reconhecivel de longe.
		var halo := StyleBoxFlat.new()
		halo.bg_color = Color(UITheme.SUN, 0.35)
		halo.border_color = UITheme.SUN_DARK
		halo.set_border_width_all(4)
		halo.set_corner_radius_all(radius + 8)
		halo.anti_aliasing = true
		draw_style_box(halo, rect.grow(8.0))

	var style := StyleBoxFlat.new()
	style.bg_color = band.lerp(Color.WHITE, 0.55 if is_challenge else 0.78)
	if is_start or is_finish:
		style.bg_color = Color("fff6dc")
	style.border_color = band.darkened(0.15)
	style.set_border_width_all(4 if is_challenge or is_start or is_finish else 3)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.2, 0.14, 0.04, 0.22)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	style.anti_aliasing = true
	draw_style_box(style, rect)
	# Faixa superior na cor do nivel reforca a dificuldade sem depender so do fundo.
	var stripe := StyleBoxFlat.new()
	stripe.bg_color = band
	stripe.corner_radius_top_left = radius
	stripe.corner_radius_top_right = radius
	stripe.anti_aliasing = true
	draw_style_box(stripe, Rect2(rect.position, Vector2(rect.size.x, maxf(6.0, tile_size * 0.1))))

	# Numero da casa no canto superior esquerdo, sempre legivel (>= 18 px).
	var number_size := int(clampf(tile_size * 0.3, 18.0, 34.0))
	var number_pos := rect.position + Vector2(tile_size * 0.1, tile_size * 0.12 + number_size)
	draw_string(_brand_font, number_pos, str(house), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, UITheme.INK)

	# Rotulo inferior: Inicio, Chegada, Desafio ou inicio de nivel.
	var caption := ""
	if is_start:
		caption = "Início"
	elif is_finish:
		caption = "Chegada"
	elif is_challenge:
		caption = "Desafio"
	elif (house - 1) % 7 == 0:
		caption = "Nível %d" % level
	if not caption.is_empty():
		var caption_size := int(clampf(tile_size * 0.15, 11.0, 17.0))
		var caption_pos := Vector2(rect.position.x, rect.end.y - tile_size * 0.1)
		draw_string(_brand_font, caption_pos, caption, HORIZONTAL_ALIGNMENT_CENTER, tile_size, caption_size, UITheme.INK)

	# Icones: estrela no desafio, bandeira na chegada.
	var icon_size := clampf(tile_size * 0.3, 16.0, 40.0)
	var icon_rect := Rect2(rect.end.x - icon_size - tile_size * 0.08, rect.position.y + tile_size * 0.14, icon_size, icon_size)
	if is_challenge and _star != null:
		draw_texture_rect(_star, icon_rect, false)
	elif is_finish and _flag != null:
		draw_texture_rect(_flag, icon_rect, false)
