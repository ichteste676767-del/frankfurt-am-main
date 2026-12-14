extends RefCounted
## Quarters match Mainlicht.pcm exactly (12,800 samples at 24 kHz).
## The manual game clock samples the same chart without requiring audio.
const BEAT:=12800./24000.
const CUES:=[0,2,4,6,7,8,10,12,14,15,16,18]
const STEPS:=["QRQRQQRRQRRQ","RQQRRQRRQQRQ","QQRQRQRQQRQR"]
const WINDOW:=.165
const PASS:=8
const PINK:=Color("ff6589")
const GOLD:=Color("ffd790")
const IVORY:=Color("fff3e5")
var running:=false
var hits:=0
var cursor:=0
var chart:=""
var epoch:=.0
var now:=.0
var message:=""
var flash:=.0
var good:=false
var turn:=0

func start(time: float) -> void:
    running=true
    now=time
    epoch=(ceilf(time/BEAT)+3.)*BEAT
    chart=STEPS[turn%STEPS.size()]
    turn+=1
    hits=0
    cursor=0
    flash=.0
    message=""

func due(index: int) -> float:
    return epoch+CUES[index]*BEAT

func _judge(ok: bool,feedback: String) -> void:
    cursor+=1
    if ok:
        hits+=1
    good=ok
    flash=.36
    message=feedback

func press(k: Key) -> bool:
    if not running or cursor>=CUES.size():
        return false
    var delta:=absf(now-due(cursor))
    if delta>WINDOW:
        if flash<=.0:
            message="Zu früh"
            good=false
            flash=.23
        return false
    var correct:=chart[cursor]==("Q" if k==KEY_Q else "R")
    _judge(correct,("Perfekt" if delta<.072 else "Gut") if correct else "Daneben")
    return correct

func tick(time: float,dt: float) -> bool:
    if not running:
        return false
    now=time
    flash=maxf(.0,flash-dt)
    while cursor<CUES.size() and now>due(cursor)+WINDOW:
        _judge(false,"Verpasst")
    if now>due(CUES.size()-1)+BEAT:
        running=false
        return true
    return false

func draw(d) -> void:
    var center:=Vector2(d.size.x*.5,d.size.y*.045+130.)
    var origin:=center-Vector2(236.,42.)
    d.draw_rect(Rect2(origin,Vector2(472.,85.)),Color("170813e6"))
    d.draw_line(origin,origin+Vector2(472.,0.),PINK,2.)
    d.words("NACHTGOLD     /     DANCE BATTLE",origin+Vector2(17.,22.),13,GOLD,true)
    var label:="%d / 12    ·    ab 8 im Geld"%hits
    d.words(label,origin+Vector2(455.-d.width(label,14,true),22.),14,IVORY,true)
    var aim:=origin+Vector2(126.,54.)
    var ring:=GOLD if good else PINK
    var near:=cursor<CUES.size() and absf(due(cursor)-now)<WINDOW
    d.draw_line(aim+Vector2(-28.,0.),aim+Vector2(311.,.0),Color(IVORY,.19),1.)
    d.draw_circle(aim,21.,Color(GOLD,.3 if near else .045))
    d.draw_arc(aim,21.,.0,TAU,48,GOLD if near else IVORY,2.,true)
    if flash>.0:
        d.words(message,origin+Vector2(16.,59.),15,ring,true)
        d.draw_arc(aim,21.+(.36-flash)*40.,.0,TAU,48,Color(ring,flash*2.),2.,true)
    else:
        d.words("Im Kreis",origin+Vector2(16.,59.),14,IVORY,true)
    for i in range(cursor,CUES.size()):
        var offset: float=(due(i)-now)*126./BEAT
        if offset>308.:
            break
        var at:=aim+Vector2(offset,.0)
        var button:=chart[i]
        var ink:=PINK if button=="Q" else GOLD
        d.draw_circle(at,15.5,ink)
        d.words(button,at+Vector2(-.5*d.width(button,18,true),6.),18,Color("220f1c"),true)
