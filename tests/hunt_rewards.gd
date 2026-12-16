extends Node
# Measure actual per-item merchant quotes, not face value or auction windfalls.
const SAMPLES := 512
var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		if failures<=8: push_error(reason)

func value(bag: GridInventory) -> int:
	var cash := 0
	for item: ItemInstance in bag.items:
		check(not item.searched and item.raid_count==item.count,"Only searchable physical finds")
		item.searched=true
		cash+=maxi(0,GameState.merchant_buyback_price(item.def_id,"smith",item))*item.count
	return cash

func _ready() -> void:
	GameState.reset_new_game()
	GameState.day=45
	GameState.patron_seed=11246
	var raid := AbyssRaidScene.new()
	for kind in AbyssRaidScene.BOSS_RED_REWARDS:
		var arena := AbyssRaidScene.BOSS_GATES[kind][1].instantiate() as BossArena
		var depth := arena.depth
		arena.free()
		GameState.raid_route=["","shallow","crypt","abyss"][depth]
		var rng := RandomNumberGenerator.new()
		var terrain := RandomNumberGenerator.new()
		var rolls := RandomNumberGenerator.new()
		rng.seed=411
		terrain.seed=890
		rolls.seed=901
		var red: String=AbyssRaidScene.BOSS_RED_REWARDS[kind]
		var pool: Array=AbyssRaidScene.TROPHY_POOLS[kind]
		for id in pool:
			check(ItemDB.get_item(id).get("cat")=="loot","Unknown collectible "+id)
		var first := raid._boss_spoils(kind,rng,depth,1.)
		check(first.count_def(red)==1 and pool.all(func(id): return first.count_def(id)==0),"First kill unchanged")
		GameState.discovered_mobs[kind]=true
		var hunts := 0
		var boxes := 0
		var jackpots := 0
		var wins := 0
		for n in SAMPLES:
			var chest := GridInventory.new(6,4)
			raid._stock_container(chest,terrain,rolls,"high","",depth,depth)
			var drop := raid._boss_spoils(kind,rng,depth,1.)
			check(pool.filter(func(id): return drop.count_def(id)==1).size()==(3 if kind=="mini_crimson_duke" else (2 if depth==3 else 1)),"Missing or duplicate trophy")
			var hunt := value(drop)
			var box := value(chest)
			hunts+=hunt
			boxes+=box
			if hunt>box: wins+=1
			jackpots+=drop.count_def(red)
		print("REPEAT ",kind," n=",SAMPLES," merchant=",hunts/SAMPLES," high=",boxes/SAMPLES," wins=",wins," reds=",jackpots)
		check(jackpots>0 and jackpots<SAMPLES and hunts>boxes*1.15,"Repeat reward margin "+kind)
	raid.free()
	print("HUNT REWARDS | ",failures," failures")
	get_tree().quit(int(failures>0))
