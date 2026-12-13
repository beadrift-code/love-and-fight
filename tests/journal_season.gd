extends "res://tests/third_season.gd"
## Same estate and market strategy as the season-four control. Only collect work
## actually completed, choose one available survey, and never fabricate stock.
const Book := preload("res://scripts/data/lord_journal.gd")


func _trade() -> void:
	_review()
	super._trade()


func _development() -> void:
	super._development()
	if stopping: return
	_review()
	for key: String in ["smith","alchemy","furniture","steward","vivian","survey"]:
		if Book.done(key) or Book.locked(key)!="" or Book.ready(key): continue
		if Book.target_site(Book.record(key)[0],key)<0: continue
		if Book.tracking()!=key: verify(Book.pin(key)=="","pin an available lead")
		break
	daily.renown=Book.renown()
	daily.track=Book.tracking()


func _review() -> void:
	for key: String in Book.PATHS:
		if not Book.ready(key): continue
		var op: String=Book.record(key)[0]
		if op.begins_with("hand:"):
			var id := op.get_slice(":",1)
			if Book.stock(id,99)<int(Book.record(key)[1])+1: continue
		var old := Book.token(key)
		verify(Book.collect(key,old,"home")=="" and GameState.gold==wallet and not stopping,"no gift of money "+old)
		if stopping: return
		print("CHAPTER ",GameState.day," ",old)
	for key: String in GameState.contracts:
		if not Book.ready(key) or GameState.contracts[key].qtype=="delivery": continue
		verify(Book.collect(key,Book.token(key))=="" and GameState.gold==wallet,"keep counter credit separate "+key)
