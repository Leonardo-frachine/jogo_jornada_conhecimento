@tool
extends Control
class_name ExpeditionBackdrop

# Fundo de "mapa de expedicao": papel, curvas de nivel suaves e uma trilha pontilhada.
# Desenhado em codigo para ficar nitido em qualquer tela e nao pesar no download.

@export var paper := Color("f6f0e1")
@export var contour := Color(0.66, 0.58, 0.42, 0.22)
@export var trail := Color(0.12, 0.29, 0.24, 0.20)
@export var seed_value := 7


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), paper)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var reference := maxf(size.x, size.y)
	# Tres "morros" com curvas de nivel concentricas e irregulares.
	var hills := [Vector2(0.12, 0.18), Vector2(0.88, 0.80), Vector2(0.78, 0.12)]
	for hill in hills:
		var center := Vector2(hill.x * size.x, hill.y * size.y)
		var wobble: Array[float] = []
		for k in 6:
			wobble.append(rng.randf_range(-0.18, 0.18))
		for ring in range(1, 7):
			var radius := reference * 0.045 * ring
			var points := PackedVector2Array()
			for step in 49:
				var angle := TAU * float(step) / 48.0
				var offset := 1.0
				for k in wobble.size():
					offset += wobble[k] * sin(angle * float(k + 1) + float(ring) * 0.4) * 0.35
				points.append(center + Vector2(cos(angle), sin(angle) * 0.72) * radius * offset)
			draw_polyline(points, contour, 1.5, true)
	# Trilha pontilhada atravessando a tela.
	var start := Vector2(-0.05 * size.x, 0.92 * size.y)
	var control_a := Vector2(0.35 * size.x, 0.55 * size.y)
	var control_b := Vector2(0.55 * size.x, 1.05 * size.y)
	var finish := Vector2(1.05 * size.x, 0.38 * size.y)
	var previous := start
	for index in range(1, 90):
		var t := float(index) / 89.0
		var point := start.bezier_interpolate(control_a, control_b, finish, t)
		if index % 2 == 0:
			draw_line(previous, point, trail, 4.0, true)
		previous = point
