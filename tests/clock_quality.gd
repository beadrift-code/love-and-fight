extends "res://tests/market_cycle.gd"
## Full chain with actual saves, bids and settlements. Pair the three objects
## with matching exhibitors. Controls supply the parts and a known paid cost.
const Finish:=ItemInstance.Finish

func _ready()->void:
	SaveSystem.save_path="user://clock_quality_%d.json"%OS.get_process_id()
	var counts:=[0,0,0,0]
	var marks:=0
	var premium:=0
	for k in range(1,30001):
		var day:=3*(1+k%3)
		var job:=EstateBusiness.exhibit(day)
		var f:=Finish.roll(k,day,job.output)
		counts[int(f.grade)]+=1
		marks+=int(f.mark)
		premium+=Finish.bonus(f)
	print("FINISH ",counts," marks ",marks," mean bonus ",premium/30000.)
	expect(counts[1]>18700 and counts[3] in range(2110,2670) and premium<150000,"bounded premium and master frequency")
	var series:=maxi(2,int(OS.get_environment("CLOCK_SERIES")))
	for day in [63,66,69]:
		for grade in [1,2,3]:
			_series(day,grade,series)
	SaveSystem.delete_save()
	print("CLOCK | ",checks," checks | ",failures," failures")
	get_tree().quit(1 if failures else 0)


func _series(day:int,grade:int,n:int)->void:
	var job:=EstateBusiness.exhibit(day)
	var games:=0
	var gross:=0
	var net:=0
	var direct:=0
	var sold:=0
	var better:=0
	var marked:=0
	for seed_id in range(1,100000):
		var f:=Finish.roll(seed_id,day,job.output)
		if f.grade!=grade: continue
		reset(day)
		GameState.business.facilities={"clock":1}
		GameState.patron_seed=seed_id
		GameState.stash.add_item_auto(job.part,1)
		var mate:=ItemInstance.create(job.mate)
		mate.cost_basis=80
		GameState.stash.try_place_instance_auto(mate)
		expect(EstateBusiness.restore_curio(day).is_empty(),"restore")
		expect(SaveSystem.load_game(),"read back")
		var piece:=EstateBusiness.lots()[0]
		var raw:=ItemInstance.create(job.output)
		expect(piece.finish==f and not raw.can_stack_with(piece) and raw.finish.is_empty(),"physical provenance")
		expect(ItemInstance.from_dict(piece.to_dict()).finish==f and Finish.roll(seed_id,day,job.output)==f,"stable roll and item")
		expect(piece.trade_basis()==80+int(job.price) and piece.display_grade()==raw.display_grade(),"cost and collection rarity")
		var base:=EstateBusiness.valuation(piece)
		var cash:=EstateBusiness.direct_offer(piece)
		expect(base==roundi(raw.unit_value()*(1.+Finish.bonus(f)*.01)) and cash>=EstateBusiness.direct_offer(raw),"consistent quotes")
		expect(EstateBusiness.restore_curio(day)!="","no reroll")
		if games==0:
			expect(EstateBusiness.start_lot(piece,99999).is_empty(),"high reserve")
			expect(EstateBusiness.settle_lot().is_empty() and SaveSystem.load_game(),"return")
			var returned:=EstateBusiness.lots()[0]
			expect(returned.uid==piece.uid and returned.trade_basis()==piece.trade_basis() and returned.finish==f,"failed auction preserves finish and basis")
			games+=1
			continue
		var opening:=EstateBusiness.suggested_opening(piece)
		expect(EstateBusiness.start_lot(piece,opening).is_empty() and SaveSystem.load_game(),"opening")
		var a:=EstateBusiness.auction()
		expect(ItemInstance.from_dict(a.item).finish==f and int(a.direct)==cash and int(a.base)==base,"escrow")
		for i in 5:
			if EstateBusiness.next_bid(a).is_empty(): break
			expect(EstateBusiness.record_bid().is_empty(),"genuine bid")
		expect(EstateBusiness.settle_lot().is_empty() and EstateBusiness.close_session().is_empty() and SaveSystem.load_game(),"sale")
		var book:=EstateBusiness.auction_report()
		expect(book.rows[0].finish==f and book.cash==GameState.gold-2400+int(job.price),"session report")
		expect(book.profit==book.cash-int(book.basis),"earnings")
		sold+=int(book.sold)
		better+=int(book.cash>cash)
		gross+=int(book.gross)
		net+=int(book.cash)
		direct+=cash
		marked+=int(f.mark)
		games+=1
		if games>n: break
	print("SAMPLE ",day," grade ",grade," n ",n," marks ",marked," sold ",sold," above shop ",better," gross ",gross/float(n)," cash ",net/float(n)," direct ",direct/float(n))
	expect(sold>0,"sale within budget")
