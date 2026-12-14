extends "res://play/daddel_runde.gd"
## Nachtlinie. Each six-beat block is one fare, with a second chance at
## both ends. The road is authored as a guaranteed route plus optional
## traffic. Distances, scoring and lane changes use simulation time.
const Radio=preload("res://play/daddel_funk.gd")
const City=preload("res://play/daddel_main.gd")
const STOPS:=["Wiesenhüttenplatz","Friedensbrücke","Museumsufer","Eiserner Steg","Alte Brücke","Sachsenhausen","Flößerbrücke","Osthafen","Honsellbrücke"]
const CARS:=[Color("de487d"),Color("7e71db"),Color("388eaf"),Color("dc593a"),Color("9d9cc6")]
const PAINT:=[YELLOW,BLUE,RED,PURPLE]
const GAP:=32.
const FIRST:=54.
const PER_STOP:=6
const COUNT:=54
const END:=FIRST+GAP*(COUNT-1)+15.
const ROAD:=257.
const TYRE:=578.
const STRIPE:=236.
const LANE_TIME:=.169
const CLUB_BEST:=88410
var city:=City.new()
var paint_id:=0
var waves: Array[Vector3i]=[] # good lane, blocked lane bits, car model
var wave:=0
var position:=.0
var speed:=19.
var lane:=.0
var target:=0
var steer:=.0
var hold:=.0
var last_dir:=0
var chain:=0
var delivered:=0
var customer:=false
var dropped:=false
var charge:=0
var boost:=.0
var accident:=.0
var clock:=51.
var trouble:=0
var gems:=0
var pushed:=0
var near:=.0
var brake:=.0
var invulnerable:=.0
var clean:=true
var wish_gems:=0
var wish_speed:=false
var tipped:=0
var stop_tap:=.0
var turns:=0
var message:=.0
var reward:=0
var place:=5
var passing:=.0

func _init(seed_value:=69,livery:=0) -> void:
    rng.seed=seed_value
    paint_id=livery
    var best:=0
    var last:=0
    for i in COUNT:
        var part:=i%PER_STOP
        last=best
        if i>0 and part!=1 and part!=5:
            var turn:=rng.randi_range(-1,1)
            if turn==0 and i%3!=0: turn=1 if best<1 else -1
            if absi(best+turn)>1: turn=-turn
            best+=turn
        var blocked:=0
        if i>1:
            var side:=1 if best<1 else -1
            if best==0 and rng.randf()<.5: side=-1
            blocked=1<<(side+1)
            if i>=11 and (i%7==3 or (i>26 and part in [2,3])) and last==best:
                blocked=7^(1<<(best+1))
            if part==0 and i<16: blocked=0
        waves.append(Vector3i(best,blocked,rng.randi_range(0,4)))

func _steer(dir: int) -> void:
    if absi(target+dir)<=1:
        turns+=1
        note.emit("click",.82 if dir<0 else .94)
    target=clampi(target+dir,-1,1)
    last_dir=dir
    hold=.325

func key(k: Key) -> void:
    if k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
        _steer(-1 if k in [KEY_LEFT,KEY_A] else 1)
    elif k in [KEY_DOWN,KEY_S]:
        stop_tap=.52
    elif k in [KEY_SPACE,KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_UP,KEY_W]:
        if charge==3 and boost<=.0:
            boost=3.45
            charge=0
            pushed+=1
            accident=.0
            pop("SONDERFAHRT!",BLUE,"go",1.24)
        elif boost<=.0:
            pop("Turbo   %d / 3 Sterne"%charge,YELLOW,"click",.65)

func _prize(i: int) -> int:
    # 0 = free strip, 1 = hail, 2 = star, 3 = destination
    var part:=i%6
    if i/6>wave/6:
        return 1 if part<2 else (3 if part>=4 else 2)
    if part<2 and not customer: return 1
    if part>=4 and not dropped and customer: return 3
    return 2 if part!=5 else 0

