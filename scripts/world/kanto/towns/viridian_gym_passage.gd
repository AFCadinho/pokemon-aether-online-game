@tool
extends Node2D

# Keep the closed wall in the imported gym intact for the eventual story reveal.
func _draw() -> void:
	draw_rect(Rect2(0, 0, 96, 64), Color("624937"))
	draw_rect(Rect2(2, 2, 92, 62), Color("d3b483"))
	draw_rect(Rect2(6, 6, 84, 58), Color("89674c"))
	draw_rect(Rect2(8, 8, 80, 56), Color("211b20"))
	for step in range(5):
		var inset := 16 - step * 2
		var tread := Rect2(inset, 34 + step * 6, 96 - inset * 2, 6)
		var shade := Color("43383a").lerp(Color("ac9680"), step / 4.0)
		draw_rect(tread, shade.darkened(0.35))
		tread.size.y = 3
		draw_rect(tread, shade)
