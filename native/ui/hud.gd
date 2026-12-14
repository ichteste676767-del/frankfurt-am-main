extends Control

const MapPanel = preload("res://ui/karte.gd")
const PlayOverlay = preload("res://ui/hud_spiel.gd")
const LIGHT := Color("fbf6ed")
const GREY := Color("aebbbd")
const INK := Color("0d171cdc")
const AMBER := Color("ffcb73")
const AQUA := Color("75e4ef")
const COOL := Color("a0bdd0")

var font: Font
var bold: Font
var game
var board
var menu:=preload("res://ui/pause.gd").new()
var _play_overlay:=PlayOverlay.new()
var actions := []
var _phase := .0
var _update := .0
var _notice := ""
var _timer := .0
var _progress := .0
var _status := ""
var _clock := .0
var _hover := Vector2(-1.,-1.)
var _speaker := ""
var _words := ""
var _caption_left := .0
var _next_spot := ""
var _last_tip := .0
var _fade := .0
var _intro := 9.
var _driving_intro := 10.
var _outro := 0.
var _filming:=false

func setup(owner_node) -> void:
    game=owner_node
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    var names:=PackedStringArray(["Helvetica Neue","Inter","Arial","Noto Sans"])
    var face:=SystemFont.new()
    face.font_names=names
    face.font_weight=460
    font=face
    var strong:=SystemFont.new()
    strong.font_names=names
    strong.font_weight=670
    bold=strong
    board=MapPanel.new()
    queue_redraw()

func progress(value: float,status: String) -> void:
    _progress=clampf(value,.0,1.)
    _status=status
    queue_redraw()

func notice(text: String,length:=3.6) -> void:
    _notice=text
    _timer=length
    queue_redraw()

## Persistent side objective. The owner clears it by passing an empty title.
func side_hint(title: String,text: String="",key: String="") -> void:
    if _play_overlay.side_hint(title,text,key):
        queue_redraw()

func caption(voice: String,line: String,length:=3.4) -> void:
    _words=line
    _speaker=voice
    _caption_left=length
    queue_redraw()

func tick(dt: float) -> void:
    _phase+=dt
    menu.tick(dt,game.screen)
    _update-=dt
    if game.screen=="play":
        _clock+=dt
        _timer=maxf(0.,_timer-dt)
        _intro=maxf(0.,_intro-dt)
        if game.fahren.active:
            _driving_intro=maxf(.0,_driving_intro-dt)
        _caption_left=maxf(.0,_caption_left-dt)
        # A spoken welcome can still be on screen when the player opens
        # the same person's dialogue. The dialogue is now their next line.
        if _caption_left>.0 and _speaker!="" and game.get("gleis") and game.gleis.mode=="talk" and game.gleis.book.speaker==_speaker:
            _caption_left=.0
            queue_redraw()
        if _filming!=game.hide_hud:
            _filming=game.hide_hud
            queue_redraw()
        if _filming:
            return
    if _update<=0.:
        _update=.033
        queue_redraw()