func _met(id: int) -> bool:
    match id:
        1: return not wish_speed
        2: return wish_gems>=2
        3,8: return boost>.0
        4,7: return brake>.38
        5: return clean
        6: return wish_gems>=3
    return true

func _score(i: int) -> void:
    var marked:=waves[i]
    var right:=absf(lane-marked.x)<=.51
    var item:=_prize(i)
    var turbo:=boost>.0
    var collision:=false
    for l in range(-1,2):
        if absi(l-roundi(lane))==0 and absf(l-lane)<.53 and marked.y&(1<<(l+1)):
            collision=true
    var point:=Vector2(_axis(.0)+lane*STRIPE,TYRE-50.)
    if collision and not turbo and invulnerable<=.0:
        accident=.79
        invulnerable=1.38
        chain=0
        trouble+=1
        clean=false
        clock=maxf(.0,clock-3.)
        spray(point,RED,22)
        pop("Blechschaden   −3 s",RED,"hit")
    elif right or turbo:
        if item==1:
            customer=true
            wish_speed=turbo
            wish_gems=0
            score+=660
            spray(point,YELLOW,15)
            pop("%s steigt ein"%Radio.PEOPLE[i/6],YELLOW,"coin",.88)
        elif item==2:
            gems+=1
            if customer: wish_gems+=1
            score+=840 if turbo else 420
            if not turbo:
                charge=mini(3,charge+1)
            spray(point,YELLOW,9)
            note.emit("pop",.86+.13*charge)
        elif item==3:
            dropped=true
            customer=false
            delivered+=1
            chain+=1
            var extra: int=Radio.EXTRA[i/6] if _met(i/6) else 0
            reward=extra
            message=1.4
            if extra>0: tipped+=1
            var bonus:=3950+mini(chain,5)*510+(480 if clean else 0)+(1150 if turbo else 0)+extra
            score+=bonus
            clock+=4.
            spray(point,BLUE,26)
            pop("+%s   •   +4 s"%Ink.number(bonus),BLUE,"go",1.+.04*chain)
    elif marked.y and absf(steer)>.01 and not collision:
        score+=180
        near=.55
    if i%6==5:
        if not dropped:
            chain=0
            customer=false
            pop("Fahrt verpasst",RED,"click",.52)
        dropped=false
        clean=true

func step(dt: float,move: Vector2) -> void:
    super.step(dt,move)
    if not playing or over: return
    var dir:=roundi(move.x)
    hold-=dt
    if dir==0:
        last_dir=0
    elif dir!=last_dir or hold<=.0:
        _steer(dir)
    var prev:=lane
    lane=move_toward(lane,target,dt/LANE_TIME)
    steer=lerpf(steer,(lane-prev)*LANE_TIME/maxf(.001,dt),1.-exp(-dt*17.))
    near=maxf(.0,near-dt)
    invulnerable=maxf(.0,invulnerable-dt)
    accident=maxf(.0,accident-dt)
    boost=maxf(.0,boost-dt)
    message=maxf(.0,message-dt)
    passing=maxf(.0,passing-dt)
    stop_tap=maxf(.0,stop_tap-dt)
    if customer and boost>.0: wish_speed=true
    brake=move_toward(brake,1. if stop_tap>.0 else clampf(-move.y,.0,1.),dt*7.)
    var fast:=1.52 if boost>.0 else 1.-brake*.29
    var pace:=(19.+10.*position/END)*fast*(.26 if accident>.26 else 1.)
    speed=move_toward(speed,pace,dt*(83. if accident>.0 else 37.))
    position+=speed*dt
    clock=maxf(.0,clock-dt)
    while wave<COUNT and FIRST+wave*GAP<=position:
        _score(wave)
        wave+=1
    var rank:=Radio.rank(score)
    if rank<place:
        place=rank
        passing=1.55
        note.emit("coin",1.14)
    if position>=END or clock<=.0:
        var complete:=position>=END
        if complete: score+=3500+floori(clock*90.)
        var wishes:="1 Wunsch" if tipped==1 else "%d Wünsche"%tipped
        var summary:="%d / 9 Fahrten   •   %s   •   %d Rempler"%[delivered,wishes,trouble]
        if complete: summary="Ziel!   "+summary
        else: summary="Zeit um   •   "+summary
        finish(summary,3 if score>CLUB_BEST else (2 if delivered>=6 else int(delivered>=2 and turns>0)))

