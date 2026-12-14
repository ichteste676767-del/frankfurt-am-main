extends RefCounted

## A small collection of in-engine photographs for the load and pause screens.
## Only keep the visible picture resident. The game has no background renderer
## for menus. Starting an excursion uses the same trip as the player's map.
const INK:=Color("0a141a")
const PAPER:=Color("fff9ed")
const GREY:=Color("b8c5c6")
const GOLD:=Color("ffcc7b")
const MINT:=Color("8bdbd4")
const PHOTO_PATH:="res://content/ansichten/"
const STOPS:=[
    ["gleis","HAUPTBAHNHOF", "Ankunft auf Gleis 12", "M Z",
     "Drück E für den Ausstieg. Geh unter der Hallenuhr durch und folge der Kaiserstraße bis zur Passage.",
     "Im Fernzug starten"],
    ["sechzehn","LINIE 16", "Letzte Runde im Kiez", "M A",
     "Mit E den Ausstieg vormerken. Die Route führt durch die Läden der Kaiserpassage bis an Armins Theke im Gleis 13.",
     "In der Bahn starten"],
    ["passage","KAISERPASSAGE", "Die letzte Platte", "M E",
     "Zu Malik an den Plattenteller oder rüber zu den Automaten? F1 und dann 8 führt dich direkt in die Läden.",
     "Zur Passage"],
    ["rouge","TAUNUSSTRASSE   /   18+", "Hinter dem Vorhang", "M 0",
     "Such dir einen Platz an der Bar oder drück im Saal 7 für einen Tanz. Mit E kannst du dich jederzeit lösen.",
     "Zum Cabaret"],
    ["boot","MAININSEL", "Raus aufs Wasser", "M O",
     "Mit I folgst du dem Fluss. Drück beim ersten Schiff mit „Grüßen“ oder „Ente fangen“ Q. Sieh mit 2 zum Deck.",
     "An Bord gehen"],
    ["wohnen","MAIN TOWER", "Über den Dächern", "M J",
     "Zieh die Vorhänge auf, leg Musik auf und koch dir etwas. Mit I kannst du jemanden in den 45. Stock einladen.",
     "In die Wohnung"]
]
const GUIDE:=[
    ["Unterwegs",[
        ["W A S D","Laufen"],["Umschalt","Sprinten"],["Alt","Gehen oder joggen"],["Leertaste","Springen"],["E","Interagieren"],["F / G","Einsteigen oder Wagen rufen"],
        ["C / V","Kamera oder Augenhöhe"],["M / N","Stadtplan oder Aufträge"],["J","Figur wechseln"],["H / Tab","Anzeige oder Minikarte"],["F3 / F11","Bildrate oder Vollbild"]]],
    ["Frankfurt entdecken",[
        ["F1  →  8","Läden und Treffpunkte finden"],["M  Z  Enter","Im Fernzug starten"],["M  A  Enter","Mit der Linie 16 ankommen"],
        ["M  E  Enter","Zur Kaiserpassage"],["M  R  Enter","Zur Kneipe Gleis 13"],["7","Im Rouge zum Tanz bitten"],
        ["M  7  Enter","Zum Ball am Eisernen Steg"],["E kurz","Doppelpass mit Mila"],["E halten","Zielen und zum Schuss loslassen"],
        ["Q","Vom Boot aus rüberrufen"],["F7","Bildprofil für die Aufnahme"]]],
    ["Leute & Nachtleben",[
        ["F1 oder .","Handy öffnen"],["1","Nachrichten auf dem Handy"],["F2 oder ,","Fotoapparat"],["C","Selfie im Fotoapparat"],["Z","Einzel- oder Doppelporträt"],["B","Babbelduell auf der Straße"],
        ["I","Kiezspaziergang am Bahnhof"],["K / O","Cabaret oder Loge"],["I","Besuch in der Wohnung"],["E","Gespräch am Tresen"]]],
    ["Fahrten",[
        ["F1  7  3","Als Fahrgast ins Taxi"],["F","Im Auto ein- und aussteigen"],["W / S","Gas geben oder bremsen"],["A / D","Lenken"],["Leertaste","Handbremse im Auto"],["Y","Radio wechseln"],
        ["I","Navi, Flusskurs oder Kurier"],["L","Fahrradlicht"],["E","Auf dem Rad klingeln"],["E / F","Taxifenster oder Halt wünschen"]]],
    ["Konflikte",[
        ["Q","Boxen"],["R","Überfall oder Nachladen"],["5 / 6","Ausrüstung wählen"],["X / 0","Wechseln oder wegstecken"],["Rechtsklick","Zielen"],["Links / T","Schießen"],["E","Mit Passanten interagieren"]]]
]
const START:=0
const OPTIONS:=1
const KEYS:=2
var page:=START
var index:=0
var slide:=0
var guide:=0
var _art: ImageTexture
var _key:=""
var _swipe:=.0
var _sign:=1.
var _quit:=false
var _paper: Font
var _brand: Font
var _ink: Font
var _screen:=""

