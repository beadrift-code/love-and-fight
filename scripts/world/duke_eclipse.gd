extends Node2D
## Bloodmoon Gallery only. Use the real form clock, not a cinematic timer.
## Two ink layers keep the moon behind the duke and the fracture behind the hunter.
const ROSE := Color("ff4969")
const GOLD := Color("ffcf68")
const IVORY := Color("fff6ca")
var hall: BossArena
var front := Node2D.new()
var glow: Texture2D
var clock := 0.0
var center := Vector2.ZERO
var pulse := 0.0
var moon := 0.0
var impact := Vector2.ZERO
var age := 10.0
var last_hp := -1
var final := false
var heavy := false
var cut := Vector2.RIGHT
var shatter := false
var chime := false
var tension := 0.0
var hand := Vector2.ZERO
var echo := 0.0
var was_air := false
var landing := Vector2.ZERO
var dust := 1.0
var charge := 0.0
var hunter: PlayerSide
var plunge := 1.0
var strike := Vector2.ZERO
var trail: Array[Vector2] = []

func install(room: BossArena) -> void:
	hall = room
	z_index = 5
	room.add_child(self)
	front.z_index = 9
	front.draw.connect(_paint_front)
	room.add_child(front)
	glow = TileWorld.make_radial_light_texture(96)

func _process(dt: float) -> void:
	var boss := hall.boss
	if not is_instance_valid(hunter):
		hunter = get_tree().get_first_node_in_group("player") as PlayerSide
	if not is_instance_valid(hunter): return
	var alive := is_instance_valid(boss) and is_instance_valid(boss.arena_form)
	if not alive and last_hp < 0: return
	tension = clampf(hunter._charge_hold_t/.34,0,1) if alive else 0.0
	hand = to_local(hunter.global_position)-Vector2(0,19)
	clock += dt
	_blade_frame(dt)
	age += dt
	dust += dt
	plunge += dt
	if not trail.is_empty() and (not is_instance_valid(hunter) or hunter.roll_timer<=0 and not hunter.grapple_active):
		trail.pop_front()
	echo -= dt
	if alive:
		var form := boss.arena_form
		center = to_local(form.core_near(hunter.global_position))
		var morph: bool = form.beat == form.Beat.MORPH
		moon = smoothstep(.13,.84,form.elapsed) if morph else 1.0
		charge = move_toward(charge,1.0 if form.beat==form.Beat.WINDUP else 0.0,dt*4)
		if last_hp > boss.hp and form.opening_left()>0 and age>.22:
			_break_core(false)
		last_hp = boss.hp
		var air := not hunter.is_on_floor()
		if was_air and not air:
			landing = to_local(hunter.global_position)
			dust = 0.0
		was_air = air
		if form.beat == form.Beat.ACTIVE and form.move == form.Move.FALLING_ROSE and form.elapsed>=.06 and form.elapsed<.2 and plunge>.5:
			plunge = 0.0
			strike = Vector2(center.x,318)
		if hunter.roll_timer>0 or hunter.grapple_active:
			trail.append(to_local(hunter.global_position)-Vector2(0,17))
			if trail.size()>8: trail.pop_front()
		if echo<=0 and (hunter.roll_timer>.015 or (hunter.grapple_active and hunter.velocity.length()>160)):
			WeaponVfx.spawn_afterimage(hunter.rig,Color("80eaffaa"))
			echo = .066
	elif not final and hall.cleared:
		_break_core(true)
	if final:
		if age>.34 and not shatter:
			shatter = true
			AudioManager.play_sfx("sfx_heavy_shatter",-6.5,0.0)
			Fx.directional_shake(get_tree(),Vector2.UP,4.0,.21)
		if age>1.05 and not chime:
			chime = true
			AudioManager.play_sfx("sfx_bell",-10.0,0.0)
		moon = 1.-smoothstep(.32,1.10,age)
	pulse = 0.0 if AudioManager.reduce_flash else maxf(0.0,1.0-age/.23)
	if final and not AudioManager.reduce_flash:
		pulse = maxf(pulse,.92*(1-smoothstep(.42,1.56,age)))
	queue_redraw()
	front.queue_redraw()
	if not alive and age>2.74:
		front.queue_free()
		queue_free()

