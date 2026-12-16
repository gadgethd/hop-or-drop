extends "res://ui/ink.gd"

const Director = preload("res://core/director.gd")
var sim
var terrain: Texture2D
var map_number := -1
var zoom := 1.0
var pan := Vector2.ZERO
var centres := {}
var scale_xy := Vector2.ONE
var clock := 0.0
var motion := true


func bind(run) -> void:
	sim = run
	if map_number!=sim.level.number:
		map_number = sim.level.number
		terrain = load("res://art/map_%02d.png"%(map_number+1))
	fit()


func fit() -> void:
	pan=Vector2.ZERO
	zoom=1.0
	_update_coords()


func pinch(amount: float, origin: Vector2, target: Vector2) -> void:
	var old := zoom
	zoom = clampf(zoom*amount,1.0,2.35)
	pan = target - size*.5 - (origin - size*.5 - pan)*zoom/old
	constrain()


func constrain() -> void:
	var offset := size*.5*(zoom-1.0)
	pan = pan.clamp(-offset,offset)
	_update_coords()


func _update_coords() -> void:
	if sim==null: return
	# Keep pads within the safe chart even in shorter split-screen windows.
	scale_xy = Vector2(clampf(size.x/720.0,.84,1.18),clampf(size.y/968.0,.60,1.17))*zoom
	centres.clear()
	for k in sim.sites:
		var data: Array = sim.sites[k]
		centres[k] = size*.5+pan+Vector2(data[1]-360,data[2]-480)*scale_xy


func locate(local: Vector2) -> String:
	if not Rect2(Vector2.ZERO,size).has_point(local): return ""
	var closest := ""
	var distance := 67.0
	for k in centres:
		var d := local.distance_to(centres[k])
		if d<distance:
			distance=d
			closest=k
	return closest


func _draw() -> void:
	if not sim or not terrain or not visible: return
	clock = host.world_time
	motion = host.prefs.motion
	_update_coords()
	draw_rect(Rect2(Vector2.ZERO,size),DEEP)
	var ext := scale_xy*Vector2(900,1260)
	draw_texture_rect(terrain,Rect2(size*.5+pan-ext*.5,ext),false,Color(.89,.95,.98))
	draw_rect(Rect2(Vector2.ZERO,size),Color(.011,.057,.129,.17))
	band(Rect2(0,0,size.x,82),col(DEEP,.70),CLEAR)
	band(Rect2(0,size.y-88,size.x,88),CLEAR,col(DEEP,.74))
	band(Rect2(0,0,78,size.y),col(DEEP,.25),CLEAR,true)
	band(Rect2(size.x-78,0,78,size.y),CLEAR,col(DEEP,.25),true)
	# Tiny chalk ticks on chart edges.
	for i in range(30,int(size.y),35):
		for j in [0,1]:
			draw_line(Vector2(size.x*j,i),Vector2(size.x*j+(14 if i%175==30 else 8)*(1-2*j),i),col(PAPER,.38),1.6)
	_weather()
	for lit in [false,true]:
		for edge in sim.level.edges:
			var a: String = edge[0]
			var b: String = edge[1]
			var paired: bool = sim.active(a) and sim.active(b) and not edge.ends_with("!")
			if paired==lit:
				_edge(a,b,edge.right(1),paired)
	for k in centres:
		_pad(k)
	_packets()
	_effects()
	_incidents()


func _edge(a: String, b: String, style: String, paired: bool) -> void:
	var p: Vector2 = centres[a]
	var q: Vector2 = centres[b]
	var d := (q-p).normalized()
	var span := p.distance_to(q)
	var r := _radius()
	var blocked := style=="!"
	var weak := style=="~"
	var preview: bool = host.preview==a or host.preview==b
	var colour := HONEY if weak else MINT
	var width := 6.5 if paired else 3.4
	var h := r-4
	var f := p+d*h
	var g := q-d*h
	if not paired:
		colour = col(HONEY if weak else WHITE,.66 if not sim.running else .46)
		if preview:
			colour=HONEY if weak else MINT
			width=5
	if blocked:
		if sim.running and not preview: return
		colour=col(RED,.73)
	if span<=2*h: return
	if paired:
		draw_line(f,g,col(DEEP,.83),width+6,true)
		draw_line(f,g,col(colour,.22),width+12,true)
	if not paired or weak:
		var dot := 9.0 if not weak else 4.0
		var space := dot+7.0
		var t := h
		while t<span-h:
			var u:=p+d*t
			var v:=p+d*minf(t+dot,span-h)
			if not paired:
				draw_line(u,v,col(DEEP,.54),width+3,true)
			draw_line(u,v,colour,width,true)
			t+=space
	else:
		draw_line(f,g,colour,width,true)
		draw_line(f,g,col(WHITE,.66),2,true)
		if motion:
			var frac:=fposmod(clock*.33+.12*float(a.unicode_at(0)),1)
			draw_circle(f.lerp(g,frac),4.3,WHITE)
	if blocked or weak:
		var m := p.lerp(q,.5)
		draw_circle(m,14.6,INK)
		if blocked:
			glyph("close",m,20,RED)
		else:
			stroke([m+Vector2(-8,2),m+Vector2(-3,-3),m+Vector2(2,3),m+Vector2(7,-2)],HONEY,2.8)


