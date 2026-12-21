extends Control
# Sibling of content_root so flips and fading never affect the response cue.
var choice := 0
var marks: Array = []
var glyphs: Label
var wrong := -1

func show_cue(label: Label, answer: int, indices: Array, mistake: int) -> void:
	glyphs = label
	choice = answer
	marks = indices
	wrong = mistake
	visible = true
	queue_redraw()


func _draw() -> void:
	var unit := clampf(minf(size.x, size.y) * 0.078, 12.0, 30.0)
	var mid := Vector2(size.x * 0.5, size.y * 0.86)
	var stroke := maxf(2.0, unit * 0.10)
	for side in [1, 2]:
		var center := mid + Vector2((-0.88 if side == 1 else 0.88) * unit, 0)
		var box := Rect2(center - Vector2(0.7, 0.45) * unit, Vector2(1.4, 0.9) * unit)
		draw_rect(box, Color.WHITE if side == choice else Color(0.62,0.62,0.62), side == choice, stroke)
		if choice == 0 or wrong == side:
			draw_line(box.position, box.end, Color.WHITE, stroke)
			draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), Color.WHITE, stroke)
	if marks.is_empty():
		return
	var f := glyphs.get_theme_font("font")
	var px := glyphs.get_theme_font_size("font_size")
	var text := glyphs.text
	var left := (size.x - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5
	var y := maxf(size.y * 0.20, (size.y - px * 1.18) * 0.5)
	for i in marks:
		var x := left + f.get_string_size(text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var width := f.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_line(Vector2(x + width*0.12,y), Vector2(x + width*0.88,y), Color.WHITE, stroke)