func _break_core(end: bool) -> void:
	final = end
	age = 0.0
	impact = center.round()
	cut = (center-hand).normalized()
	heavy = end or (is_instance_valid(hunter.rig) and hunter.rig._swing_finisher and hunter.rig._swing>0)
	if heavy:
		AudioManager.play_sfx("sfx_heavy_execute" if end else "sfx_heavy_hit",-7.0,0.0)
		Fx.camera_punch_zoom(get_tree(),1.29 if end else 1.20,1.22 if end else .51)
		if end and hunter._hitstop_t>0:
			hunter._hitstop_t = maxf(hunter._hitstop_t,.15)
	if not AudioManager.reduce_flash:
		hall.world.add_dynamic_light(to_global(impact),GOLD if heavy else hue,.16)
	if not heavy:
		Fx.camera_punch_zoom(get_tree(),1.16,.48)

func _draw() -> void:
	if final: _cinders()
	if moon<=0: return
	var at := (center+Vector2(0,-35)).round()
	var r := (67.0+charge*11.0)*moon
	var a := moon*(.72+.26*charge)
	draw_texture_rect(glow,Rect2(at-Vector2.ONE*156,Vector2.ONE*312),false,Color(ROSE,a*.62))
	draw_circle(at,r,Color("170e25",.66*a))
	for k in 2:
		var color := ROSE if k==0 else GOLD
		draw_arc(at,r+3*k,0,TAU,96,Color(color,a*(.93 if k==0 else .43)),2 if k==0 else 1)
	for i in 32:
		var angle := clock*.21+i*TAU/32
		var dir := Vector2.from_angle(angle)
		var tip := 11.0 if i%4==0 else 4.0
		draw_line((at+dir*(r+5)).round(),(at+dir*(r+5+tip)).round(),Color(GOLD,a*.65),1)
		if i%4==0:
			var pos := at+dir*(r+19)
			draw_colored_polygon(PackedVector2Array([pos-dir*4,pos+dir.orthogonal()*2,pos+dir*4,pos-dir.orthogonal()*2]),Color(IVORY,a))
	for i in 62:
		var u := fposmod(i*.618+clock*(.14+.013*(i%8)),1.0)
		var x := fposmod(i*113.7+clock*42,944.0)+40+12*sin(i+u*9)
		var y := 36+277*u
		var p := Vector2(x,y).round()
		var wing := Vector2(4+2*sin(i+clock*6),2*sin(clock*3+i))
		draw_line(p,p+wing,Color(ROSE,.84*sin(u*PI)*moon),2)
		draw_line(p,p+wing*.45,Color("ffd2ae",.85*sin(u*PI)*moon),1)
	# Stone splinters rise out of the floor as the next attack builds.
	for i in 30:
		var k := fposmod(.618*i+clock*.72,1.0)
		var x := center.x+(88+i*17%128)*(-1 if i%2 else 1)
		var p := Vector2(x,318-k*(21+i%5*9)*charge).round()
		draw_rect(Rect2(p,Vector2(4,3)),Color("311929",charge))
		draw_line(p,p+Vector2(3,0),Color(ROSE,charge),1)

