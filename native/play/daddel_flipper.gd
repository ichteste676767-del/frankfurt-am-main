extends "res://play/daddel_runde.gd"
## Short mechanical tables. The physics step is smaller than the time it
## takes a ball at the speed limit to travel one radius. Use the velocity of
## the actual contact point on a bat, not an instantaneous button impulse.
const R:=10.
const LIMIT:=1170.
const GRAVITY:=704.
const MAX_STEP:=1./240.
const WIDTH:=384.
const LEFT:=Vector2(103,598)
const RIGHT:=Vector2(281,598)
const LENGTH:=66.
const STAND:=.392
const ACTIVE:=-.545
const PALETTE:=[Color("ffce66"),Color("67fdff")]
const RIMS:=[Color("fd4354"),Color("b56dff")]
const BASE:=[Color("34102b"),Color("15183d")]
const CHROME:=Color("d8d1d6")
const TRACKS:=[
    [Vector2(22,169),Vector2(39,112),Vector2(94,83),Vector2(287,83),Vector2(344,110),Vector2(362,165)],
    [Vector2(22,166),Vector2(22,453),Vector2(34,514),Vector2(103,598)],
    [Vector2(362,163),Vector2(362,453),Vector2(350,514),Vector2(281,598)]]
const SLINGS:=[
    [Vector2(71,418),Vector2(78,499),Vector2(131,528),Vector2(71,418)],
    [Vector2(313,418),Vector2(306,499),Vector2(253,528),Vector2(313,418)]]
var space:=false
var accent:=YELLOW
var edge:=RED
var base:=NIGHT
var ball:=Vector2(192,445)
var velocity:=Vector2.ZERO
var bumpers: Array[Vector2]=[]
var old: Array[Vector2]=[]
var hit: Array[float]=[.0,.0,.0,.0,.0]
var mask:=0
var sets:=0
var balls:=3
var pad: Array[float]=[.0,.0]
var down: Array[float]=[.0,.0]
var lit: Array[float]=[.0,.0]
var charge:=.0
var frenzy:=.0
var elapsed:=.0
var reserve:=true
var launch:=true
var drain:=.0
var nudge:=.0
var tilt:=.0
var bounce:=.0
var taps:=0
var impacts:=0
var quiet:=.0
var previous:=Vector2.ZERO
var last_side:=1.

func _init(second:=false) -> void:
    space=second
    var which:=int(second)
    accent=PALETTE[which]
    edge=RIMS[which]
    base=BASE[which]
    if space:
        bumpers=[Vector2(192,153),Vector2(99,266),Vector2(285,266),Vector2(192,362)]
    else:
        bumpers=[Vector2(112,186),Vector2(272,186),Vector2(192,293)]

func _load_ball() -> void:
    ball=Vector2(192,452)
    velocity=Vector2.ZERO
    elapsed=.0
    charge=.0
    launch=true
    nudge=.0
    drain=.0
    tilt=.0
    old.clear()

func start() -> void:
    super.start()
    _load_ball()

func key(k: Key) -> void:
    if drain>.0: return
    if k in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
        down[int(k==KEY_D or k==KEY_RIGHT)]=.123
    if k in [KEY_SPACE,KEY_UP,KEY_W,KEY_E,KEY_ENTER,KEY_KP_ENTER]:
        if launch:
            var u:=_meter()
            velocity=Vector2(280.*sin(charge*4.+.31),-706.-u*314.)
            launch=false
            if u>=.87:
                score+=2100
                pop("PERFEKT +2100",accent,"coin")
            else: note.emit("go",.79)
        elif nudge<=.0:
            nudge=1.1
            var aim:=1. if ball.x<192. else -1.
            velocity+=Vector2(aim*148.,-210.)
            note.emit("flip",.69)
            tilt=.22

func _meter() -> float:
    return .5-.5*cos(charge*4.2)

func _tip(i: int) -> Vector2:
    var angle:=lerpf(STAND,ACTIVE,smoothstep(.0,1.,pad[i]))
    var hinge:=LEFT if i==0 else RIGHT
    return hinge+Vector2(cos(angle)*(1. if i==0 else -1.),sin(angle))*LENGTH