func _axis(z: float) -> float:
    var road:=position if playing else time*19.
    var curve:=sin(road*.012)+.5*sin(road*.023)
    return 480.-lane*65.+(1.-exp(-z*.022))*curve*111.

func _scale(z: float) -> float:
    return 1./(1.+.036*z)

func _y(z: float) -> float:
    return ROAD+_scale(z)*(TYRE-ROAD)

func _at(z: float,l: float) -> Vector2:
    return Vector2(_axis(z)+STRIPE*l*_scale(z),_y(z))

func _stripe(b: Ink,z1: float,z2: float,l1: float,l2: float,c: Color) -> void:
    b.poly([_at(z1,l1),_at(z1,l2),_at(z2,l2),_at(z2,l1)],c)

func _asphalt(b: Ink) -> void:
    var wet:=position>780. and position<1430.
    # Splitting at each reflector row keeps the painted edge fixed to its bend.
    var road:=position if playing else time*19.
    var phase:=fposmod(road,8.)
    for j in range(26,-2,-1):
        var z:=maxf(j*8.-phase,-9.6)
        var end:=(j+1)*8.-phase
        if end<=z: continue
        var even:=posmod(j+floori(road/8.),2)
        var col:=Color("2b2043") if even else Color("281d40")
        if wet: col=Color("222443") if even else Color("20213d")
        _stripe(b,z,end,-1.62,1.62,col)
        _stripe(b,z,end-.16 if end-z>.16 else end,-1.59,1.59,Color(BLUE if wet else RED,.024))
        for sign_: int in [-1,1]:
            var a:=sign_*1.
            _stripe(b,z,end,a*1.52,a*1.59,RED if even else WHITE)
            _stripe(b,z,end,a*1.47,a*1.49,YELLOW)
            if z<end-3.:
                _stripe(b,z,end-3.,a*.49,a*.51,Color(WHITE,.79))
            if wet and even:
                _stripe(b,z,end,a*1.25,a*1.38,Color(BLUE,.05))
    for j in range(13,-1,-1):
        var z:=j*15.-fposmod(road,15.)
        if z< -6.: continue
        var s:=_scale(z)
        for side: int in [-1,1]:
            var p:=_at(z,side*1.68)
            b.line(p.x,p.y,p.x,p.y-252*s,DARK,9*s)
            b.line(p.x-side*2*s,p.y-4*s,p.x-side*2*s,p.y-247*s,BLUE,2.4*s)
            var tip:=p+Vector2(-side*78,-275)*s
            b.line(p.x,p.y-248*s,tip.x,tip.y,DARK,9*s)
            b.halo(tip.x,tip.y,s*44,YELLOW)
            b.box(tip.x-18*s,tip.y,36*s,7*s,WHITE)
            b.line(p.x,p.y,p.x+side*40*s,p.y+78*s,Color(BLUE,.16),13*s)
    if wet:
        for i in 82:
            var x:=fposmod(i*127.3-time*352.,960.)
            var y:=fposmod(i*67.7+time*1178.,612.)+42.
            b.line(x,y,x-5,y+20,Color(WHITE,.15),1.6)

func _bridge(b: Ink,z: float) -> void:
    var s:=_scale(z)
    var centre:=_axis(z)
    var y:=_y(z)
    var high:=y-530.*s
    b.box(0,high-31*s,960,34*s,DARK)
    b.box(0,high-9*s,960,4*s,RED)
    for j in range(-6,7):
        var x:=centre+107*j*s
        b.box(x,high-57*s,5*s,29*s,DARK)
        b.box(x,high-5*s,29*s,3*s,YELLOW)
    b.box(0,high-53*s,960,3*s,DARK)
    b.box(0,high-92*s,960,2*s,DARK)
    city.tram(b,centre+(z-38.)*6.*s,high-32*s,s)
    for sign_: int in [-1,1]:
        var x:=centre+sign_*396.*s
        b.box(x-30*s,high,60*s,y-high,DARK)
        b.box(x-sign_*26*s-4*s,high,8*s,y-high,RED)
        b.line(x,high+84*s,x-sign_*114*s,high,DARK,24*s)

