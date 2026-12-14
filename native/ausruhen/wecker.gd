extends RefCounted
## Compact, legible at the edge of frame. The dial is a 24-hour clock.
const GOLD:=Color("ffcc82")
const MILK:=Color("fff5df")
const SKY:=Color("a7d6d7")
const SILVER:=Color("c4ced0")
const BASE:=Color("0d171eef")
const NIGHT:=Color("547188")
var _box:=StyleBoxFlat.new()

func _init() -> void:
    _box.bg_color=BASE
    _box.set_corner_radius_all(11)
    _box.set_border_width_all(1)
    _box.border_color=Color(GOLD,.208)
    _box.shadow_color=Color(.0,.0,.0,.28)
    _box.shadow_size=9

func _time(minute:int) -> String:
    return "%02d:%02d"%[minute/60,minute%60]

func _dial(d,at:Vector2,now:int,end:int) -> void:
    var start:=TAU*now/1440.-PI*.5
    var stop:=TAU*end/1440.-PI*.5
    if stop<=start: stop+=TAU
    d.draw_circle(at,38.,Color("182932"))
    d.draw_arc(at,35.,.0,TAU,92,NIGHT,2.,true)
    d.draw_arc(at,35.,-.064,3.911,73,Color("d69453"),2.,true)
    d.draw_arc(at,29.,start,stop,76,GOLD,2.4,true)
    for i in 24:
        var dir:=Vector2.from_angle(i*TAU/24.)
        d.draw_line(at+dir*(18. if i%6==0 else 21.),at+dir*24.,SILVER if i%6==0 else NIGHT,1.,true)
    d.draw_line(at,at+Vector2.from_angle(stop)*29.,GOLD,1.8,true)
    d.draw_circle(at,2.,GOLD)
    d.draw_circle(at+Vector2.from_angle(start)*29.,2.83,SKY)
    d.draw_circle(at+Vector2.from_angle(stop)*29.,3.41,GOLD)

func _width(d,rows:Array) -> float:
    var span:=20.
    for row in rows:
        span+=d.width(row[0],14,true)+d.width(row[1],14)+28.
    return span

func _keys(d,rows:Array,left:float,base:float) -> void:
    for row in rows:
        d.words(row[0],Vector2(left,base),14,GOLD,true)
        left+=d.width(row[0],14,true)+6.
        d.words(row[1],Vector2(left,base),14,MILK)
        left+=d.width(row[1],14)+22.

func _bed(d,r,at:Vector2) -> void:
    var now:int=r.minutes()
    var end:int=r.wake_minute
    var length:=(end+1440-now)%1440
    if length==0: length=1440
    var later:="morgen" if end<=now else "heute"
    var options:=[["← →","15 Min."],["↑ ↓","1 Std."],["1–4","Tageszeit"],["Leertaste","8 Std."]]
    var actions:=[["Enter","Schlafen"],["C","Blick"],["V","Aussicht"],["L","Licht"],["Tab","HUD"],["E","Aufstehen"]]
    var width:=maxf(520.,maxf(_width(d,options),_width(d,actions)))
    d.draw_style_box(_box,Rect2(at,Vector2(width,157.)))
    _dial(d,at+Vector2(58,55),now,end)
    d.words("WECKER",at+Vector2(114,32),12,SKY,true)
    d.words(_time(end),at+Vector2(112,73),40,MILK,true)
    d.words("%s   ·   %d Std. %02d Min."%[later,length/60,length%60],at+Vector2(260,42),16,GOLD,true)
    d.words("Jetzt  "+_time(now)+"   ·   "+r.game.player.subject.capitalize(),at+Vector2(260,69),15,SILVER)
    d.draw_line(at+Vector2(20,96),at+Vector2(width-20.,96),Color(SKY,.19),1.)
    _keys(d,options,at.x+21.,at.y+118.)
    _keys(d,actions,at.x+21.,at.y+142.)