func words(text: String,p: Vector2,px: int,ink:=LIGHT,strong:=false,edge:=false) -> void:
    if edge and strong and _play_overlay.transport_keys and _play_overlay.transport_hint(text,px):
        return
    var type:=bold if strong else font
    if edge:
        draw_string_outline(type,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(.012,.017,.024,.76))
    draw_string(type,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func width(text: String,px: int,strong:=false) -> float:
    return (bold if strong else font).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func center(text: String,y: float,px: int,ink:=LIGHT,strong:=false,edge:=false) -> void:
    words(text,Vector2((size.x-width(text,px,strong))*.5,y),px,ink,strong,edge)

func _key(k: String,at: Vector2,ink:=LIGHT) -> float:
    if _play_overlay.transport_keys:
        return _play_overlay.transport_key(k,at,ink)
    var span:=maxf(24.,width(k,13,true)+14.)
    var r:=Rect2(at-Vector2(0.,18.),Vector2(span,24.))
    var style:=StyleBoxFlat.new()
    style.bg_color=Color(ink,.132)
    style.set_corner_radius_all(4)
    style.set_border_width_all(1)
    style.border_color=Color(ink,.47)
    draw_style_box(style,r)
    words(k,at+Vector2((span-width(k,13,true))*.5,-1.),13,ink,true)
    return span

func _legend(entries: Array,left: float,y: float) -> void:
    if _play_overlay.transport_keys and (game.boot.active or ("rad" in game and game.rad.active)):
        _play_overlay.boat_keys(entries)
        return
    for row in entries:
        var w:=_key(row[0],Vector2(left,y))
        left+=w+9.
        words(row[1],Vector2(left,y),15,LIGHT,false,true)
        left+=width(row[1],15)+24.

func _button(rect: Rect2,id: String,main: String,sub: String="",active:=false) -> void:
    actions.append([rect,id])
    var hot:=rect.has_point(_hover)
    if hot or active:
        draw_rect(rect,Color(AMBER,.139 if hot else .093))
        draw_rect(Rect2(rect.position,Vector2(2.4,rect.size.y)),AMBER)
    else:
        draw_rect(rect,Color(LIGHT,.039))
    var compact:=rect.size.y<25. or rect.size.x<250.
    var pad:=10. if compact else 17.
    var base:=rect.size.y*.5+(4.5 if compact else 5.)
    words(main,rect.position+Vector2(pad,base),13 if compact else 16,AMBER if hot or active else LIGHT,true)
    if not sub.is_empty():
        var px:=12 if compact else 14
        words(sub,rect.position+Vector2(rect.size.x-pad-width(sub,px),base),px,LIGHT if hot else GREY)

func accept(event: InputEvent) -> bool:
    if event is InputEventMouseMotion:
        _hover=event.position
    if game.screen=="map" and board.input(event):
        queue_redraw()
        return true
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        for record in actions:
            if record[0].has_point(event.position):
                game.command(record[1])
                return true
    return false

func _draw() -> void:
    actions.clear()
    if not game:
        return
    if game.screen=="load":
        menu.load_frame(self)
        return
    if game.screen=="play" and game.get("linse") and game.linse.active:
        game.linse.draw(self)
        return
    if game.screen=="play" and game.get("handy") and game.handy.active:
        game.handy.draw(self)
        return
    if game.hide_hud and game.screen=="play" and not ("hbf" in game and game.hbf.at_counter()):
        return
    if game.screen=="play":
        _play()
    elif game.screen=="pause":
        menu.draw(self)
    elif game.screen=="map":
        _map_screen()
    elif game.screen=="shop":
        _shop_screen()
    elif game.screen=="jobs":
        _jobs_screen()
    if game.show_meters:
        _meters()

func _time_string() -> String:
    var mins:=int(game.city.weather.hours*60.)
    return "%02d:%02d"%[mins/60,mins%60]

func _play() -> void:
    if "wohnung" in game and game.wohnung.active:
        game.wohnung.draw(self)
        return
    if game.club.in_club and game.club.programme.reel.active:
        game.club.programme.reel.draw(self)
        return
    if game.kaiser.active:
        game.kaiser.draw(self)
        return
    if game.markt.active:
        game.markt.draw(self)
        return
    if "hbf" in game and game.hbf.at_counter():
        game.hbf.schalter.draw(self)
        return
    _play_overlay.draw(self)

func _meters() -> void:
    var dims: Vector2i=game.picture.draw_size
    var msg:="%d FPS   ·   %d × %d   ·   %s"%[int(Engine.get_frames_per_second()),roundi(dims.x),roundi(dims.y),game.graphics_name()]
    words(msg,Vector2(size.x-width(msg,14,true)-27.,32.),14,LIGHT,true,true)

func _map_destination(i: int,rect: Rect2) -> void:
    var nav=game.nav
    var selected: bool=not nav.custom_pin and i==nav.index
    var hot:=rect.has_point(_hover)
    var ink:=AMBER if selected or hot else LIGHT
    var label: String=nav.PLACES[i][0]
    var shortcut:=OS.get_keycode_string(nav.PLACE_KEYS[i])
    var distance:=roundi(nav.point(i).distance_to(nav.here))
    var range_text: String=("%d m"%distance) if distance<1000 else ("%.1f km"%(float(distance)*.001)).replace(".",",")
    var small:=rect.size.y<25. or rect.size.x<250.
    var px:=13 if small else 16
    var key_size:=14. if small else 21.
    var middle:=rect.get_center().y
    var col:=rect.position.x+(9. if small else 13.)
    var badge:=Rect2(col,roundf(middle-key_size*.5),key_size,key_size)
    var tint:=ink if selected or hot else COOL
    var key_px:=11 if small else 13
    actions.append([rect,"pin_%d"%i])
    draw_rect(rect,Color(AMBER,.14 if hot else .093) if selected or hot else Color(LIGHT,.039))
    if selected or hot:
        draw_rect(Rect2(rect.position,Vector2(2.4,rect.size.y)),AMBER)
    draw_rect(badge,Color(tint,.16 if selected else .09))
    words(shortcut,Vector2(badge.get_center().x-width(shortcut,key_px,true)*.5,middle+key_px*.34),key_px,tint,true)
    var left:=badge.end.x+(7. if small else 11.)
    words(label,Vector2(left,middle+px*.34),px,ink,true)
    var range_px:=12 if small else 14
    var right:=rect.end.x-(8. if small else 14.)-width(range_text,range_px)
    if right>left+width(label,px,true)+5.:
        words(range_text,Vector2(right,middle+range_px*.34),range_px,GREY)

static func map_area(view: Vector2) -> Rect2:
    var margin:=view.x*.043
    var top:=view.y*.115
    var left:=margin+minf(333.,view.x*.264)+32.
    return Rect2(left,top,view.x-left-margin,view.y-2.*top)

func _map_screen() -> void:
    var rect:=map_area(size)
    var margin:=size.x*.043
    var top:=rect.position.y
    var panel:=rect.position.x-margin-32.
    draw_rect(Rect2(Vector2.ZERO,size),Color("0b151bef"))
    var headline:=clampi(floori(minf(top*.52,(panel+12.)*35./width("Frankfurt am Main",35,true))),20,35)
    var baseline:=top-minf(28.,top*.32)
    words("Frankfurt am Main",Vector2(margin,baseline),headline,LIGHT,true)
    words("STADTPLAN",Vector2(margin+panel+32.,baseline),14,AMBER,true)
    var line:=minf(50.,rect.size.y/(game.nav.PLACES.size()+3))
    for i in game.nav.PLACES.size():
        _map_destination(i,Rect2(margin,top+i*line,panel,line-(2. if line<29. else 4.)))
    var button_h:=line-(2. if line<29. else 5.)
    var by_tram: bool=not game.nav.custom_pin and game.nav.index in [game.nav.tram_index,game.nav.express_index]
    var by_boat: bool=not game.nav.custom_pin and not by_tram and game.nav.index in [15,16]
    var primary: String="Zum Wegpunkt" if game.nav.custom_pin else "In der Bahn starten" if by_tram else "Schnellreise"
    _button(Rect2(margin,rect.end.y-line*3.,panel,button_h),"travel",primary,"Enter",true)
    var launch: String="Hafenkurs starten" if game.nav.index==16 else "Flusskurs starten"
    var secondary: String=launch if by_boat else "Zum Bahnsteig" if by_tram else "Reise mit Coupé"
    if not game.nav.custom_pin and game.nav.index==game.nav.taxi_index:
        secondary="Zum Taxistand"
    elif not game.nav.custom_pin and game.nav.index==game.nav.bike_index:
        secondary="Direkt aufsteigen"
    elif not game.nav.custom_pin and game.nav.index in [11,game.nav.home_index]:
        secondary="Zum Hauseingang"
    _button(Rect2(margin,rect.end.y-line*2.,panel,button_h),"travel_car",secondary,"G")
    _button(Rect2(margin,rect.end.y-line,panel,button_h),"play","Zurück","Esc")
    board.large(rect)
    _legend([["Klick","Ziel"],["Ziehen","Karte"],["− / +","Zoom"],["Leertaste","Übersicht"]],rect.position.x,rect.end.y+minf(43.,top*.64))

func _shop_screen() -> void:
    if game.has_method("shop_ui"):
        game.shop_ui(self)

func _diamond(point: Vector2, color: Color, radius: float) -> void:
    var points:=PackedVector2Array([point+Vector2.UP*radius,point+Vector2.RIGHT*radius,point+Vector2.DOWN*radius,point+Vector2.LEFT*radius,point+Vector2.UP*radius])
    draw_colored_polygon(points,Color(INK,.9))
    draw_polyline(points,color,2.,true)

func _jobs_screen() -> void:
    draw_rect(Rect2(Vector2.ZERO,size),Color(.019,.046,.057,.83))
    var gap:=11.
    var span:=minf(size.x-80.,670.)
    var x:=(size.x-span)*.5
    var y:=size.y*.105
    words("Aufträge",Vector2(x,y+32.),35,LIGHT,true)
    words("Kontostand  "+game.euro(game.cash),Vector2(x,y+58.),15,AQUA,true)
    var jobs=game.jobs
    var slots:int=maxi(1,jobs.JOBS.size())
    var height:=minf(67.,(size.y-y-145.)/slots-gap)
    for i in jobs.JOBS.size():
        var job: Array=jobs.JOBS[i]
        var row:=Rect2(x,y+77.+i*(height+gap),span,height)
        var label: String=("%d   "%(i+1))+job[0]
        if jobs.active==i:
            label+="  ·  Läuft"
        elif i in jobs.done:
            label+="  ·  Erledigt"
        _button(row,"job_%d"%i,label,game.euro(job[2]),i==jobs.selected)
        if height>45.:
            words(job[1],row.position+Vector2(17.,height-8.),13,GREY)
    var bottom:=y+77.+slots*(height+gap)
    var half:=(span-gap)*.5
    _button(Rect2(x,bottom,half,40.),"play","Zurück","Esc")
    if jobs.active>=0:
        _button(Rect2(x+half+gap,bottom,half,40.),"job_cancel","Auftrag abbrechen","⌫")