func _gate(b: Ink,z: float,i: int) -> void:
    var w:=waves[i]
    var item:=_prize(i)
    var s:=_scale(z)
    for l in range(-1,2):
        if w.y&(1<<(l+1)):
            var at:=_at(z,l)
            var col: Color=CARS[(w.z+l+1)%5]
            city.car(b,at.x,at.y,s*.97,col,false,time,.0,.0,w.z==2)
    if item==0: return
    var p:=_at(z,w.x)
    var bob:=sin(time*6.+i)*5.
    var c:=BLUE if item==3 else YELLOW
    b.shift(p.x,p.y,s)
    b.poly([Vector2(-99,0),Vector2(-90,-14),Vector2(90,-14),Vector2(99,0)],c)
    if item==1 or item==3:
        for side: int in [-1,1]:
            b.box(side*92-4,-134,8,121,c)
            b.box(side*92-2,-134,4,121,WHITE)
            b.line(side*89,0,side*109,65,Color(c,.22),13.)
        b.box(-100,-164,200,45,DARK)
        b.box(-96,-160,192,37,c)
        b.text("TAXI!" if item==1 else "ZIEL",-1,-130,37,DARK,173,0,b.display)
        if item==1:
            b.dot(-5,-87+bob,12,YELLOW)
            b.line(-6,-74+bob,-6,-37,YELLOW,16.)
            b.line(-6,-39,-18,-12,YELLOW,9.)
            b.line(-6,-39,8,-12,YELLOW,9.)
            b.line(-5,-65,17,-79,YELLOW,10.)
            b.line(17,-79,24+bob,-105,YELLOW,8.)
            b.box(-40,-39,22,25,YELLOW)
        else:
            for j in 8:
                b.box(j*21-84,-22-(j%2)*14,21,14,WHITE)
            for j in 2:
                b.line(-37,-96+j*24,0,-74+j*24,BLUE,10.)
                b.line(37,-96+j*24,0,-74+j*24,BLUE,10.)
    else:
        b.halo(0,-68+bob,73,YELLOW)
        b.ring(0,-68+bob,42,YELLOW,5.)
        b.star(0,-68+bob,36,YELLOW)
        b.star(0,-68+bob,17,WHITE)
    b.shift()

func _dashboard(b: Ink) -> void:
    b.box(0,0,960,68,DARK)
    b.box(0,66,960,3,Color(RED,.92))
    b.text("%06d"%score,27,48,41,YELLOW,196,1,b.mono)
    var stop:=mini(wave/6,8)
    b.text(STOPS[stop].to_upper(),480,39,32,WHITE,408,0,b.display)
    b.text("%02d s"%ceili(clock),932,48,40,RED if clock<=10. else WHITE,170,-1,b.mono)
    for j in 9:
        b.box(307+j*39,50,34,6,BLUE if j<stop else YELLOW if j==stop else Color("674267"))
    if burst>.0:
        var sz:=28+int(exp(-(.94-burst)*18.)*7.)
        b.box(386,81,376,48,Color(DARK,.91))
        b.text(banner,574,115,sz,color,358)
    if customer and wave<COUNT:
        Radio.passenger(b,stop,time,_met(stop))
    elif message>.0 and reward>0:
        b.box(16,81,332,58,Color(DARK,.94))
        b.text("Wunsch erfüllt   +%s"%Ink.number(reward),182,120,23,BLUE,312)
    if passing>.0:
        b.box(775,82,168,43,DARK)
        b.text("PLATZ %d"%(place+1),859,113,23,YELLOW,157,0,b.mono)
    if near>.0: b.text("KNAPP! +180",126,522,21,BLUE,172)
    # The next mark also has a flat tell, readable when the bonnet covers it.
    if wave<COUNT:
        var kind:=_prize(wave)
        var arrow: String=["‹","•","›"][waves[wave].x+1]
        if kind>0:
            var c:=BLUE if kind==3 else YELLOW
            var x:=480.+waves[wave].x*176.
            b.box(x-51,595,102,36,DARK)
            b.box(x-47,598,94,30,c)
            b.text(["","TAXI","STERN","ZIEL"][kind],x,621,20,DARK,87,0,b.mono)
            if arrow!="•": b.text(arrow,x+waves[wave].x*60,625,36,c)
    b.box(0,642,960,78,DARK)
    b.box(0,642,960,2,Color(BLUE,.68))
    b.text("%d/9  FAHRTEN"%delivered,25,689,25,WHITE,236,1,b.mono)
    b.text("SERIE ×%d"%chain,926,689,25,BLUE if chain else GREY,218,-1,b.mono)
    for j in 3:
        var x:=363+j*39
        b.star(x,680,16,YELLOW if j<charge else Color("63416b"))
    var fuel: String="TURBO!" if boost>.0 else ("BEREIT!" if charge==3 else "TURBO")
    b.text(fuel,552,690,28,BLUE if boost>.0 else YELLOW if charge==3 else GREY,145,0,b.display)
    if boost>.0: b.box(347,702,267.*boost/3.45,5,BLUE)