func _contact(p: Vector2,r: float,bounce_factor: float,motion:=Vector2.ZERO,force:=.0) -> bool:
    var gap:=ball-p
    if gap.length_squared()>=(r+R)*(r+R): return false
    var normal:=gap.normalized() if not gap.is_zero_approx() else Vector2.UP
    ball=p+normal*(r+R+.02)
    var approach:=(velocity-motion).dot(normal)
    if approach>=.0: return false
    velocity-=normal*((1.+bounce_factor)*approach-force)
    return approach< -28.

func _segment(a: Vector2,z: Vector2,r: float,factor: float,force:=.0) -> bool:
    # Ignore distant rails before projecting the ball onto a finite capsule.
    var radius:=r+R
    if ball.x<minf(a.x,z.x)-radius or ball.x>maxf(a.x,z.x)+radius: return false
    if ball.y<minf(a.y,z.y)-radius or ball.y>maxf(a.y,z.y)+radius: return false
    var nearest:=Geometry2D.get_closest_point_to_segment(ball,a,z)
    return _contact(nearest,r,factor,Vector2.ZERO,force)

func _bat(i: int,h: float,pushed: bool) -> void:
    var a:=LEFT if i==0 else RIGHT
    var prev:=_tip(i)
    if pushed and pad[i]==.0:
        note.emit("flip",1.24 if i==0 else 1.44)
    pad[i]=move_toward(pad[i],1. if pushed else .0,h*(15.9 if pushed else 9.3))
    if ball.y<539. or ball.y>657.: return
    var end:=_tip(i)
    var p:=Geometry2D.get_closest_point_to_segment(ball,a,end)
    var fraction:=p.distance_to(a)/LENGTH
    var contact_speed:=(end-prev)*fraction/h
    if _contact(p,9.,.66,contact_speed*.59):
        if pushed and contact_speed.y< -26.:
            velocity.y=minf(velocity.y,-520.-fraction*310.)
            velocity.x+=(1. if i==0 else -1.)*(244.*fraction-77.)
            taps+=1
            score+=500
            note.emit("flip",1.66)
            lit[i]=.15

func _bumper_hit(i: int) -> void:
    impacts+=1
    hit[i]=.195
    var first:=(mask&(1<<i))==0
    mask|=1<<i
    var value:=(910 if first else 340)*(3 if frenzy>.0 else 1)
    if taps==0: value=value/4
    score+=value
    spray(ball,accent,10)
    if mask==(1<<bumpers.size())-1:
        mask=0
        sets+=1
        score+=4200 if taps>0 else 720
        frenzy=7.
        pop("ORBIT ×3" if space else "GLUT ×3",accent,"go",1.46)
    else:
        note.emit("bell",2.+.37*i)

func _simulate(h: float,axis: float) -> void:
    if space:
        bumpers[1].y=260.+27.*sin(time*2.15)
        bumpers[2].y=260.-27.*sin(time*2.15)
    for i in 2:
        _bat(i,h,down[i]>.0 or (axis< -.28 if i==0 else axis>.28))
    if launch or drain>.0: return
    velocity.y+=h*(GRAVITY if not space else GRAVITY*.91)*(1.+minf(.5,elapsed*.012))
    velocity*=1.-h*.12
    velocity=velocity.limit_length(LIMIT)
    ball+=h*velocity
    var wall:=false
    for rail: Array in TRACKS:
        for i in range(1,rail.size()):
            if _segment(rail[i-1],rail[i],5.,.82): wall=true
    if wall and bounce<=.0:
        note.emit("click",.65)
        bounce=.055
    for i in 2:
        var rail: Array=SLINGS[i]
        for j in range(1,rail.size()):
            var kick:=172. if lit[i]<=.0 else .0
            if _segment(rail[j-1],rail[j],5.,.78,kick) and kick>.0:
                note.emit("pop",1.13)
                score+=120
                lit[i]=.14
    for i in bumpers.size():
        if _contact(bumpers[i],27.,.91,Vector2.ZERO,174. if hit[i]<=.0 else .0) and hit[i]<=.0:
            _bumper_hit(i)
    for side: int in [-1,1]:
        var x:=192.+side*136.
        if _contact(Vector2(x,345.),10.,.79,Vector2.ZERO,118.) and bounce<=.0:
            score+=210
            note.emit("click",1.57)
            bounce=.09
    if ball.y>654. or (ball.y>614. and (ball.x<87. or ball.x>297.)):
        var saved:=reserve and elapsed<4.2
        if not saved: balls-=1
        reserve=not saved
        drain=1.03
        pop("BALL GERETTET" if saved else ("LETZTE KUGEL" if balls==1 else "AUS"),BLUE if saved else RED,"hit",.75)
    # A balanced bumper crown or a wedged alley must never hold a credit.
    if previous.distance_squared_to(ball)<100.:
        quiet+=h
        if quiet>1.24:
            velocity=Vector2(last_side*225.,-405.)
            last_side*=-1.
            quiet=.0
    else:
        previous=ball
        quiet=.0