func _morning(d,r,at:Vector2) -> void:
    var length:=ceili(r._span*60.-.0000001)
    d.draw_style_box(_box,Rect2(at,Vector2(456.,101.)))
    d.words(r.note,at+Vector2(21.,31.),20,MILK,true)
    var stamp:=_time(r.minutes())
    d.words(stamp,at+Vector2(434.-d.width(stamp,18,true),31.),18,SKY,true)
    var sleep:="%d Std. %02d Min. geschlafen"%[length/60,length%60]
    if r.gained>0: sleep+="    ·    +%d Gesundheit"%r.gained
    d.words(sleep,at+Vector2(21.,55.),15,SILVER)
    _keys(d,[["E","Aufstehen"],["C","Blick"],["V","Aussicht"],["Enter","Wecker"]],at.x+21.,at.y+84.)

func _small(d,r,at:Vector2) -> void:
    var sofa:bool=r.spot=="sofa"
    var water:bool=r.game.wohnung.flat.water_running
    var title:String
    var rows:Array
    if sofa:
        title="Über dem Main"
        rows=[["Leertaste","Aufrichten" if r.actor.lean else "Zurücklehnen"],["C","Blick"],["V","Aussicht"],["L","Licht"],["Tab","HUD"],["E","Aufstehen"]]
    else:
        title="Am Wasser"
        rows=[["Enter","Frisch machen"],["Leertaste","Hahn zu" if water else "Hahn auf"],["C","Blick"],["Tab","HUD"],["E","Zurück"]]
    var size:=Vector2(_width(d,rows),81.)
    d.draw_style_box(_box,Rect2(at,size))
    d.words(title,at+Vector2(21.,31.),20,MILK,true)
    var stamp:String=r.game.player.subject.capitalize()+"    ·    "+_time(r.minutes())
    d.words(stamp,at+Vector2(size.x-21.-d.width(stamp,15,true),30.),15,SKY,true)
    _keys(d,rows,at.x+21.,at.y+61.)

func draw(d,r) -> void:
    var screen:Vector2=d.size
    var scale:float=clampf(minf(screen.x/915.,screen.y/634.),.58,1.32)
    scale=minf(scale,screen.x/684.)
    if r.sleeping and r._fade>.0:
        d.draw_rect(Rect2(Vector2.ZERO,screen),Color(.014,.019,.032,r._fade))
    if r.minimal or r.actor.leaving: return
    var space:=screen/scale
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*scale)
    if r.sleeping:
        if r._sky>=.0:
            var time:=_time(r.minutes())
            var x:float=(space.x-d.width(time,27,true))*.5
            d.words(time,Vector2(x,space.y-52),27,MILK,true,true)
            var half:=84.
            var bar:=Vector2(space.x*.5-half,space.y-34.)
            d.draw_line(bar,bar+Vector2.RIGHT*half*2.,Color(BASE,.5),3.)
            d.draw_line(bar,bar+Vector2.RIGHT*half*2.*r._sky,GOLD,2.)
    elif r.lens.window:
        var base:=space.y-27.
        d.draw_style_box(_box,Rect2(Vector2(28.,base-43.),Vector2(374.,43.)))
        _keys(d,[["← → ↑ ↓","Umsehen"],["V","Zurück"],["Tab","HUD"]],49.,base-17.)
    elif r.spot=="bed" and r.actor.seated and not r.actor.settled:
        var base:=space.y-27.
        var mark:="Wecker  "+_time(r.wake_minute)
        d.draw_style_box(_box,Rect2(Vector2(28.,base-43.),Vector2(385.,43.)))
        _keys(d,[["← →",mark],["Enter","Abbrechen" if r.armed else "Schlafen"],["E","Zurück"]],49.,base-17.)
    elif r.rested:
        _morning(d,r,Vector2(28.,space.y-129.))
    elif r.actor.settled:
        var base:=space.y-28.
        if r.spot=="bed":
            _bed(d,r,Vector2(28.,base-157.))
            base-=157.
        else:
            _small(d,r,Vector2(28.,base-81.))
            base-=81.
        if r.note_time>.0:
            d.words(r.note,Vector2(33.,base-19.),17,MILK,true,true)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