func _radius() -> float:
	return clampf(33.5*sqrt(zoom),32.0,47.0)


func _weather() -> void:
	for e in sim.events:
		if not e.locked or sim.tick>=e.end:
			continue
		var c := RED
		if e.kind in Director.NOISE: c=VIOLET if e.kind=="ghost" else HONEY
		elif e.kind=="tide" or e.kind=="squall": c=Color("8dd8ff")
		elif e.kind=="volunteer": c=MINT
		var progress: float = clampf(float(sim.tick-e.warn)/(e.hit-e.warn),0,1)
		var strike: bool = sim.tick>=e.hit
		if e.kind=="push":
			var left: Vector2=centres[e.at[0]]
			var right: Vector2=centres[e.at[-1]]
			draw_line(left,right,col(RED,.1 if not strike else .26),146,true)
		for k in e.at:
			var p: Vector2 = centres[k]
			if sim.guarded(k) and e.kind!="tide": continue
			if not sim.has_node(k) and e.kind=="cutter": continue
			var reach := _radius()+32
			draw_circle(p,reach,col(c,.11 if not strike else .23))
			if e.kind=="push":
				draw_circle(p,72,col(INK,.36 if strike else .12))
			if e.kind=="ghost":
				for i in 12:
					var angle:=i*TAU/12+(.55*clock if motion else 0.)
					var m:=p+Vector2.from_angle(angle)*(reach+10*sin(angle*4+clock))
					draw_rect(Rect2(m-Vector2(6,6),Vector2(12,12)),c,false,3)
			if e.kind in ["squall","tide"]:
				for i in (28 if strike else 14):
					var pos := fposmod((clock*1.5 if motion else .2)+float(i)*.263,1.)
					var point := p+Vector2(fposmod(i*117.0,210)-82-pos*53,-121+211*pos)
					draw_line(point,point+Vector2(-5,13),col(c,.63),2.2,true)
			if not strike:
				ring(p,reach,col(DEEP,.75),7.0)
				ring(p,reach,c,4.3,-PI/2,TAU*(1.0-progress)-PI/2)
			else:
				for i in 16:
					ring(p,reach,c,3.7,i*PI/8,i*PI/8+.19)


func _pad(k: String) -> void:
	var p: Vector2 = centres[k]
	if not Rect2(Vector2(-100,-136),size+Vector2(200,272)).has_point(p): return
	var t: String=sim.kind(k)
	var built: bool=sim.has_node(k)
	var live: bool=sim.active(k)
	var guard: bool=sim.guarded(k)
	var end: bool=t in ["source","town"]
	var danger = sim.hazard(k,true)
	var alert: bool=not danger.is_empty()
	var r:=_radius()
	var c:=MINT
	if t=="town": c=HONEY if sim.arrived[k]==0 else PAPER
	if not live: c=RED if built else PAPER
	var selected: bool=host.selected==k or host.preview==k
	if selected: c=HONEY
	var pulse := fposmod(clock*.83,1.) if motion else .25
	var tutorial: bool = sim.level.number==0 and not sim.running and sim.built.is_empty() and k=="A"
	if end or selected or tutorial:
		if motion:
			ring(p,r+6+pulse*23,col(c,(1.0-pulse)*.91),3)
		if tutorial:
			c=MINT
			glow(p,r+44,MINT,.9)
	if alert and built:
		var accent := RED if not danger.kind in Director.NOISE else VIOLET
		glow(p,2*r+13,accent,.78)
		ring(p,r+7,accent,4)
	draw_circle(p+Vector2(0,5),r+3,col(DEEP,.72))
	draw_circle(p,r+3,INK)
	if not built and t=="guest":
		draw_circle(p,r-1,FACE)
		ring(p,r-1,MIST,3)
		glyph("mast",p,37,MIST)
	elif not built:
		draw_circle(p,r-2,Color("153345") if not tutorial else MOSS)
		ring(p,r-1,c,3.3)
		glyph("plus",p,39,c)
		if sim.cost(k)==2:
			draw_circle(p+Vector2(r*.79,-r*.75),16,HONEY)
			txt("2",p.x+r*.79,p.y-r*.75,21,INK,HEAVY,1)
		if t=="tide":
			for i in 2:
				var q:=p+Vector2(r*.72,-r*.76+i*6)
				stroke([q+Vector2(-11,0),q+Vector2(-5,-3),q+Vector2(4,1),q+Vector2(11,-1)],Color("94e6f9"),3.2)
	elif end:
		draw_circle(p,r,c)
		ring(p,r-4,col(INK,.22),2.2)
		glyph("mast" if t=="source" else "flag",p,43,INK)
		if t=="town" and sim.arrived[k]>0:
			draw_circle(p+Vector2(r*.79,-r*.72),14.6,MINT)
			glyph("check",p+Vector2(r*.79,-r*.72),19,INK)
	else:
		draw_circle(p,r,Color("163d43") if live else Color("462537"))
		ring(p,r-1,c,3.0)
		if live:
			glow(p,r+12,c,.55)
		var name: String = t if t in ["peak","safe","guest"] else "relay"
		sprite(name,p-Vector2(0,r*.38),r*2.9,Color.WHITE if live else Color(.6,.55,.62))
		if not live:
			draw_circle(p,18,DEEP)
			glyph("close",p,30,RED)
		if guard:
			draw_circle(p+Vector2(r*.80,-r*.79),19,MINT)
			glyph("guard",p+Vector2(r*.80,-r*.79),28,INK)
		if sim.queues[k].size()>0 and alert:
			for j in sim.queues[k].size():
				var q:=p+Vector2(-r-13.0,-15.0+j*14)
				draw_rect(Rect2(q-Vector2(5,5),Vector2(10,10)),VIOLET)
	var title: String = sim.label(k)
	var px := 23 if end else 20
	var w := text_width(title,BOLD,px)+22
	var loc := p+Vector2(0,r+24.0)
	panel(Rect2(loc.x-w*.5,loc.y-16,w,32),col(DEEP,.92),10)
	txt(title,loc.x,loc.y,px,c if end or (built and not live) or selected else WHITE,BOLD,1)