func paint(b: Ink) -> void:
    var palette:=0 if position<465. else 1 if position<890. else 2 if position<1420. else 3
    var base:=ROAD+34.
    var pan:=position*.14+lane*11.+sin(time*.36)*32.
    var next_zone: float=[465.,890.,1420.,5000.][palette]
    var fade:=smoothstep(next_zone-109.,next_zone,position)
    city.skyline(b,time,base,palette,pan,724.-position*.25,fade)
    city.water(b,time,base,450.,palette)
    if position>1100.:
        city.crane(b,1090.-(position-1100.)*.63,base,.88,time)
        city.crane(b,1227.-(position-1100.)*.64,base,.67,time)
    var boat:=fposmod(43.+time*32.,1141.)-139.
    city.cutter(b,boat,base+73.,.77,time)
    city.cutter(b,fposmod(643.+time*27.,1141.)-139.,base+32.,.58,time)
    _asphalt(b)
    if not playing:
        var x:=480.+32.*sin(time*1.53)
        city.car(b,x,431.+1.72*sin(time*9.),1.79,PAINT[paint_id],true,time,.18*cos(time*1.53))
        return
    var z_bridge:=fposmod(241.-position,378.)-11.
    var draw_bridge:=z_bridge<155. and z_bridge> -9.
    for i in range(mini(wave+4,COUNT-1),wave-1,-1):
        var z:=FIRST+GAP*i-position
        if z>154.: continue
        if draw_bridge and z_bridge>=z:
            _bridge(b,z_bridge)
            draw_bridge=false
        _gate(b,z,i)
    if draw_bridge: _bridge(b,z_bridge)
    if boost>.0:
        for i in 27:
            var z:=fposmod(i*7.52-time*64.,47.)-6.
            var p:=_at(z,(-1. if i%2 else 1.)*(1.71+i*.026))
            b.line(p.x,p.y,p.x+(p.x-480.)*.32,p.y+75.,Color(BLUE,.54),3.)
    var car_x:=_axis(.0)+lane*STRIPE+sin(time*55.)*accident*11.
    city.car(b,car_x,TYRE+sin(time*17.)*1.4,1.04,PAINT[paint_id],true,time,steer+.49*accident*sin(time*36.),boost)
    if brake>.2 and boost<=.0:
        for u in [-59,59]:
            b.halo(car_x+u,TYRE-31.,39,RED)
            b.box(car_x+u-16.,TYRE-36.,32,6,WHITE)
        b.box(car_x-25,TYRE-59.,50,6,RED)
    particles(b)
    if accident>.0: b.box(0,0,960,720,Color(RED,accident*.19))
    if playing: _dashboard(b)
