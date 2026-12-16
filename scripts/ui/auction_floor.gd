extends Control
## The room is clipped independently of the ledger. Neither the moving figures
## nor the brief calls are used to decide who wins a lot.
const CROWD := preload("res://assets/sprites/auction/hall_crowd.png")
const HALL := preload("res://assets/sprites/auction/quiet_hall.png")
const LIGHT := preload("res://scripts/ui/auction_light.gdshader")
const FONT := preload("res://scripts/ui/estate_desk.gd").FONT
const CALL_TIME := 1.61
const CALL_WIDTH := 112
const COUNTS := [15,11,8]
const FRONT := Color("#05050a")
const MIDDLE := Color("#101017")
const REAR := Color("#201d24")
var murmur := AudioStreamPlayer.new()
var lighting := ShaderMaterial.new()
var room := TextureRect.new()
var people := Control.new()
var compact := false
var clock := 0.0
var calls: Array[Dictionary] = []
var next_left := true
var sale_at := -10.0


# Only fresh, persisted actions start these beats. Rebuilding a lot is silent.
enum Beat { IDLE, CONTEST, WAIT, ANSWER, HOLD, WITHDRAW, EMPTY, PREMIUM }
const WAIT_TIME := .82
const GOLD := Color("#ffda8b")
const JADE := Color("#91ffcf")
const RUST := Color("#ff8877")
const COLD := Color("#b6c2df")
const Pixels := preload("res://scripts/ui/gatehouse_pixels.gd")
var metals := Pixels.new(false)
var beat := Beat.IDLE
var beat_at := -10.
var target := 0
var extra := 0
var premium_percent := 0
var participants := 0


func _start(kind: Beat,now: float,cue: String,db: float) -> void:
	beat=kind
	beat_at=now
	if not cue.is_empty(): AudioManager.play_sfx(cue,db,.01)


func invite(now: float,amount: int) -> void:
	target=amount
	calls.clear()
	_start(Beat.WAIT,now,"sfx_auction_wait",-6)


func keep_offer(now: float) -> void:
	_start(Beat.HOLD,now,"sfx_page",-11)


func unsold(now: float,withdrawn: bool) -> void:
	calls.clear()
	if withdrawn:
		_start(Beat.WITHDRAW,now,"sfx_auction_break",-4)
	else:
		_start(Beat.EMPTY,now,"sfx_auction_empty",-7)
		AudioManager.play_sfx("sfx_unsold",-7,.02)


static func premium(a: Dictionary) -> bool:
	var slip: Dictionary=a.get("settlement",{})
	if not slip.get("sold",false): return false
	var reference:=maxi(int(a.get("base",0)),int(a.get("direct",0)))
	reference=maxi(reference,int(slip.get("basis",0)))
	var net:=int(slip.price)-int(slip.fee)-maxi(0,int(slip.get("opening",0)))
	return reference>0 and net*100>=reference*125


func close_sale(now: float,a: Dictionary) -> void:
	sale_at=now
	if premium(a):
		var direct:=int(a.get("direct",0))
		var slip:Dictionary=a.settlement
		var net:=int(slip.price)-int(slip.fee)-maxi(0,int(slip.get("opening",0)))
		premium_percent=roundi((net-direct)*100./direct) if direct>0 else 0
		_start(Beat.PREMIUM,now,"sfx_auction_gilt",-5)
	else:
		beat=Beat.IDLE


func closing(now: float) -> bool:
	match beat:
		Beat.PREMIUM: return now-beat_at<1.16
		Beat.WITHDRAW: return now-beat_at<1.06
		Beat.EMPTY: return now-beat_at<.92
	return false


func response(now: float,delta_price: int) -> void:
	extra=delta_price
	_start(Beat.ANSWER,now,"sfx_auction_answer",-5)


func contest(now: float,seats: int) -> void:
	participants=seats
	_start(Beat.CONTEST,now,"sfx_auction_rush",-8)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	lighting.shader = LIGHT
	room.material = lighting
	room.texture = HALL
	room.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for layer in [room,people]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(layer)
	people.draw.connect(_draw_floor)
	murmur.stream = preload("res://assets/audio/amb_auction_hall.ogg")
	murmur.bus = &"Ambience"
	add_child(murmur)
	visibility_changed.connect(_stop_on_exit)


func _stop_on_exit() -> void:
	if not is_visible_in_tree():
		murmur.stop()
		reset_calls()


