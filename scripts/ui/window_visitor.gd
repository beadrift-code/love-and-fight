extends Node2D
## A single cutout per visitor. Hands land on the same sill regardless of age or hat.
const SHEETS := [
	preload("res://assets/sprites/auction/rain/visitors_01.png"),
	preload("res://assets/sprites/auction/rain/visitors_02.png"),
	preload("res://assets/sprites/auction/rain/visitors_03.png"),
	preload("res://assets/sprites/auction/rain/visitors_04.png"),
	preload("res://assets/sprites/auction/rain/visitors_05.png"),
	preload("res://assets/sprites/auction/rain/visitors_06.png"),
]
const GUTTERS := [[512,1022],[516,1024],[512,1020],[516,1021],[501,1024],[512,1023]]
const BASES := [487,490,485,490,486,497,497,488,497,495,494,496,501,498,498,497,492,496,
	505,506,506,499,495,490,486,486,486,493,491,493,498,486,498,495,484,484]
const SHORT := {3:138,10:122,16:113,22:128,27:141,31:120}
var portrait := -1


func dress(person: Dictionary) -> void:
	var next := clampi(int(person.get("portrait",person.get("face",0))),0,BASES.size()-1)
	if next == portrait: return
	portrait = next
	queue_redraw()


func _draw() -> void:
	if portrait < 0: return
	var page := portrait / 6
	var col := portrait % 3
	var row := (portrait / 3) % 2
	var edges := [0,512,1024,1536] if row==0 else [0,GUTTERS[page][0],GUTTERS[page][1],1536]
	var source := Rect2(edges[col],row*512,edges[col+1]-edges[col],512)
	var k := float(SHORT.get(portrait,151)) * 1.10 / 512.0
	var rect := Rect2(-roundf(source.size.x*k*0.5),-roundf(BASES[portrait]*k),roundf(source.size.x*k),roundf(512*k))
	draw_texture_rect_region(SHEETS[page],rect,source)
