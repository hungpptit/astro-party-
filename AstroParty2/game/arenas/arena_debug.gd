extends Node2D

# Replace this read-only diagnostic layer when installing the art pass.
const Director = preload("res://game/events/event_director.gd")
var director: Director

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not director or not is_instance_valid(director.arena):
		return
	var arena := director.arena
	for box in arena.obstacles:
		draw_rect(box,Color("283a58"))
		draw_rect(box,Color("99accd"),false,2)
	for p in arena.gates:
		draw_circle(p,Director.PORTAL_RADIUS,Color.CYAN,false,3)
	for rock in director.rocks:
		draw_circle(rock.pos,Director.ROCK_RADIUS,Color.ORANGE)
	var e := director.current
	if e.is_empty():
		return
	var color := Color.ORANGE if not director.active else Color.WHITE
	var ticks: int = (e.end if director.active else e.start)-director.last_tick
	var caption := "%s%s   %.1fs" % ["" if director.active else "WARNING   ",Director.TITLES[e.kind],ticks/60.0]
	draw_string(ThemeDB.fallback_font,Vector2(0,974),caption,HORIZONTAL_ALIGNMENT_CENTER,1920,26,color)
	match e.kind:
		&"debris":
			for y in e.lanes:
				draw_dashed_line(Vector2(0,y),Vector2(1920,y),color,2,24)
		&"rift":
			for p in e.points:
				draw_circle(p,Director.PORTAL_RADIUS,Color.MAGENTA if director.active else color,false,3)
		&"supply":
			if not director.active:
				for p in e.points:
					draw_circle(p,25,color,false,2)
		&"flux":
			draw_circle(e.center,Director.PULL_RADIUS,color,false,2)
		&"pressure":
			draw_circle(e.center,director.zone_radius if director.active else 320.0,color,false,2)