func mix_room(delta: float, quiet: bool, report: bool) -> void:
	if not is_visible_in_tree() or AudioManager.muted:
		murmur.stop()
		return
	if not murmur.playing:
		murmur.volume_db = -50.0
		murmur.play(fposmod(clock, murmur.stream.get_length()))
	var target := -8.0
	if compact: target = -14.0
	var age_beat:=clock-beat_at
	if beat==Beat.CONTEST and age_beat<1.: target=-3.5
	if beat==Beat.ANSWER and age_beat<.8: target=-4.
	if quiet: target = -17.0
	if beat==Beat.WAIT: target=-26.0
	if beat in [Beat.WITHDRAW,Beat.EMPTY]: target=-29.
	if beat==Beat.PREMIUM and age_beat<.96: target=-5.
	if report: target = -30.0
	if not calls.is_empty():
		var age := clock-float(calls.back().time)
		target -= 5.5*(1.0-smoothstep(.11,.46,age))
	var speed := 110.0 if target < murmur.volume_db else (60.0 if murmur.volume_db < -22 else 19.0)
	murmur.volume_db = move_toward(murmur.volume_db,target,speed*delta)


func reset_calls(reset_sale := true) -> void:
	calls.clear()
	if reset_sale:
		sale_at = -10.0
		beat=Beat.IDLE
		beat_at=-10.
		lighting.set_shader_parameter("mood",Vector3.ZERO)
		lighting.set_shader_parameter("sale",0.0)
	lighting.set_shader_parameter("call_glow",0.0)
	next_left = true


func arrange(preview: bool,active: bool) -> void:
	compact = preview
	position = Vector2(190,38) if compact else Vector2(0,38)
	size = Vector2(250,150) if compact else Vector2(402,322)
	room.size = Vector2(250,224) if compact else size
	people.size = size
	if not active or preview:
		# Closing the ledger clears floating bids, but the sold cue has just begun.
		reset_calls(preview)
	people.queue_redraw()


# Sample the inspection plate on its own grid, anchored to the velvet.
# The shader needs its alpha both for the rim and for the footprint.
func mount(art: Texture2D, entered := -1.0) -> void:
	lighting.set_shader_parameter("has_lot",art != null)
	lighting.set_shader_parameter("plate",art)
	if art == null: return
	var dims := art.get_size().max(Vector2.ONE)
	var box := Vector2(106,88) if compact else Vector2(98,96)
	var fitted := (dims*minf(box.x/dims.x,box.y/dims.y)).round().max(Vector2.ONE)
	lighting.set_shader_parameter("art_size",fitted)
	lighting.set_shader_parameter("grid",room.size)
	lighting.set_shader_parameter("entered",entered)


func announce(buyer: int, amount: int, now: float) -> void:
	if compact or buyer<0 or amount<=0: return
	var number := EstateBusiness.Patrons.paddle(buyer)
	# Consecutive calls alternate sides. Keep a repeat buyer on the original side.
	var left := next_left
	for note in calls:
		if note.buyer==buyer: left=note.left
	for i in range(calls.size()-1,-1,-1):
		if calls[i].left==left: calls.remove_at(i)
	next_left = not left
	calls.append({"buyer":buyer,"amount":amount,"time":now,"left":left,
		"text":"%02d  /  "%number+GameState.format_money(amount)})
	advance(now)


func advance(now: float) -> void:
	clock = now
	while not calls.is_empty() and clock-float(calls[0].time)>=CALL_TIME:
		calls.pop_front()
	var age := clock-float(calls.back().time) if not calls.is_empty() else CALL_TIME
	var since := now-sale_at
	var sweep := smoothstep(.02,.13,since)*(1.0-smoothstep(.13,.83,since))
	lighting.set_shader_parameter("sale",0.0 if AudioManager.reduce_flash else sweep)
	lighting.set_shader_parameter("seconds",clock)
	lighting.set_shader_parameter("call_glow",0.0 if AudioManager.reduce_flash else 1.0-smoothstep(0.0,.5,age))
	var t:=maxf(0.,now-beat_at)
	var warmth:=0.
	var shade:=0.
	var red:=0.
	match beat:
		Beat.CONTEST: warmth=.6*(1.-smoothstep(.14,.93,t))
		Beat.WAIT: shade=.62*smoothstep(0.,.36,t)
		Beat.ANSWER: warmth=.75*(1.-smoothstep(.1,.78,t))
		Beat.PREMIUM: warmth=smoothstep(.04,.19,t)*(1.-smoothstep(.43,1.4,t))
		Beat.EMPTY: shade=.85*smoothstep(0.,.65,t)
		Beat.WITHDRAW:
			red=1.-smoothstep(.15,.82,t)
			shade=.8
	lighting.set_shader_parameter("mood",Vector3(warmth,shade,red)*(.22 if AudioManager.reduce_flash else 1.))
	people.queue_redraw()


