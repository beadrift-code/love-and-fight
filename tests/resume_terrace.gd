extends "res://tests/season_pressure.gd"
## Day 57 was saved after trading, before restocking. Don't repeat any sales.
const Terrace := preload("res://scripts/data/estate_terrace.gd")


func _run() -> void:
	bill_day=60
	await super._run()


func _start_balance() -> void:
	wallet=GameState.gold
	verify(skilled and GameState.day==57 and GameState.patron_seed==104729*(series+1),"archived film save")
	verify(Terrace.book().is_empty() and GameState.last_raid_report.is_empty(),"before the terrace")


func _day_loop() -> void:
	if GameState.day!=57:
		await super._day_loop()
		return
	journal.day=57
	seed(8329+57+series*47)
	daily={"day":57,"open":wallet,"goods":0,"auction":0,"lots":0,"unsold":0,"counter":0,"restock":0,
		"bounty":0,"repair":0,"entry":0,"exit":0,"tax":0,"paid":0,"relief":0,"short":0,"used":{},"bought":{},
		"scavenged":{},"hits":0,"damage":0,"wear":0.0,"foes":[],"found":0,"boxes":0,"lost":0,"lost_units":{},"market":{}}
	for key in Terrace.IDS:
		var q := Terrace.quote(key)
		if q.ok:
			verify(Terrace.commission(key).is_empty(),"build from the film checkpoint")
			_book("terrace",-int(q.cost))
	if not stopping: await _sortie(57)
