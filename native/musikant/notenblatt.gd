extends RefCounted
## One line for the next action, eight eighth notes and the four actual
## glass colours. The street, hands and existing corner HUD stay visible.
const Duet=preload("res://musikant/duett.gd")
const Score=preload("res://musikant/partitur.gd")
const INK:=Color("0a1c22f3")
const PAPER:=Color("fff1d2")
const DIM:=Color("b8ced1")
const GOLD:=Color("ffcc72")
const TONE:=[Color("ff8970"),Color("ffcc6c"),Color("6fe0bd"),Color("94c7ff")]
var panel:=StyleBoxFlat.new()
var keycap:=StyleBoxFlat.new()

func _init() -> void:
    panel.bg_color=INK
    panel.border_color=Color("dfd0a54b")
    panel.set_border_width_all(1)
    panel.set_corner_radius_all(7)
    panel.shadow_color=Color("00000042")
    panel.shadow_size=4
    keycap.set_corner_radius_all(4)

func _key(d,label: String,at: Vector2,width: float,tint: Color,on: bool) -> void:
    keycap.bg_color=Color(tint,1. if on else .145)
    keycap.border_color=Color(tint,1. if on else .41)
    keycap.set_border_width_all(1)
    d.draw_style_box(keycap,Rect2(at-Vector2(width*.5,12.),Vector2(width,24.)))
    d.words(label,at+Vector2(-d.width(label,14,true)*.5,5.),14,INK if on else tint,true)

func _headline(t: float,duet: Duet) -> String:
    if duet.mode==Duet.ARMED:
        return "Spiel los! Lotte merkt sich einen Takt."
    if duet.mode==Duet.LOOP:
        if t<duet.start+Duet.BAR: return "Dein Motiv   ·   Lotte hört zu"
        if floori((t-duet.start)/Duet.BAR)%2==1: return "Lotte spielt dein Motiv"
        return "Lottes Variante   ·   Spiel dazu!"
    if duet.mode==Duet.ANSWER:
        var who:="Erst zuhören" if duet.listening(t) else "Jetzt nachspielen!"
        if t>=duet.start and (t-duet.start)<Duet.BAR: who="Lotte spielt vor"
        if t>=duet.start and duet.listening(t) and fposmod(t-duet.start,Duet.BAR)>=1.8:
            who="Gleich bist du dran"
        return "%s   ·   %d / %d"%[who,duet.round_index(t)+1,Duet.ROUNDS]
    if t<duet.message_until: return duet.message
    return "Spiel mit   ·   "+Score.TITLES[int(fposmod(t,Score.LENGTH)/(Score.BAR*24.))]

func _track(d,duet: Duet,t: float,at: Vector2,w: float) -> void:
    var challenge:=duet.mode==Duet.ANSWER
    var round_no:=duet.round_index(t)
    var row: Array=duet.calls[round_no] if challenge else duet.pattern
    if not challenge and t>=duet.start+Duet.BAR and floori((t-duet.start)/Duet.BAR)%2==0:
        row=duet.variation
    var phase:=fposmod(t-duet.start,Duet.BAR)/Duet.STEP if t>=duet.start else .0
    var unit:=w/8.
    var offset:=at+Vector2(unit*.5,.0)
    var playing:=challenge and not duet.listening(t)
    for i in 8:
        var p:=offset+Vector2(i*unit,.0)
        var k: int=row[i]
        var lit:=t>=duet.start and absf(phase-i)<.48
        if k<0:
            d.draw_circle(p,3.3 if i%2==0 else 2.,GOLD if lit else Color(DIM,.38))
        else:
            _key(d,str(k+1),p,minf(33.,unit-4.),TONE[k],lit)
            if playing:
                var answer: int=duet.replies[round_no][i]
                if answer>=0 or phase>i+.55:
                    var tint:=Color("84eab0") if answer==k else Color("ef7b6e")
                    d.draw_line(p+Vector2(-9.,15.),p+Vector2(9.,15.),tint,3.)
    var x:=at.x+unit*(phase+.5)
    var cursor:=Vector2(minf(x,at.x+w-2.),at.y-15.)
    d.draw_colored_polygon(PackedVector2Array([cursor,cursor+Vector2(-4.,-5.),cursor+Vector2(4.,-5.)]),GOLD)