func release() -> void:
    _key=""
    _art=null
    _quit=false
    page=START
    index=0
    _screen=""

func _fonts(d) -> void:
    if _brand: return
    var black:=SystemFont.new()
    black.font_names=PackedStringArray(["Helvetica Neue","Inter","Arial","Noto Sans"])
    black.font_weight=900
    _brand=black
    _paper=d.font
    _ink=d.bold

func _photo(id: String) -> void:
    if _key==id: return
    _key=id
    _art=null
    if DisplayServer.get_name()=="headless": return
    var file:=PHOTO_PATH+id+".jpg"
    if not FileAccess.file_exists(file): return
    var source:=Image.new()
    if source.load_jpg_from_buffer(FileAccess.get_file_as_bytes(file))==OK:
        _art=ImageTexture.create_from_image(source)

func _cover(d,rect: Rect2,shift: float=0.,scale:=1.) -> void:
    if not _art:
        d.draw_rect(rect,Color("19343c"))
        return
    var bounds:=_art.get_size()
    var extent:=rect.size/(maxf(rect.size.x/bounds.x,rect.size.y/bounds.y)*scale)
    var origin:=(bounds-extent)*Vector2(.5+shift,.49)
    d.draw_texture_rect_region(_art,rect,Rect2(origin,extent))

static func _text(d,s: String,where: Vector2,px: float,ink: Color,f: Font,align:=0.,cap:=INF) -> float:
    var n:=maxi(11,roundi(px))
    var w:=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
    if w>cap and w>0.:
        n=maxi(10,floori(n*cap/w))
        w=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
    d.draw_string(f,(where-Vector2(w*align,0.)).round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,ink)
    return w

func _lines(d,s: String,start: Vector2,span: float,px: float,ink: Color) -> float:
    var line:=""
    var y:=start.y
    for word in s.split(" "):
        var next:=line+" "+word if line!="" else word
        if _paper.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(px)).x>span and line!="":
            _text(d,line,Vector2(start.x,y),px,ink,_paper)
            y+=px*1.35
            line=word
        else: line=next
    _text(d,line,Vector2(start.x,y),px,ink,_paper)
    return y

static func _shade(d,rect: Rect2,top: Color,bottom: Color) -> void:
    var a:=rect.position
    var b:=rect.end
    d.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),PackedColorArray([top,top,bottom,bottom]))

static func _eagle(d,p: Vector2,h: float,col: Color) -> void:
    # A small abstract pair of rail wings and a central tower.
    for sign_x in [-1.,1.]:
        var v:=Vector2(sign_x,1.)*h
        for i in 3:
            var y:=i*.195
            var end:=.86-.17*i
            d.draw_colored_polygon(PackedVector2Array([p+v*Vector2(.115,y+.16),p+v*Vector2(end,y),p+v*Vector2(end-.105,y+.16),p+v*Vector2(.115,y+.307)]),col)
    d.draw_rect(Rect2(p+Vector2(-.058,-.04)*h,Vector2(.116,.91)*h),col)
    d.draw_rect(Rect2(p+Vector2(-.026,-.197)*h,Vector2(.052,.182)*h),col)

func load_frame(d) -> void:
    _fonts(d)
    _photo("main")
    var z: Vector2=d.size
    var unit:=minf(z.x/1440.,z.y/868.)
    var x:=z.x*.054
    var y:=z.y*.804
    _cover(d,Rect2(Vector2.ZERO,z),.0,1.04-.038*d._progress)
    _shade(d,Rect2(0.,0.,z.x,z.y*.29),Color(INK,.7),Color(INK,0.))
    _shade(d,Rect2(0.,z.y*.394,z.x,z.y*.606),Color(INK,.0),Color(INK,.97))
    _eagle(d,Vector2(x+unit*20.,z.y*.089),unit*25.,PAPER)
    _text(d,"M A I N H A T T A N",Vector2(x+unit*55.,z.y*.105),18.*unit,PAPER,_ink)
    _text(d,"0 6 9",Vector2(z.x-x,z.y*.105),18.*unit,PAPER,_ink,1.)
    _text(d,"FRANKFURT",Vector2(x-4.*unit,y-28.*unit),98.*unit,PAPER,_brand)
    _text(d,"A M   M A I N",Vector2(x,y+9.*unit),23.*unit,GOLD,_ink)
    var end:=z.x-x
    var h:=z.y*.878
    d.draw_rect(Rect2(x,h,end-x,3.*unit),Color(PAPER,.23))
    d.draw_rect(Rect2(x,h,(end-x)*d._progress,3.*unit),GOLD)
    _text(d,d._status,Vector2(x,h+36.*unit),19.*unit,PAPER,_ink)
    _text(d,"%02d %%"%roundi(100.*d._progress),Vector2(end,h+36.*unit),19.*unit,PAPER,_ink,1.)

