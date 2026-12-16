extends RefCounted
## Pixel furniture of the inventory. All coordinates are native UI pixels.
const BRASS := Color("#a99776")
const LIT := Color("#ead4a3")
const DARK := Color("#0c0f17")
const STONE := Color("#323644")
const RIM := Color("#5d6270")
const PATINA := Color("#6b5b48")


static func diamond(c: Control, pos: Vector2, radius: int, tint: Color) -> void:
	for y in range(-radius,radius+1):
		var span := radius-absi(y)
		c.draw_rect(Rect2(pos+Vector2(-span,y),Vector2(1+span*2,1)),tint)


static func wings(c: Control, mid: Vector2, gap: int, length: int) -> void:
	for side: int in [-1,1]:
		var p := mid + Vector2(gap*side,0)
		c.draw_rect(Rect2(p+Vector2(0 if side>0 else -length,0),Vector2(length,1)),PATINA)
		for i in 3:
			var x := p.x + side*(4+i*5)
			for j in (4-i):
				c.draw_rect(Rect2(x+j*side-(1 if side<0 else 0),p.y-1-j,2,1),BRASS)
				if j<2: c.draw_rect(Rect2(x+j*side,p.y+1+j,1,1),PATINA)
		diamond(c,p,2,BRASS)
		diamond(c,p,1,LIT)
		diamond(c,p+Vector2(side*(length-2),0),1,PATINA)


static func header(c: Control) -> void:
	var w := c.size.x
	c.draw_rect(Rect2(3,3,w-6,25),Color("#242834"))
	c.draw_rect(Rect2(6,4,w-12,1),Color("#393d49"))
	c.draw_rect(Rect2(3,27,w-6,2),DARK)
	for side: int in [-1,1]:
		var x_edge := 5 if side>0 else int(w)-6
		c.draw_rect(Rect2(x_edge,6,1,3),BRASS)
		c.draw_rect(Rect2(x_edge+side,6,1,1),LIT)
		var x := 6.0 if side>0 else w-25
		c.draw_rect(Rect2(x,27,19,1),BRASS)
		diamond(c,Vector2(x+(18 if side>0 else 0),27),1,BRASS)


# Fixed masonry around the existing live preview. The feet stay at the rig's
# original anchor, even when the panel changes height or the kit is swapped.
static func alcove(c: Control) -> void:
	var mid := floori(c.size.x*.5)
	var floor_y := floori(c.size.y*.5)+32
	var half := mini(mid-4,50)
	if half<22 or floor_y<60: return
	var peak := maxi(4,floor_y-99)
	var shoulder := peak+27
	var stone := Color("#252936")
	var seam := Color("#474451")
	# Recessed pointed arch. The lit stones follow the pitch of the roof.
	for side: int in [-1,1]:
		for i in half:
			var x := mid+side*i
			var t := float(i)/half
			var y := peak+roundi(9*t+18*t*t)
			c.draw_rect(Rect2(x,y,1,floor_y-y),Color("#10131d"))
			c.draw_rect(Rect2(x,y,1,8),stone if i%8 else DARK)
			c.draw_rect(Rect2(x,y,1,1),seam)
			c.draw_rect(Rect2(x,y+3,1,1),PATINA)
			c.draw_rect(Rect2(x,y+7,1,1),seam)
	# The glow is baked into this control's draw list, independent of animation.
	for i in range(10,0,-1):
		var radius := floori(i*(half-8)*.10)
		c.draw_circle(Vector2(mid,floor_y-31),radius,Color("#8495aa0c"))
	# Fluted piers, hanging house colours and a pair of recessed oil lights.
	for side: int in [-1,1]:
		var x := mid+side*(half-3)
		c.draw_rect(Rect2(x-3,shoulder,7,floor_y-shoulder),DARK)
		for dx in [-2,0,2]:
			c.draw_rect(Rect2(x+dx,shoulder,1,floor_y-shoulder),seam if dx==-side*2 else STONE)
		for y in [shoulder,shoulder+4,floor_y-10,floor_y-7]:
			c.draw_rect(Rect2(x-4,y,9,3),DARK)
			c.draw_rect(Rect2(x-4,y,9,1),PATINA)
			c.draw_rect(Rect2(x-3,y+1,7,1),STONE)
		var flag := x-side*10
		var top := shoulder+2
		c.draw_rect(Rect2(flag-6,top-1,13,1),PATINA)
		for dx in range(-4,5):
			var height := 30-absi(dx)
			c.draw_rect(Rect2(flag+dx,top,1,height),Color("#432333") if absi(dx)<4 else PATINA)
			c.draw_rect(Rect2(flag+dx,top+height-3,1,1),PATINA)
		diamond(c,Vector2(flag,top+10),3,PATINA)
		diamond(c,Vector2(flag,top+10),1,Color("#ce9464"))
		var lamp := Vector2(x,floor_y-31)
		for r in [11,8,6]:
			c.draw_circle(lamp,r,Color("#ef934410"))
		c.draw_rect(Rect2(lamp-Vector2(3,4),Vector2(7,9)),DARK)
		c.draw_rect(Rect2(lamp-Vector2(2,3),Vector2(5,7)),PATINA)
		c.draw_rect(Rect2(lamp-Vector2(1,2),Vector2(3,5)),Color("#d4813f"))
		c.draw_rect(Rect2(lamp-Vector2(0,1),Vector2(1,3)),LIT)
		diamond(c,lamp-Vector2(0,5),1,BRASS)
	diamond(c,Vector2(mid,peak+4),4,PATINA)
	diamond(c,Vector2(mid,peak+4),2,BRASS)
	diamond(c,Vector2(mid,peak+4),1,DARK)
	wings(c,Vector2(mid,peak+17),4,15)
	# Three shallow steps. The top surface and contact shadow meet the boots.
	for layer in 3:
		var span := half-13+layer*5
		var y := floor_y+layer*5
		c.draw_rect(Rect2(mid-span,y,2*span+1,6),DARK)
		c.draw_rect(Rect2(mid-span+1,y,2*span-1,4),STONE)
		c.draw_rect(Rect2(mid-span,y,2*span+1,1),RIM if layer==0 else seam)
		for offset in range(-span+8,span,15):
			c.draw_rect(Rect2(mid+offset,y+1,1,3),DARK)
		for side: int in [-1,1]:
			c.draw_rect(Rect2(mid+side*(span-3),y,2,4),PATINA)
			c.draw_rect(Rect2(mid+side*(span-3),y,2,1),BRASS)
	c.draw_rect(Rect2(mid-19,floor_y-1,34,2),DARK)
	c.draw_rect(Rect2(mid-11,floor_y+1,19,1),Color("#171822"))
	diamond(c,Vector2(mid,floor_y+7),4,DARK)
	diamond(c,Vector2(mid,floor_y+7),3,BRASS)
	diamond(c,Vector2(mid,floor_y+7),2,PATINA)
	diamond(c,Vector2(mid,floor_y+7),1,LIT)