func draw(d,t: float,duet: Duet) -> void:
    var compact: bool=d.size.x<1030.
    var w:=clampf(float(d.size.x)*.471,508.,598.)
    var left:=roundf(maxf(230.,(d.size.x-w)*.5))
    var lower: float=clampf(d.size.y*.045,23.,50.)
    if d._intro>.0 or d._caption_left>.0:
        lower+=42.
    var top:=roundf(float(d.size.y)-lower-105.)
    var at:=Vector2(left,top)
    var track:=duet.mode==Duet.LOOP or duet.mode==Duet.ANSWER
    d.draw_style_box(panel,Rect2(at,Vector2(w,105.)))
    var line:=_headline(t,duet)
    var px:=14 if compact or d.width(line,16,true)>w-228. else 16
    d.words("LOTTE",at+Vector2(16.,23.),13,GOLD,true)
    d.words(line,at+Vector2(79.,23.),px,PAPER,true)
    var status:=""
    if duet.mode==Duet.ANSWER or duet.mode==Duet.RESULT:
        status="%d / %d Töne"%[duet.points,duet.maximum]
        if duet.mode==Duet.RESULT and t>=duet.message_until: status="Bestwert   %d / %d"%[duet.best,duet.maximum]
    else:
        status="100 BPM"
    d.words(status,at+Vector2(w-16.-d.width(status,13,true),23.),13,DIM,true)
    var held:=t<duet.flash_until and duet.latest>=0
    var next_key:=-1
    if duet.mode==Duet.ANSWER and t>=duet.start:
        var remaining:=Duet.BAR-fposmod(t-duet.start,Duet.BAR)
        var r:=duet.round_index(t)
        if duet.listening(t) and remaining<.4:
            next_key=duet.calls[r][0]
        elif not duet.listening(t):
            var i:=roundi((Duet.BAR-remaining)/Duet.STEP)
            if i>=0 and i<8 and duet.replies[r][i]<0:
                next_key=duet.calls[r][i]
    for i in 4:
        var centre:=at+Vector2(32.+40.*i,52.)
        _key(d,str(i+1),centre,33.,TONE[i],held and duet.latest==i)
        if i==next_key:
            d.draw_line(centre+Vector2(-12.,15.),centre+Vector2(12.,15.),TONE[i],2.)
    if track:
        _track(d,duet,t,at+Vector2(181.,52.),w-195.)
    else:
        d.words("Gläser anschlagen",at+Vector2(181.,57.),14,DIM,true)
        for i in 4:
            var age:=fposmod(t/Score.BEAT-i,4.)
            var v:=exp(-age*5.)
            d.draw_circle(at+Vector2(w-98.+23.*i,52.),3.8+v*2.7,Color(GOLD,.3+v*.69))
    var record:="R   Takt aufnehmen"
    if duet.mode==Duet.ARMED: record="R   Abbrechen"
    if duet.mode==Duet.LOOP: record="R   Motiv löschen"
    if duet.mode==Duet.ANSWER: record=duet.response if held else "1–4   Nachspielen"
    d.draw_line(at+Vector2(16.,74.),at+Vector2(w-16.,74.),Color(PAPER,.15),1.)
    d.words(record,at+Vector2(16.,94.),14,TONE[2] if held else PAPER,true)
    d.words("Enter   Aufhören" if duet.mode==Duet.ANSWER else "Enter   Wechselspiel",
            at+Vector2(181.,94.),14,PAPER,true)
    d.words("E   Gehen",at+Vector2(w-16.-d.width("E   Gehen",14,true),94.),14,PAPER,true)