func _rows(g) -> Array:
    if page==OPTIONS:
        return [
            ["quality","Grafik",g.graphics_name()],
            ["output","Bildausgabe",g.picture.OUTPUT_NAMES[g.picture.output]],
            ["reconstruction","Bildaufbau",g.picture.name()],
            ["lens","Optik",g.optik.title()],
            ["weather","Wetter",g.weather_name()],
            ["hour","Tageszeit",g.hud._time_string()],
            ["volume","Lautstärke",("%d %%"%roundi(g.volume*100.)) if g.volume>.01 else "Aus"],
            ["fullscreen","Vollbild","F11"],
            ["back","Zurück","Esc"]]
    return [["play","Weiterspielen","Esc"],["map","Stadtplan","M"],["jobs","Aufträge","N"],
        ["body","Figur wechseln","Jessi" if g.player.subject=="kaan" else "Kaan"],
        ["guide","Steuerung","F1"],["config","Einstellungen",""],
        ["quit","Jetzt beenden?" if _quit else "Spiel beenden","Enter" if _quit else ""]]

func _shift(n: int) -> void:
    if page==KEYS:
        guide=wrapi(guide+n,0,GUIDE.size())
    else:
        slide=wrapi(slide+n,0,STOPS.size())
        _swipe=.25
        _sign=signf(n)

func _destination(g) -> int:
    var n=g.nav
    return [n.express_index,n.tram_index,n.arcade_index,9,15,n.home_index][slide]

func handle(d,id: String) -> bool:
    var g=d.game
    if not id.begins_with("pause_") or g.screen!="pause": return false
    var what:=id.trim_prefix("pause_")
    if what!="quit": _quit=false
    match what:
        "next","prev": _shift(1 if what=="next" else -1)
        "guide":
            page=KEYS
            index=4
            guide=0
        "config":
            index=0
            page=OPTIONS
        "back":
            index=5 if page==OPTIONS else 4
            page=START
        "ride":
            if page!=START: return true
            if g.jobs.active>=0:
                g.command("jobs")
            else:
                g.nav.choose(_destination(g))
                g.command("travel")
        "quit":
            if _quit: g.command("quit")
            else: _quit=true
        _:
            var rows:=_rows(g)
            for i in rows.size():
                if rows[i][0]==what:
                    index=i
                    g.command(what)
                    break
    d.queue_redraw()
    return true

func input(d,k: Key) -> bool:
    match k:
        KEY_UP,KEY_W,KEY_DOWN,KEY_S:
            _quit=false
            if page==KEYS: page=START
            index=wrapi(index+(1 if k in [KEY_DOWN,KEY_S] else -1),0,_rows(d.game).size())
        KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
            if page==OPTIONS: return handle(d,"pause_"+_rows(d.game)[index][0])
            _shift(1 if k in [KEY_RIGHT,KEY_D] else -1)
        KEY_ENTER,KEY_KP_ENTER:
            if page==KEYS: return handle(d,"pause_back")
            return handle(d,"pause_"+_rows(d.game)[index][0])
        KEY_SPACE: return handle(d,"pause_ride")
        KEY_F1:
            return handle(d,"pause_back" if page==KEYS else "pause_guide")
        KEY_ESCAPE,KEY_BACKSPACE:
            if _quit:
                _quit=false
                return true
            if page!=START: return handle(d,"pause_back")
            return false
        _: return false
    d.queue_redraw()
    return true

func tick(dt: float,screen: String) -> void:
    if screen!=_screen:
        release()
        _screen=screen
    _swipe=maxf(.0,_swipe-dt)