func _packets() -> void:
	for index in mini(sim.flights.size(),48):
		var f: Dictionary = sim.flights[index]
		var start: Vector2 = centres[f.a]
		var end: Vector2 = centres[f.b]
		var n: float=clampf((sim.tick+host.interpolation-f.leave)/(f.arrive-f.leave),0,1)
		var p := start.lerp(end,n)
		var p0 := start.lerp(end,maxf(0,n-.26))
		var urgent: bool=f.p.urgent
		var c := HONEY if urgent else MINT
		if motion:
			draw_line(p0,p,col(c,.35),18,true)
			draw_line(p0,p,WHITE,6,true)
			glow(p,49,c,.79)
		if not f.p.direct:
			ring(p,26+7*n,col(c,.84),2.8)
		if urgent:
			draw_circle(p,24,INK)
			poly([p+Vector2(0,-23),p+Vector2(22,0),p+Vector2(0,23),p+Vector2(-22,0)],HONEY)
			glyph("bolt",p,29,INK)
		else:
			draw_circle(p,22,INK)
			draw_circle(p,18,MINT)
			glyph("mail",p,26,INK)


func _effects() -> void:
	for fx in host.effects:
		if not centres.has(fx.key): continue
		var p: Vector2=centres[fx.key]
		var t: float=fx.age/fx.life
		var c: Color=fx.tint
		var r := _radius()
		if motion:
			ring(p,r+6+47*t,col(c,1-t),5.2*(1-t)+1)
			if fx.words:
				for i in 10:
					var dir := Vector2.from_angle(i*TAU/10)
					draw_line(p+dir*(r+10+66*t),p+dir*(r+18+78*t),col(c,1-t),4,true)
		if fx.words:
			var y := (p.y-r-32-(24*t if motion else 0.0)) if p.y>160 else (p.y+r+76)
			var w := text_width(fx.words,BOLD,22)+32
			var x := clampf(p.x,w*.5+6,size.x-w*.5-6)
			panel(Rect2(x-w*.5,y-19,w,38),c,12)
			txt(fx.words,x,y,22,INK,BOLD,1)


func _incidents() -> void:
	var visible_nodes := {}
	for e in sim.events:
		if not e.locked or sim.tick>=e.end: continue
		var active: bool=sim.tick>=e.hit
		for k in e.at:
			if visible_nodes.has(k) and e.kind!="cutter": continue
			if not sim.has_node(k) and e.kind=="cutter": continue
			var p: Vector2 = centres[k]
			var guard: bool = sim.guarded(k)
			var seconds := maxi(1,ceili(float((e.end if active else e.hit)-sim.tick)/10))
			var c := HONEY
			match e.kind:
				"cutter","push","fault": c=RED
				"ghost": c=VIOLET
				"tide","squall": c=Color("9adfff")
				"volunteer": c=MINT
			if guard: c=MINT
			var loc := p-Vector2(0,_radius()+38)
			if loc.y<25: loc.y=p.y+_radius()+70
			var dx := 72.0 if p.x<size.x-126 else -72.0
			if e.kind=="cutter" and not active:
				var frame := 1+int(clock*24)%6 if motion else 1
				var pos:=loc + Vector2(dx,(-14+sin(clock*4.5)*5) if motion else -12.0)
				draw_dashed_line(pos,p,col(RED,.90),3,7)
				sprite("cutter"+str(frame),pos,119)
			elif e.kind=="squall" and not guard:
				sprite("storm",loc+Vector2(-dx,-10),102)
			if guard or e.kind=="volunteer" and active: continue
			var caption := "%ds"%seconds
			panel(Rect2(loc.x-32,loc.y-18,64,36),INK,13,c,2)
			txt(caption,loc.x,loc.y,23,c,MONO,1)
			visible_nodes[k]=true
