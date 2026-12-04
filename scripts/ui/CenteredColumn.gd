@tool
extends Container
class_name CenteredColumn

# Coluna centralizada com largura maxima: ocupa a tela toda no celular e fica
# confortavel para leitura no desktop. Usada dentro de ScrollContainer.

@export var max_width := 560.0:
	set(value):
		max_width = value
		queue_sort()
@export var side_margin := 16.0:
	set(value):
		side_margin = value
		queue_sort()
@export var center_vertically := true:
	set(value):
		center_vertically = value
		queue_sort()
@export var top_margin := 16.0:
	set(value):
		top_margin = value
		update_minimum_size()
		queue_sort()
@export var bottom_margin := 16.0:
	set(value):
		bottom_margin = value
		update_minimum_size()
		queue_sort()


func _get_minimum_size() -> Vector2:
	var minimum := Vector2.ZERO
	for child in get_children():
		if child is Control and (child as Control).visible and not (child as Control).top_level:
			minimum = minimum.max((child as Control).get_combined_minimum_size())
	return Vector2(0.0, minimum.y + top_margin + bottom_margin)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var width := maxf(0.0, minf(max_width, size.x - side_margin * 2.0))
	for child in get_children():
		if not child is Control or not (child as Control).visible:
			continue
		var control := child as Control
		var height := control.get_combined_minimum_size().y
		var top := top_margin
		if center_vertically:
			top = maxf(top_margin, top_margin + (size.y - top_margin - bottom_margin - height) * 0.5)
		fit_child_in_rect(control, Rect2(Vector2((size.x - width) * 0.5, top), Vector2(width, height)))