func _arrow(d,centre: Vector2,unit: float,n: int) -> void:
    var r:=maxf(15.,20.*unit)
    var rect:=Rect2(centre-Vector2.ONE*r,Vector2.ONE*r*2.)
    var hot:=rect.has_point(d._hover)
    d.actions.append([rect,"pause_prev" if n<0 else "pause_next"])
    d.draw_circle(centre,r-.5,GOLD if hot else Color(INK,.78),true,-1.,true)
    d.draw_arc(centre,r-.25,0.,TAU,36,Color(PAPER,.54),1.,true)
    var tip:=Vector2(n*r*.205,.0)
    var off:=Vector2(.0,r*.339)
    d.draw_polyline(PackedVector2Array([centre-tip-off,centre+tip,centre-tip+off]),INK if hot else PAPER,1.9,true)

func _guide(d,box: Rect2,u: float) -> void:
    var p:=box.position
    var e:=box.end
    _text(d,"STEUERUNG     /     %02d   VON   %02d"%[guide+1,GUIDE.size()],p+Vector2(0.,22.*u),17.*u,GOLD,_ink)
    var row: Array=GUIDE[guide]
    _text(d,row[0],p+Vector2(.0,83.*u),42.*u,PAPER,_brand,.0,box.size.x-123.*u)
    _arrow(d,Vector2(e.x-81.*u,p.y+65.*u),u,-1)
    _arrow(d,Vector2(e.x-24.*u,p.y+65.*u),u,1)
    var top:=p.y+123.*u
    var gap:=minf((box.size.y-172.*u)/11.,47.*u)
    for i in row[1].size():
        var info: Array=row[1][i]
        var y: float=top+i*gap
        d.draw_line(Vector2(p.x,y),Vector2(e.x,y),Color(PAPER,.155),1.)
        _text(d,info[0],Vector2(p.x,y+gap*.655),20.*u,MINT,_ink,.0,box.size.x*.315)
        _text(d,info[1],Vector2(p.x+box.size.x*.36,y+gap*.655),21.*u,PAPER,_paper,.0,box.size.x*.639)
    var back:=Rect2(p.x,e.y-42.*u,box.size.x,47.*u)
    d.actions.append([back,"pause_back"])
    _text(d,"Esc   Zurück",Vector2(p.x,e.y-9.*u),18.*u,GOLD if back.has_point(d._hover) else PAPER,_ink)
    _text(d,"A  /  D     Blättern",Vector2(e.x,e.y-9.*u),18.*u,GREY,_ink,1.)

func _postcard(d,box: Rect2,u: float) -> void:
    var row: Array=STOPS[slide]
    _photo(row[0])
    var dest:=Rect2(box.position,Vector2(box.size.x,box.size.y*.531))
    var p:=dest.position
    var zoom:=_swipe/.25
    _cover(d,dest,.08*_sign*zoom*zoom,1.+.037*zoom*zoom)
    _shade(d,Rect2(p,dest.size*Vector2(1.,.36)),Color(INK,.67),Color(INK,.0))
    _shade(d,Rect2(p+dest.size*Vector2(.0,.54),dest.size*Vector2(1.,.46)),Color(INK,.0),Color(INK,.72))
    var end:=dest.end
    var pad:=27.*u
    _text(d,"F R A N K F U R T     /     %02d   –   %02d"%[slide+1,STOPS.size()],p+Vector2(pad,42.*u),16.*u,PAPER,_ink)
    _arrow(d,Vector2(end.x-95.*u,p.y+39.*u),u,-1)
    _arrow(d,Vector2(end.x-38.*u,p.y+39.*u),u,1)
    _text(d,row[1],Vector2(p.x+pad,end.y-pad),18.*u,PAPER,_ink)
    _text(d,row[3]+"   Enter",Vector2(end.x-pad,end.y-pad),17.*u,PAPER,_ink,1.)
    var x:=p.x
    var y:=end.y
    for i in STOPS.size():
        var size_x: float=(box.size.x+u*5.)/STOPS.size()
        d.draw_rect(Rect2(x+size_x*i,y+6.*u,size_x-5.*u,3.*u),GOLD if i==slide else Color(PAPER,.24))
    _text(d,row[2],Vector2(x,y+76.*u),46.*u,PAPER,_brand,.0,box.size.x)
    _lines(d,row[4],Vector2(x,y+123.*u),box.size.x*.97,23.*u,GREY)
    var button:=Rect2(x,box.end.y-67.*u,box.size.x,65.*u)
    var hot:=button.has_point(d._hover)
    d.actions.append([button,"pause_ride"])
    d.draw_rect(button,GOLD if hot else Color("27363b"))
    d.draw_rect(Rect2(button.position,Vector2(5.*u,button.size.y)),PAPER if hot else GOLD)
    var message: String="Laufender Auftrag" if d.game.jobs.active>=0 else row[5]
    _text(d,message,button.position+Vector2(25.*u,41.*u),23.*u,INK if hot else GOLD,_ink)
    _text(d,"Leertaste",Vector2(button.end.x-21.*u,button.position.y+40.*u),18.*u,INK if hot else PAPER,_ink,1.)

