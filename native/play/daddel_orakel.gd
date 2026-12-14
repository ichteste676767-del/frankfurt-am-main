extends "res://play/daddel_runde.gd"
## Match the approaching pair of hearts three times. The receipt always
## reflects the actual precision of those three presses, without a draw.
const LEVELS:=["TIEFGEKÜHLT","BABBELKOPP","FLURFLIRT","HEISSER FEGER","MAIN IN FLAMMEN"]
const INKS:=[BLUE,Color("b5f7c4"),YELLOW,Color("ff8366"),RED]
const VERSES:=[
    ["Der Wind am Main ist schuld.","Zwei Espressi und noch mal."],
    ["Der letzte Satz war gut.","Der vorletzte hätte gereicht."],
    ["Von Tür zu Tür ein Volltreffer.","Jetzt raus aus der Passage!"],
    ["Selbst die letzte 16 wartet,","bis du eingestiegen bist."],
    ["Die Skyline knipst das Licht aus.","Dein Leuchten reicht für zwei."]]
var samples: Array[int]=[]
var verdict:=0
var cursor:=.0
var settle:=.0
var locked:=.0
var target:=1.52

func phase() -> float:
    return clampf(cursor/target,.0,1.8)

func _take() -> void:
    var points:=roundi(100.*clampf(1.-absf(phase()-1.)*2.7,.0,1.))
    samples.append(points)
    score+=points*100
    locked=.46
    note.emit("bell",1.3+points*.017)
    if samples.size()==3:
        verdict=clampi(roundi(score/7500.),0,4)
        settle=.89

func key(k: Key) -> void:
    if settle<=.0 and locked<=.0 and k in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
        _take()

func step(dt: float,move: Vector2) -> void:
    super.step(dt,move)
    if not playing or over: return
    if settle>.0:
        settle=maxf(.0,settle-dt)
        if settle==.0:
            finish(LEVELS[verdict],3 if score>=25900 else 2 if score>=20100 else int(score>=11000))
        return
    if locked>.0:
        locked=maxf(.0,locked-dt)
        if locked==.0:
            target=[1.52,1.28,1.1][samples.size()]
            cursor=.0
        return
    var prev:=phase()
    cursor+=dt
    if prev<.67 and phase()>=.67:
        note.emit("click",1.28)
    if phase()>=1.8: _take()

func paint(b: Ink) -> void:
    b.box(0,0,500,630,Color("311124"))
    for j in 35:
        var ray:=Vector2.from_angle(j*TAU/35.)*497.
        b.line(250,237,250+ray.x,237+ray.y,Color(RED,.13),12.)
    b.box(0,0,500,57,DARK)
    b.text("NACHTSPIEL    •    60329",250,38,21,YELLOW,410,0,b.mono)
    b.title("KUSS-ORAKEL",250,134,64,WHITE,430)
    if over:
        var c: Color=INKS[verdict]
        b.halo(250,241,114,c)
        b.heart(250,238,71,c)
        b.star(222,212,15,WHITE)
        b.box(28,328,444,212,WHITE)
        for i in 28:
            b.dot(34+i*16,328,4,DARK)
            b.dot(34+i*16,540,4,DARK)
        b.text("KUSS-BON   %03d / 300"%(score/100),250,367,21,Color("87294b"),395,0,b.mono)
        b.text(report,250,419,39,DARK,402,0,b.display)
        b.text(VERSES[verdict][0],250,468,24,DARK,392)
        b.text(VERSES[verdict][1],250,500,24,DARK,392)
    else:
        var u:=phase() if playing else (1.+sin(time*2.4)*.68)
        var r:=34.+18.*exp(-8.*absf(1.-u))
        b.ring(250,253,66,YELLOW,3.)
        b.ring(250,253,73,Color(WHITE,.36))
        var drift:=(1.-u)*181.
        b.halo(250,253,111,RED)
        b.heart(250-drift,253,r,RED)
        b.heart(250+drift,253,r,Color(YELLOW,.84))
        if absf(u-1.)<.08:
            b.star(225,234,16,WHITE)
        for j in 3:
            var x:=127+j*123
            b.dot(x,389,39,DARK)
            b.ring(x,389,39,YELLOW if j==samples.size() else RED,3.)
            if j<samples.size():
                b.text(str(samples[j]),x,400,29,WHITE,66,0,b.mono)
            else:
                b.heart(x,389,16,Color(RED,.42))
        b.text("Drück, wenn sich die Herzen",250,484,26,WHITE,431)
        b.text("in der Mitte treffen.",250,520,26,WHITE,431)
    b.box(0,570,500,60,DARK)
    b.text("PULS TREFFEN" if playing and not over else "DREI HERZSCHLÄGE",250,610,23,YELLOW,466,0,b.mono)