func _draw_floor() -> void:
	for i in (0 if AudioManager.reduce_shake else 43):
		var t := fposmod(clock*(.042+.009*(i%5))+i*.618,1.0)
		var x := 182.0+19*t+(.37+.63*t)*65*sin(i*9.13)+sin(t*5+i)*4
		var at := (Vector2(x,184*t)*room.size/HALL.get_size()).round()
		var alpha := sin(t*PI)*(.38+.26*cos(i*3+clock*1.7))
		people.draw_rect(Rect2(at,Vector2.ONE*(2 if i%9==0 else 1)),Color(1,.87,.60,alpha))
	if compact: return
	# Three standing rows, each with an aisle. Distant silhouettes walk past
	# each other; the close spectators mostly shift their feet or turn.
	for row in 3:
		for j in COUNTS[row]:
			_figure(row,j)
	_draw_beat()
	for i in calls.size():
		_call(calls[i],i==calls.size()-1)


func _figure(row: int,j: int) -> void:
	var seed_id := j+row*17
	var phase := seed_id*4.381
	var h := 101+row*28+roundi(10*sin(phase))
	var x: float = (j+.44)*402.0/COUNTS[row]+8*sin(phase)
	var motion_time := 0.0 if AudioManager.reduce_shake else clock
	var motion := motion_time*(.38+.065*(seed_id%5))+phase
	var walk := cos(motion)
	x += (12+4*row)*sin(motion)
	if row<2 and j%4==1:
		var speed := 14+row*5
		x = fposmod(x+40+motion_time*speed*(-1 if row==0 else 1),482.0)-40
		walk=1.0
	var aisle := 1.0-smoothstep(24.0,103.0,absf(x-201))
	var y := 207+row*13+roundi(aisle*40)+roundi(8*cos(phase*2.3))
	if not AudioManager.reduce_shake:
		var elapsed:=clock-beat_at-.025*(seed_id%6)
		var lean:=sin(PI*clampf(elapsed/.63,0.,1.))
		if beat in [Beat.CONTEST,Beat.ANSWER,Beat.PREMIUM]:
			y-=roundi((6+seed_id%7)*lean)
			x+=signf(201.-x)*5*lean
		elif beat in [Beat.EMPTY,Beat.WITHDRAW]:
			var turn:=smoothstep(.04,.86,elapsed)
			x+=signf(x-201.)*turn*(9+seed_id%11)
			y+=roundi(turn*11)
	var frame := int(motion_time*(6.5+seed_id%4)+seed_id)%8 if absf(walk)>.33 else 0
	var w := roundi(h*(.413+.025*sin(phase)))
	var dest := Rect2(roundi(x-w*.5),y,w,h)
	var src := Rect2(frame*48,(seed_id%4)*116,48,116)
	people.draw_texture_rect_region(CROWD,dest,src,[REAR,MIDDLE,FRONT][row])