func step(dt: float,move: Vector2) -> void:
    super.step(dt,move)
    if not playing or over: return
    if drain>.0:
        drain=maxf(.0,drain-dt)
        if drain<=.0:
            if balls<=0:
                var skill:=3 if taps>=12 and sets>=2 else (2 if taps>=5 else int(taps>0))
                var strokes:="1 Schlag" if taps==1 else "%d Schläge"%taps
                finish(strokes+"   •   "+("1 Serie" if sets==1 else "%d Serien"%sets),skill)
            else: _load_ball()
        return
    if launch: charge+=dt
    else: elapsed+=dt
    for i in 2:
        down[i]=maxf(.0,down[i]-dt)
        lit[i]=maxf(.0,lit[i]-dt)
    for i in hit.size(): hit[i]=maxf(.0,hit[i]-dt)
    tilt=maxf(.0,tilt-dt)
    nudge=maxf(.0,nudge-dt)
    bounce=maxf(.0,bounce-dt)
    frenzy=maxf(.0,frenzy-dt)
    var steps:=maxi(1,ceili(dt/MAX_STEP))
    for j in steps:
        _simulate(dt/steps,move.x)
    if not launch:
        old.append(ball)
        if old.size()>9: old.pop_front()

func _steel(b: Ink,line_: Array) -> void:
    var chain:=PackedVector2Array(line_)
    b.d.draw_polyline(chain,DARK,17.,true)
    b.d.draw_polyline(chain,CHROME,10.,true)
    b.d.draw_polyline(chain,Color("584865"),6.,true)
    b.d.draw_polyline(chain,WHITE,1.7,true)

func _print(b: Ink) -> void:
    for j in 35:
        var a:=TAU*j/35.
        var v:=Vector2.from_angle(a)*491.
        b.line(192,275,192+v.x,275+v.y,Color(edge,.11),7.)
    if space:
        for j in 37:
            b.star(34+(j*197)%312,110+(j*269)%448,2.+j%5,Color(WHITE,.66))
        b.ring(192,257,116,edge,2.)
        b.ring(192,257,109,edge,1.)
        b.shift(192,253,1.,-.41)
        b.poly([Vector2(0,-59),Vector2(13,1),Vector2(43,27),Vector2(44,40),Vector2(0,29),Vector2(-44,40),Vector2(-43,27),Vector2(-13,1)],Color(accent,.35))
        b.box(-6,-23,12,51,Color(WHITE,.54))
        b.shift()
    else:
        for side: int in [-1,1]:
            for i in 4:
                var x:=192+side*(20+i*15)
                var y:=430+i*10
                b.poly([Vector2(x,y),Vector2(x+side*25,y-49),Vector2(x+side*29,y-19),Vector2(x+side*67,y-68),Vector2(x+side*45,y+22)],Color(edge,.48-i*.06))
        b.ring(192,297,73,edge,3.)
        b.ring(192,297,65,accent,2.)
    b.title("60329" if space else "SCHWEFEL",192,482,37,Color(accent,.82),145)
    b.title("RAUMFÄHRE" if space else "PECH &",192,451,21,Color(WHITE,.87),154)

