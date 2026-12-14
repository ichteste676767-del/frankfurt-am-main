extends "res://play/daddel_runde.gd"
## Bembelbeben. Move a heavy stoneware jug, catching whole apples and
## pulsing the table to knock falling cores back out of harm's way.
const City=preload("res://play/daddel_main.gd")
const POT:=Color("2260b1")
const LEVEL:=529.
const N:=49
const SEASON:=[Color("ff5669"),Color("94e778"),Color("ff9652"),YELLOW]
var city:=City.new()
var fruit: Array[Vector4]=[] # x, y, vertical speed, kind. -1 = bare core
var tossed: Array[Vector4]=[]
var x:=480.
var vx:=.0
var lean:=.0
var wind:=.0
var old:=480.
var moved:=false
var apples:=0
var streak:=0
var best:=0
var cracked:=0
var spawned:=0
var next:=.6
var pulse:=.0
var cool:=.0
var nudge:=.0
var splash:=.0
var rings:=.0

func _init(seed_value:=60323) -> void:
    rng.seed=seed_value
    fruit=[Vector4(245,248,0,1),Vector4(547,143,0,2),Vector4(702,304,0,0),Vector4(383,409,0,3)]

func start() -> void:
    super.start()
    fruit.clear()

func key(k: Key) -> void:
    match k:
        KEY_A,KEY_LEFT: nudge=-.115
        KEY_D,KEY_RIGHT: nudge=.115
        KEY_SPACE,KEY_UP,KEY_W,KEY_E,KEY_ENTER,KEY_KP_ENTER:
            if cool<=.0:
                pulse=.46
                cool=2.65
                rings=.52
                note.emit("flip",.73)
                note.emit("go",.59)

func _fall() -> void:
    var kind:=rng.randi_range(0,2)
    if spawned%8==5: kind=3
    if spawned>3 and spawned%5==4: kind=-1
    var u:=480. if spawned==0 else clampf(old+rng.randf_range(-319.,319.),105.,855.)
    if kind<0: u=old
    if spawned>0 and absf(u-old)<80. and kind>=0: u=old+(102. if old<480. else -102.)
    fruit.append(Vector4(u,68.,48.+3.6*spawned,kind))
    old=u
    spawned+=1
    next=1.02-.0105*spawned

func step(dt: float,move: Vector2) -> void:
    super.step(dt,move)
    if not playing or over: return
    var direction:=move.x if absf(move.x)>.04 else signf(nudge)
    if absf(direction)>.04: moved=true
    nudge=move_toward(nudge,.0,dt)
    vx=move_toward(vx,direction*672.,dt*(4820. if absf(direction)>.03 else 6200.))
    x=clampf(x+vx*dt,77.,883.)
    if x==77. or x==883.: vx=.0
    lean=lerpf(lean,vx*.000132,1.-exp(-dt*12.))
    wind=.0 if spawned<11 else sin(time*1.7)*72.
    pulse=maxf(.0,pulse-dt)
    rings=maxf(.0,rings-dt)
    cool=maxf(.0,cool-dt)
    splash=maxf(.0,splash-dt)
    next-=dt
    if next<=.0 and spawned<N: _fall()
    for i in range(fruit.size()-1,-1,-1):
        var f:=fruit[i]
        f.z+=372.*dt
        f.y+=f.z*dt
        f.x=clampf(f.x+wind*dt,68.,892.)
        fruit[i]=f
        var distance:=absf(x-f.x)
        var field:=distance<207. and pulse>.0
        if field and f.w<.0 and f.y>229.:
            tossed.append(Vector4(f.x,f.y,247.*signf(f.x-x+.1),-582.))
            score+=640
            fruit.remove_at(i)
            pop("Butzen weg!  +640",BLUE,"pop",.9)
            continue
        if f.y<LEVEL: continue
        fruit.remove_at(i)
        if distance<78. or field:
            if f.w<.0:
                cracked+=1
                streak=0
                splash=.31
                spray(Vector2(x,LEVEL),RED)
                pop("Butzen!  −1 Herz",RED,"hit")
                if cracked>=3: break
            else:
                apples+=1
                streak+=1
                best=maxi(best,streak)
                var bonus:=(1350 if f.w==3 else 350)+mini(10,streak)*85
                score+=bonus
                spray(Vector2(x,LEVEL),SEASON[int(f.w)],11)
                pop(("Goldstück!  " if f.w==3 else "")+"+"+str(bonus),YELLOW,"pop",.82+minf(.8,streak*.073))
        elif f.w>=.0:
            streak=0
            pop("Daneben",RED,"click",.54)
        else:
            score+=320
    for i in range(tossed.size()-1,-1,-1):
        var f:=tossed[i]
        f.x+=f.z*dt
        f.y+=f.w*dt
        tossed[i]=f
        if f.y< -23.: tossed.remove_at(i)
    if cracked>=3 or (spawned==N and fruit.is_empty()):
        var grade:=3 if apples>=36 else (2 if apples>=24 else int(apples>=9))
        var harvest:="1 Apfel" if apples==1 else "%d Äpfel"%apples
        finish(harvest+"   •   beste Serie %d   •   %d Butzen"%[best,cracked],grade if moved else 0)