func _call(note: Dictionary,latest: bool) -> void:
	var age := clock-float(note.time)
	var slide := 0 if AudioManager.reduce_shake else roundi(10*pow(1.0-minf(1,age/.16),3)-6*smoothstep(1.05,CALL_TIME,age))
	var x := 10 if note.left else 402-10-CALL_WIDTH
	var y := (168 if note.left else 149)+slide
	var alpha := (1.0-smoothstep(1.17,CALL_TIME,age))*(1.0 if latest else .72)
	var edge := Color("#ebc780") if latest else Color("#878495")
	if latest and beat==Beat.ANSWER: edge=JADE
	if latest and beat==Beat.CONTEST: edge=GOLD
	var r := Rect2(x,y,CALL_WIDTH,26)
	people.draw_rect(Rect2(x-1,y+1,CALL_WIDTH+2,27),Color(Color.BLACK,.60*alpha))
	people.draw_rect(r,Color(Color("#101523"),.96*alpha))
	people.draw_rect(r,Color(edge,alpha),false,1)
	for i in 4:
		people.draw_rect(Rect2(x+CALL_WIDTH/2+i-4,y+26+i,8-2*i,1),Color(edge,alpha))
	var px := 14
	while px>10 and FONT.get_string_size(note.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>CALL_WIDTH-6: px-=1
	people.draw_string(FONT,Vector2(x+3,y+18),note.text,HORIZONTAL_ALIGNMENT_CENTER,CALL_WIDTH-6,px,Color(Color("#ffebc0"),alpha))


# Keep lettering in the aisle below the velvet, clear of both bidder bubbles.
func _draw_beat() -> void:
	var t:=clock-beat_at
	if beat==Beat.IDLE or t<0. or t>1.62: return
	var calm:=AudioManager.reduce_shake or AudioManager.reduce_flash
	match beat:
		Beat.CONTEST:
			_banner(Loc.t("%d 席竞价")%participants,GOLD,t,1.,17)
			if not calm:
				for side in [-1,1]:
					for i in 4:
						var u:=clampf((t-.048*i)/.47,0.,1.)
						var at:=Vector2(201+side*roundi(135-92*u),roundi(190+43*u-14*sin(u*PI)))
						_star(at,roundi(5*sin(u*PI)),GOLD)
		Beat.WAIT:
			_banner(Loc.t("追价")+"  "+GameState.format_money(target),GOLD,t,WAIT_TIME+.24,17)
			for i in 3:
				var pulse:=clampf((t-i*.24)/.21,0.,1.)
				_star(Vector2(188+13*i,258),3 if calm else 3+roundi(2*sin(PI*pulse)),GOLD if pulse>0 else MIDDLE)
		Beat.ANSWER:
			_banner(Loc.t("接价")+"  +"+GameState.format_money(extra),JADE,t,1.2,18)
			if not calm: _coins(t,10,92)
		Beat.HOLD:
			_banner("原报价有效",Color("#d6c4a2"),t,1.2,16)
		Beat.WITHDRAW:
			if t<.27 and not calm:
				_banner(Loc.t("追价")+"  "+GameState.format_money(target),RUST,t+.3,1.,17)
				people.draw_rect(Rect2(131,232,roundi(140*smoothstep(0.,.16,t)),3),RUST)
			else:
				_banner("撤标流拍",RUST,t if calm else t-.27,1.3,25)
			if not calm:
				for i in 26:
					var u:=clampf((t-.13-.02*(i%5))/.64,0.,1.)
					if u<=0. or u>=1.: continue
					var dx:=(-1 if i%2 else 1)*(14+roundi((51+i%6*13)*sqrt(u)))
					var dy:=roundi(231+88*u*u-(14+7*(i%5))*sin(PI*u))
					people.draw_rect(Rect2(201+dx,dy,2+i%6,3),Color(RUST if i%3 else GOLD,1.-u))
		Beat.EMPTY:
			_banner("流拍",COLD,t,1.46,26)
		Beat.PREMIUM:
			if not calm: _coins(t-.11,32,173)
			if t>.38 and premium_percent>0:
				var pct:=premium_percent if calm else roundi(premium_percent*smoothstep(.38,.78,t))
				_banner(Loc.t("比直售")+"  +%d%%"%pct,GOLD,t-.38,1.2,19)


func _banner(words: String,ink: Color,t: float,duration: float,px: int) -> void:
	if t>=duration: return
	var label:=Loc.t(words)
	var width:=clampi(ceili(FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+34,116,278)
	var fade:=1.-smoothstep(duration-.26,duration,t)
	var y:=233
	if not AudioManager.reduce_shake:
		if beat==Beat.EMPTY: y+=roundi(18*smoothstep(.1,.7,t))
		else: y+=roundi(12*(1.-smoothstep(0.,.14,t))-3*sin(PI*clampf(t/.23,0.,1.)))
	var x:=201-width/2
	var h:=px/2+7
	people.draw_rect(Rect2(x+3,y-h-2,width-6,h*2+4),Color(FRONT,.89*fade))
	people.draw_rect(Rect2(x,y-h,width,h*2),Color(FRONT,.89*fade))
	for side in [-1,1]:
		people.draw_rect(Rect2(x+4,y+side*h,width-8,1),Color(ink,.75*fade))
		_star(Vector2(201+side*(width/2-8),y),4,Color(ink,fade))
	people.draw_string(FONT,Vector2(x,y+roundi(px*.36)),label,HORIZONTAL_ALIGNMENT_CENTER,width,px,Color(ink,fade))


func _star(at: Vector2,r: int,ink: Color) -> void:
	for i in r:
		var half:=roundi((r-i)*.58)
		people.draw_rect(Rect2(at.x-half,at.y-i,half*2+1,1),ink)
		if i: people.draw_rect(Rect2(at.x-half,at.y+i,half*2+1,1),ink)


func _coins(t: float,count: int,spread: int) -> void:
	for i in count:
		var seed_angle:=i*2.39996
		var u:=clampf((t-.25*fposmod(.618*i,1.))/(.79+.11*sin(seed_angle)),0.,1.)
		if u<=0. or u>=1.: continue
		var speed:=spread*(.71+.29*sin(seed_angle*1.7))
		var x:=201+(-1 if i%2 else 1)*roundi(15+speed*(1.-pow(1.-u,2.)))
		var y:=roundi(190+121*u-(119+65*cos(seed_angle))*sin(PI*u))
		var w:=2+roundi(11*absf(cos(2*TAU*u+i)))
		people.draw_texture_rect(metals.coins[1 if i%4==0 else 0],Rect2(x-w/2,y,w,14),false,Color(1,1,1,1.-smoothstep(.72,1.,u)))
		if i%3==0: _star(Vector2(x+8,y),roundi(5*sin(PI*u)),GOLD)