func _paint_front() -> void:
	if not final: _blade_light()
	if tension>.15:
		for i in 17:
			var step := fposmod(clock*2.7+i*.618,1.)
			var ray := Vector2.from_angle(i*2.4+clock*.48)
			var p := hand+ray*(13+step*49)
			front.draw_line(p.round(),(p+ray*7*tension).round(),Color(GOLD,tension*(1-step)),1)
		var point := hand+(center-hand).normalized()*22
		front.draw_texture_rect(glow,Rect2(point-Vector2.ONE*24,Vector2.ONE*48),false,Color(GOLD,.81*tension))
	if final:
		_last_light()
		return
	if heavy and age<.28: _lance(impact,cut,108.,1.-age/.28)
	if trail.size()>1:
		for i in range(1,trail.size()):
			var a := float(i)/trail.size()
			for side in [-1,1]:
				var delta := Vector2(0,side*(7-4*a))
				front.draw_line(trail[i-1]+delta,trail[i]+delta,Color("89f5ff",a*.74),1)
	if plunge<.64:
		for i in 44:
			var dx := (85+i*29%179)*plunge*(-1 if i%2 else 1)
			var dy := plunge*(374*plunge-87-i*37%190)
			if dy>=0: continue
			var p := (strike+Vector2(dx,dy)).round()
			var spin := Vector2.from_angle(i*43+plunge*7)*(2+i%4)
			front.draw_line(p,p+spin,Color("34132b"),4)
			front.draw_line(p+Vector2.UP,p+spin+Vector2.UP,Color(ROSE,1-plunge),2)
		for side in [-1,1]:
			front.draw_line(strike,strike+Vector2(side*minf(185,plunge*710),0),Color("ff976c",1-plunge/.64),2)
	if dust<.33:
		for i in 14:
			var dir := -1 if i%2 else 1
			var p := landing + Vector2(dir*dust*(53+i*8),dust*(260*dust-55-i*4))
			front.draw_rect(Rect2(p.round(),Vector2(5,2)),Color("ffd996",.8*(1-dust/.33)))
	if age>1.32: return
	var t := age
	var size := 1.1 if heavy else .44
	var fade := clampf(1-t/(.59*size),0,1)
	var shine := fade*(.28 if AudioManager.reduce_flash else 1.0)
	if fade>0:
		var radius := 108*size
		front.draw_texture_rect(glow,Rect2(impact-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(GOLD,shine*.56))
		for i in 9:
			var dir := Vector2.from_angle(i*TAU/9+.24)
			var p := impact+dir*5
			for j in 5:
				var next := p+dir*size*(5+i%4)+dir.orthogonal()*sin(i*63+j*17)*7
				front.draw_line(p.round(),next.round(),Color(IVORY if j<2 else GOLD,shine),2 if j<2 else 1)
				p = next
		for side in [-1,1]:
			var p := impact+Vector2(side*9,0)
			front.draw_line(p,p+Vector2(side*145*size*fade,0),Color(IVORY,shine),1)
		var ring := size*(1-pow(fade,3))*79
		front.draw_arc(impact,ring,.08,PI-.08,40,Color(GOLD,shine),2)
		front.draw_arc(impact,ring,PI+.08,TAU-.08,40,Color(GOLD,shine),2)
	for i in (34 if heavy else 14):
		var dir := Vector2.from_angle(i*2.39996)
		var speed := (66+i*67%198)*size
		var pos := impact+dir*speed*t+Vector2(0,127*t*t-36*t)
		if pos.y>320: continue
		var a := clampf(1-t/(.44+float(i%9)*.052)/size,0,1)
		front.draw_line(pos.round(),(pos+dir*(2+4*a)).round(),Color(IVORY if i%3 else GOLD,a),1+i%2)

func _lance(at: Vector2, axis: Vector2, length: float, strength: float) -> void:
	var opacity := strength*(.38 if AudioManager.reduce_flash else 1.)
	for i in 3:
		var tint: Color = [ROSE,GOLD,IVORY][i]
		var width: float = [8.,4.,1.65][i]*strength
		var side := axis.orthogonal()*width
		var tip := axis*length*(1.-.12*i)
		front.draw_colored_polygon(PackedVector2Array([at-tip*.61,at+side,at+tip,at-side]),Color(tint,opacity))

func _last_light() -> void:
	var axis := Vector2(1,-.67).normalized()
	var at := impact+Vector2(0,-23*smoothstep(0.,.65,age))
	var quiet := .32 if AudioManager.reduce_flash else 1.
	if age<.58:
		var flash := 1.-smoothstep(.26,.58,age)
		_lance(at,axis,88+smoothstep(.03,.28,age)*345,flash)
		_lance(at,axis.orthogonal(),65.,flash*.68)
		front.draw_texture_rect(glow,Rect2(at-Vector2.ONE*114,Vector2.ONE*228),false,Color(GOLD,.73*quiet*flash))
	var t := age-.34
	if t<0 or t>1.56: return
	var origin := impact+Vector2(0,-28)
	var fade := 1.-smoothstep(.04,.85,t)
	if fade>0:
		for i in 44:
			var dir := Vector2.from_angle(i*2.39996)
			var radius := (34+((i*41)%187))*(1.-pow(1.-minf(t/.8,1.),3))
			var tip := origin+dir*radius
			var tail := tip-dir*minf(radius,fade*(14+i*13%46))
			front.draw_line(tail.round(),tip.round(),Color(IVORY if i%3 else ROSE,fade*quiet),1+i%2)
		for i in 12:
			var a := i*TAU/12+.35*t
			front.draw_arc(origin,23.+158.*(1.-pow(fade,4)),a,a+.38,14,Color(GOLD,fade*quiet),2)
	# Two low fronts travel away from the point below the core.
	for side in [-1,1]:
		for j in 18:
			var u := t-.022*j
			if u<0 or u>.66: continue
			var x: float = impact.x+side*(u*354+j*3)
			var y := 318+u*(253*u-87-(j*71%98))
			if y>319: continue
			front.draw_line(Vector2(x,y).round(),Vector2(x-side*8,y+2).round(),Color(GOLD,1.-u/.66),2)

func _cinders() -> void:
	# Broken cloak fragments catch an updraft, then settle under gravity.
	for i in 104:
		var t := age-.32-(i%19)*.026
		if t<=0: continue
		var side := -1 if i%2 else 1
		var x := side*((i*71%101)+t*(20+i*17%73))+12*sin(5*t+i)
		var y := -35.-float(i*41%92)-(35+i*23%134)*t+96*t*t
		var a := (1.-smoothstep(1.10,1.86,t))*smoothstep(0.,.12,t)
		var p := (impact+Vector2(x,y)).round()
		if p.y>318 or p.y<33 or a<=0: continue
		var wing := Vector2.from_angle(i*2.4+side*t*5)*(3+i%6)
		var cross := wing.orthogonal()*.39
		draw_colored_polygon(PackedVector2Array([p-wing,p+cross,p+wing,p-cross]),Color("8f1439",a))
		draw_line(p-wing,p+cross,Color(GOLD if i%4==0 else ROSE,a),1)

# Store world-space blade directions, not a trail anchored to the camera.
var edge_path: Array[Vector2] = []
var hilt_path: Array[Vector2] = []
var times: Array[float] = []
var hue := Color("85eafa")
var combo_key := -1
var linger := .15
var glimmer := 0.0

func _blade_frame(dt: float) -> void:
	glimmer = maxf(0,glimmer-dt)
	while not times.is_empty() and clock-times[0] > linger:
		times.pop_front()
		edge_path.pop_front()
		hilt_path.pop_front()
	var rig := hunter.rig
	if final or not is_instance_valid(rig) or rig._held_kind!="sword" or not rig.held_spr.visible: return
	if rig._swing_style not in ["","hook_cut","thrust"] or (rig._swing<.26 and rig._windup<=0): return
	var index := rig._swing_step
	if combo_key!=index or rig._windup>0:
		if combo_key!=index:
			edge_path.clear()
			times.clear()
			hilt_path.clear()
		combo_key = index
		hue = GOLD if rig._swing_finisher else (Color("acafff") if index==1 else Color("69edff"))
		linger = .195 if rig._swing_finisher else .135
	var tip := to_local(rig.get_muzzle_global_pos())
	var grip := to_local(rig.hand_socket.global_position)
	if not edge_path.is_empty() and tip.distance_to(edge_path[-1])<1.4: return
	if not times.is_empty() and clock-times[-1]<.008: return
	if not edge_path.is_empty():
		var a := edge_path[-1]-hilt_path[-1]
		var b := tip-grip
		var start := hilt_path[-1]
		var last := times[-1]
		var span := a.angle_to(b)
		var count := mini(14,ceili(absf(span)/.14))
		for i in range(1,count):
			var u := float(i)/count
			var pivot := start.lerp(grip,u)
			hilt_path.append(pivot)
			edge_path.append(pivot+a.rotated(span*u).normalized()*lerpf(a.length(),b.length(),u))
			times.append(lerpf(last,clock,u))
	hilt_path.append(grip)
	edge_path.append(tip)
	times.append(clock)
	if rig._swing>.3: glimmer=.14

func _blade_light() -> void:
	if edge_path.size()<2: return
	var intensity := .42 if AudioManager.reduce_flash else 1.
	for i in range(1,edge_path.size()):
		var a := edge_path[i-1]
		var b := edge_path[i]
		var power := clampf(1.-(clock-times[i])/linger,0.,1.)
		var radius := (.50 if combo_key==2 else .34)*power
		var c := b.lerp(hilt_path[i],radius)
		var d := a.lerp(hilt_path[i-1],radius)
		var light := Color(hue,power*.64*intensity)
		if absf((a-b).cross(c-b))>.02: front.draw_colored_polygon(PackedVector2Array([a,b,c]),light)
		if absf((c-d).cross(a-d))>.02: front.draw_colored_polygon(PackedVector2Array([a,c,d]),light)
		front.draw_line(a,b,Color(hue,power*.18*intensity),9)
		front.draw_line(a,b,Color(hue,power*.94*intensity),3)
		front.draw_line(a.round(),b.round(),Color("fffeed",power*intensity),1)
		front.draw_line(d,c,Color(hue,.46*power*intensity),1)
	if glimmer>0:
		var at := edge_path[-1]
		var level := glimmer/.14*intensity
		front.draw_texture_rect(glow,Rect2(at-Vector2.ONE*26,Vector2.ONE*52),false,Color(hue,.66*level))
		front.draw_line(at-Vector2(10,0),at+Vector2(10,0),Color(IVORY,level),1)
		front.draw_line(at-Vector2(0,4),at+Vector2(0,4),Color(IVORY,level),1)