func _apple(b: Ink,f: Vector4,spin:=.0) -> void:
    b.shift(f.x,f.y,1.,spin+.22*sin(f.y*.018))
    var core:=f.w<.0
    var c: Color=RED if core else SEASON[int(f.w)]
    if f.w==3:
        b.halo(0,0,53,YELLOW)
        b.star(29,-18,13,WHITE)
        b.star(-22,19,10,YELLOW)
    if core:
        b.ring(0,0,37,RED,4.)
        b.box(-9,-17,18,37,WHITE)
        b.box(-17,-21,34,8,RED)
        b.box(-17,16,34,8,RED)
        b.dot(-5,0,3,DARK)
        b.line(-26,-26,26,26,RED,5.)
    else:
        for j in [-9,9]:
            b.dot(j,1,20,DARK)
            b.dot(j,0,18,c.darkened(.22))
            b.dot(j,-4,16,c)
        b.dot(-13,-10,5,WHITE)
    b.line(0,-14,3,-32,DARK,5.)
    b.poly([Vector2(2,-24),Vector2(13,-35),Vector2(25,-35),Vector2(18,-25)],Color("93e470"))
    b.shift()

func _jug(b: Ink) -> void:
    if playing:
        b.shift(x,LEVEL+76.+splash*23.-sin(pulse*6.)*14.,1.,lean+sin(pulse*51.)*pulse*.1)
    else:
        b.shift(480.+24.*sin(time*2.7),344.,1.16,.11*sin(time*2.7))
    b.ring(57,-5,37,WHITE,14.)
    b.ring(57,-5,37,POT,5.)
    b.dot(0,8,74,WHITE)
    b.box(-51,-73,102,58,WHITE)
    b.box(-65,-76,130,13,POT)
    b.box(-62,-72,124,3,BLUE)
    b.box(-49,-54,98,6,POT)
    b.box(-40,71,80,10,POT)
    b.ring(0,10,53,POT,7.)
    b.ring(0,10,44,POT,3.)
    for j in 8:
        var a:=j*PI*.25
        b.dot(sin(a)*22,10+cos(a)*22,9,POT)
        b.dot(sin(a)*21,10+cos(a)*21,3,WHITE)
    b.dot(0,10,11,POT)
    b.dot(0,10,5,YELLOW)
    b.shift()

func paint(b: Ink) -> void:
    city.skyline(b,time,410.,2,12.*sin(time*.36))
    city.water(b,time,410.,310.,2)
    b.box(0,106,960,461,Color(DARK,.32))
    b.box(0,654,960,66,Color("3e1f37"))
    for j in 15:
        b.line(j*82-196,719,j*60,655,DARK,3.)
    b.box(0,651,960,6,YELLOW)
    if rings>.0:
        b.ring(x,LEVEL,207.*(1.-rings/.52),BLUE,4.)
        b.box(x-207,218,414,312,Color(BLUE,rings*.23))
    for f in fruit:
        if not playing:
            f.y+=13.*sin(time*3.+f.x)
            if f.w==3: f.x=313.
        if f.y>180.:
            var size:=9.+f.y*.065
            b.box(f.x-size,LEVEL+2,size*2,5,RED if f.w<.0 else YELLOW)
        _apple(b,f)
    for f in tossed: _apple(b,f,f.y*.028)
    _jug(b)
    particles(b)
    if not playing: return
    b.box(0,0,960,82,DARK)
    b.text("%06d"%score,26,51,39,YELLOW,192,1,b.mono)
    b.text("SERIE ×%d"%streak,480,51,32,WHITE,270,0,b.mono)
    for i in 3: b.heart(812.+44*i,37,17,RED if i<3-cracked else Color("4e284b"))
    b.box(0,75,960.*spawned/N,5,BLUE)
    if burst>.0:
        b.box(314,92,332,41,Color(DARK,.86))
        b.text(banner,480,121,26,color,310)
    if absf(wind)>14.:
        var label:="WIND  >>>" if wind>.0 else "<<<  WIND"
        b.box(24,92,172,40,DARK)
        b.text(label,110,120,23,BLUE,155,0,b.mono)
    b.box(22,669,252,31,DARK)
    b.box(22,669,252.*(1.-cool/2.65),31,BLUE if cool<=.0 else Color("3c738e"))
    b.text("BEBEN",148,693,22,DARK if cool<=.0 else WHITE,233,0,b.mono)
    b.text("1 APFEL" if apples==1 else "%d ÄPFEL"%apples,935,695,29,WHITE,238,-1,b.mono)
