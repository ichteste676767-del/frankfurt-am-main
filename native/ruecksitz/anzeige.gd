extends RefCounted
## The small meter uses the same free corner as the other transport
## instruments. The subtitle stays between it and the mini map at 1440.
const GOLD:=Color("ffcc78")
const INK:=Color("111c22")
const PAPER:=Color("fbf6ed")
const GREY:=Color("c0ced4")
const AQUA:=Color("8ee6e3")
var _tray:=StyleBoxFlat.new()
var _cap:=StyleBoxFlat.new()

func _init() -> void:
    _tray.bg_color=Color(INK,.914)
    _tray.set_corner_radius_all(5)
    _tray.set_border_width_all(1)
    _tray.border_color=Color(PAPER,.16)
    _cap.set_corner_radius_all(3)

func _key(d,x: float,y: float,k: String,label: String,bright:=false) -> float:
    var tone:=GOLD if bright else PAPER
    _cap.bg_color=GOLD if bright else Color(PAPER,.119)
    d.draw_style_box(_cap,Rect2(x,y-15.,20.,20.))
    d.words(k,Vector2(x+10.-d.width(k,13,true)*.5,y),13,INK if bright else tone,true)
    d.words(label,Vector2(x+26.,y),14,tone,true)
    return x+39.+d.width(label,14,true)

func _split(d,copy: String,span: float,px: int) -> Array[String]:
    var lines: Array[String]=[]
    var line:=""
    for word in copy.split(" "):
        var next:=line+" "+word if not line.is_empty() else word
        if d.width(next,px)>span and not line.is_empty():
            lines.append(line)
            line=word
        else: line=next
    lines.append(line)
    # Keep a short last word with its phrase on the compact canvas.
    if lines.size()>1:
        while d.width(lines[-1],px)<span*.36:
            var split:=lines[-2].rfind(" ")
            if split<1: break
            var joined:=lines[-2].substr(split+1)+" "+lines[-1]
            if d.width(joined,px)>span: break
            lines[-2]=lines[-2].left(split)
            lines[-1]=joined
    return lines

func draw(ride,d) -> void:
    var hud=d._play_overlay
    var x: float=hud.right-300.
    var y: float=hud.bottom-117.
    var boarding: bool=ride.phase!=ride.RIDE
    if boarding: y+=70.
    var meter:=Rect2(x,y,300.,47. if boarding else 117.)
    var wait: bool=ride.requested or ride.phase==ride.EXIT
    var subject: String="Hier halten" if ride.requested else ride.destination()
    if ride.phase==ride.EXIT: subject="Aussteigen"
    var left: float=maxf(.0,ride.car.goal-ride.car.travel)
    var dist:="8 €  ·  %d m"%ceili(left)
    d.draw_style_box(_tray,meter)
    _cap.bg_color=GOLD
    d.draw_style_box(_cap,Rect2(x+11.,y+10.,26.,20.))
    d.words("17",Vector2(x+16.,y+25.),14,INK,true)
    d.words(subject,Vector2(x+44.,y+25.),16,PAPER,true)
    d.words(dist,Vector2(x+288.-d.width(dist,13,true),y+24.),13,GOLD,true)
    d.draw_rect(Rect2(x+12.,y+37.,276.,2.),Color(PAPER,.16))
    var progress:=clampf(1.-left/maxf(.1,ride.car.goal),.0,1.)
    d.draw_rect(Rect2(x+12.,y+37.,276.*progress,2.),AQUA)
    if not boarding:
        _key(d,x+12.,y+59.,"V","Rückbank" if ride.lens.view==ride.lens.GLASS else "Fensterplatz")
        _key(d,x+152.,y+59.,"C","Kamera")
        _key(d,x+12.,y+83.,"E","Fenster zu" if ride.lowered else "Fenster auf")
        _key(d,x+152.,y+83.,"B","Film aus" if ride.lens.film else "Stadtfilm")
        _key(d,x+12.,y+107.,"Y","Radio")
        _key(d,x+152.,y+107.,"F","Weiterfahren" if wait else "Halt, bitte",true)
    var voice=ride.driver
    if voice.quiet:
        var note:="3   Weiterbabbeln"
        d.words(note,Vector2(hud.right-d.width(note,14,true),y-13.),14,PAPER,true,true)
        return
    if voice.saying.is_empty(): return
    var space: float=x-hud.map_box.end.x-26.
    var small:=space<458.
    var width:=minf(548.,hud.size.x-2.*hud.edge.x if small else space)
    var left_edge: float=(hud.size.x-width)*.5 if small else x-13.-width
    if not small: left_edge=clampf((hud.size.x-width)*.5,hud.map_box.end.x+13.,left_edge)
    var px:=16 if hud.small else 17
    var rows:=_split(d,voice.saying,width-30.,px)
    var answers: Array=voice.choices
    var height:=38.+rows.size()*21.+(31. if not answers.is_empty() else .0)
    var baseline: float=(hud.bottom-129. if small else hud.bottom)-height
    d.draw_style_box(_tray,Rect2(left_edge,baseline,width,height))
    var edge:=left_edge+15.
    d.words("Nuri",Vector2(edge,baseline+20.),14,GOLD,true)
    var quiet:="3   Ruhe"
    d.words(quiet,Vector2(edge+width-30.-d.width(quiet,13,true),baseline+20.),13,GREY,true)
    var dy:=baseline+42.
    for row in rows:
        d.words(row,Vector2(edge,dy),px,PAPER)
        dy+=21.
    if answers.size()==2:
        var a:=_key(d,edge,dy+7.,"1",answers[0],true)
        _key(d,a+4.,dy+7.,"2",answers[1],true)