func draw(d) -> void:
    _fonts(d)
    var z: Vector2=d.size
    var u:=minf(z.x/1440.,z.y/868.)
    var span:=minf(1280.*u,z.x-70.*u)
    var inner:=Vector2((z.x-span)*.5,(z.y-712.*u)*.5)
    var rows:=_rows(d.game)
    var left:=inner.x
    var w:=511.*u
    var x:=left+w+87.*u
    var panel:=Rect2(x,inner.y,z.x-left-x,712.*u)
    d.draw_rect(Rect2(Vector2.ZERO,z),Color(INK,.813))
    _shade(d,Rect2(0.,0.,z.x,z.y),Color(INK,.03),Color(INK,.75))
    d.draw_line(Vector2(left+w+43.*u,inner.y),Vector2(left+w+43.*u,panel.end.y),Color(PAPER,.12),1.)
    _eagle(d,inner+Vector2(19.,7.)*u,22.*u,GOLD)
    _text(d,"M A I N H A T T A N     /     0 6 9",inner+Vector2(48.,23.)*u,17.*u,GOLD,_ink)
    _text(d,"Einstellungen" if page==OPTIONS else "Frankfurt am Main",inner+Vector2(-2.,96.)*u,54.*u,PAPER,_brand,.0,w)
    _text(d,"%s    ·    %s    ·    %s"%[d.game.player.subject.capitalize(),d.game.nav.district,d._time_string()],inner+Vector2(.0,139.)*u,21.*u,MINT,_ink,.0,w)
    var y:=inner.y+186.*u
    var line:=470.*u/rows.size()
    for i in rows.size():
        var row: Array=rows[i]
        var hit:=Rect2(left,y+i*line,w,line-5.*u)
        d.actions.append([hit,"pause_"+row[0]])
        var hot:=hit.has_point(d._hover)
        var selected:=i==index
        var px: float=24.*u if rows.size()<8 else 22.*u
        if selected or hot:
            d.draw_rect(hit,GOLD if selected else Color(PAPER,.12))
        else:
            d.draw_line(hit.position,hit.position+Vector2(w,.0),Color(PAPER,.109),1.)
        var base:=hit.get_center().y+px*.35
        var align:=left+18.*u
        var ink:=INK if selected else PAPER
        var remaining:=w-37.*u-_text(d,row[1],Vector2(align,base),px,ink,_ink)
        _text(d,row[2],Vector2(left+w-18.*u,base),19.*u,INK if selected else GREY,_paper,1.,remaining-12.*u)
    var foot:=panel.end.y-10.*u
    _text(d,d.game.euro(d.game.cash),Vector2(left,foot),24.*u,PAPER,_ink)
    _text(d,d.game.weather_name(),Vector2(left+w,foot),18.*u,GREY,_ink,1.)
    if page==KEYS:
        _guide(d,panel,u)
    elif page==OPTIONS:
        var patch:=Rect2(panel.position,Vector2(panel.size.x,panel.size.y*.73))
        _photo("main")
        _cover(d,patch)
        _shade(d,Rect2(patch.position+patch.size*Vector2(0.,.6),patch.size*Vector2(1.,.4)),Color(INK,.0),Color(INK,.79))
        _text(d,"B I L D    /    T O N",inner+Vector2(x-left+21.*u,patch.size.y-24.*u),18.*u,GOLD,_ink)
        var draw_size: Vector2i=d.game.picture.draw_size
        var caption: String="%d × %d   ·   %s"%[draw_size.x,draw_size.y,d.game.picture.name()]
        _text(d,caption,Vector2(x,patch.end.y+59.*u),29.*u,PAPER,_ink)
        var info: String=[
            "Volle Fensterauflösung. F7 wechselt das Profil. F3 zeigt die Bildrate, H blendet die Anzeigen aus.",
            "Für Aufnahmen mit 30 Bildern pro Sekunde. Die Stadt bleibt in Bewegung. H blendet die Anzeigen aus.",
            "Kleinere Bildfläche für bis zu 60 Bilder pro Sekunde. F3 zeigt die Bildrate im Spiel."][d.game.picture.output]
        _lines(d,info,Vector2(x,patch.end.y+112.*u),panel.size.x,22.*u,GREY)
    else:
        _postcard(d,panel,u)