func paint(b: Ink) -> void:
    b.box(0,0,WIDTH,720,base)
    _print(b)
    for v: Array in TRACKS: _steel(b,v)
    for i in 2:
        var path: Array=SLINGS[i]
        b.poly(PackedVector2Array(path.slice(0,3)),accent if lit[i]>.0 else edge)
        _steel(b,path)
        var x:=56 if i==0 else 328
        b.dot(x,345,12,edge)
        b.dot(x,345,6,WHITE)
        for j in 5:
            b.dot(x,208+j*22,4,accent if j==int(time*8.)%5 else edge)
        var start:=LEFT if i==0 else RIGHT
        var end:=_tip(i)
        b.line(start.x,start.y,end.x,end.y,DARK,24.)
        b.line(start.x,start.y,end.x,end.y,edge,19.)
        b.line(start.x,start.y,end.x,end.y,accent if pad[i]>.0 else WHITE,12.)
        b.dot(start.x,start.y,14,edge)
        b.dot(start.x,start.y,8,CHROME)
        b.dot(end.x,end.y,9,edge)
        b.dot(end.x,end.y,6,WHITE)
    for i in bumpers.size():
        var p:=bumpers[i]
        var col:=accent if (mask&(1<<i) or frenzy>.0) else edge
        if hit[i]>.0: b.halo(p.x,p.y,72,col)
        b.dot(p.x,p.y+5,31,DARK)
        b.dot(p.x,p.y,28,CHROME)
        b.dot(p.x,p.y,25,col)
        b.dot(p.x,p.y,18,DARK)
        b.ring(p.x,p.y,14,col,2.)
        b.star(p.x,p.y,10,WHITE if hit[i]>.0 else col)
    if launch:
        b.box(66,545,252,11,DARK)
        b.box(285,545,33,11,accent)
        b.box(66+248.*_meter(),541,5,19,WHITE)
        b.box(87,385,210,39,DARK)
        b.text("BALL STARTEN",192,413,23,accent,193,0,b.mono)
    if frenzy>.0:
        b.box(20,65,344.*frenzy/7.,6,accent)
        b.text("×3",192,118,29,accent,58,0,b.mono)
    if drain<=.0:
        for i in old.size():
            if frenzy>.0:
                b.dot(old[i].x,old[i].y,i+4,Color(edge,.08*i))
                b.star(old[i].x+sin(i+time*28.)*13.,old[i].y+cos(i+time*28.)*13.,4,accent)
            else:
                b.dot(old[i].x,old[i].y,(i+2)*.86,Color(accent,.056*i))
        if frenzy>.0: b.halo(ball.x,ball.y,31,accent)
        b.dot(ball.x+3,ball.y+5,R+1,DARK)
        b.dot(ball.x,ball.y,R,WHITE)
        b.dot(ball.x+1,ball.y+1,R-1,Color("7291b1"))
        b.dot(ball.x-1,ball.y-3,6,WHITE)
        b.dot(ball.x+3,ball.y+5,2,accent)
    particles(b)
    b.box(0,0,WIDTH,64,DARK)
    b.text("%07d"%score,17,45,36,accent,193,1,b.mono)
    for j in 3:
        b.dot(285+j*30,31,9,WHITE if j<balls else Color("50395b"))
    for j in 12:
        b.box(18+j*16,51,13,5,accent if j<taps else Color("63405e"))
    for j in 2:
        b.star(222+j*23,52,9,accent if sets>j else Color("63405e"))
    b.box(0,659,WIDTH,61,DARK)
    b.box(0,659,WIDTH*(1.-nudge/1.1),4,accent)
    var hint:="STOSS" if nudge<=.0 else "..."
    if launch: hint="IM GOLD STARTEN" if not space else "IM BLAU STARTEN"
    elif elapsed<4.2 and reserve: hint="BALLSCHUTZ"
    if burst>.0: hint=banner
    b.text(hint,192,698,24,color if burst>.0 else accent,345,0,b.mono)
