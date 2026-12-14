extends RefCounted
## Free-play typography and layout in logical canvas pixels. The two bottom
## corners stay put. Speech uses the space between them, never the action's
## baseline. Full-screen activities and menus have their own art direction.

const Offers=preload("res://ui/hud_angebote.gd")
const PAPER:=Color("fff9ed")
const DIM:=Color("c2d1d1")
const NIGHT:=Color("09181ff0")
const GOLD:=Color("ffcf7e")
const SEA:=Color("83e1df")
const MINT:=Color("96e6c1")
const ROSE:=Color("ff8891")
const GAP:=12.
const MAP_WIDTH:=204.
const TRAM_WIDTH:=233.
const BOAT_WIDTH:=188.

var d
var game
var size: Vector2
var edge: Vector2
var bottom: float
var right: float
var small: bool
var map_box: Rect2
var dock: float
var offers:=Offers.new()
var _plate:=StyleBoxFlat.new()
var _cap:=StyleBoxFlat.new()
var _side_title:=""
var _side_text:=""
var _side_key:=""
var _last_action:=""
var _action_at:=.0
var _inside:=false
var _photo:=false
var _panel_active:=false
var _street:=false
var _transport:=false
var _intro:=false
var _action_top:=.0
var transport_keys:=false
var _controls:=[]

func _init() -> void:
    _plate.set_corner_radius_all(4)
    _plate.set_border_width_all(1)
    _plate.corner_detail=3
    _plate.shadow_size=3
    _plate.shadow_offset=Vector2(0.,1.)
    _cap.set_corner_radius_all(4)
    _cap.set_border_width_all(1)
    _cap.corner_detail=3

func side_hint(title: String,text: String,key: String) -> bool:
    if _side_title==title and _side_text==text and _side_key==key:
        return false
    _side_title=title
    _side_text=text
    _side_key=key
    return true

func _panel(r: Rect2,opacity:=1.) -> void:
    _plate.bg_color=Color(NIGHT,.91*opacity)
    _plate.border_color=Color(PAPER,.15*opacity)
    _plate.shadow_color=Color(Color.BLACK,.19*opacity)
    d.draw_style_box(_plate,r)

func _cap_width(key: String) -> float:
    return maxf(24.,d.width(key,13,true)+14.)

func _key(k: String,at: Vector2,tint: Color,primary:=false,opacity:=1.) -> float:
    var span:=_cap_width(k)
    _cap.bg_color=Color(tint,opacity if primary else .09*opacity)
    _cap.border_color=Color(tint,opacity if primary else .42*opacity)
    d.draw_style_box(_cap,Rect2(at-Vector2(0,12),Vector2(span,24)))
    var x: float=at.x+(span-d.width(k,13,true))*.5
    d.words(k,Vector2(x,at.y+4.5),13,Color(NIGHT if primary else tint,opacity),true)
    return span

func _fit(copy: String,span: float,px: int,strong:=true) -> String:
    if d.width(copy,px,strong)<=span:
        return copy
    if d.width("…",px,strong)>span:
        return ""
    var low:=0
    var high:=copy.length()
    while high-low>1:
        var mid: int=(low+high)/2
        if d.width(copy.left(mid)+"…",px,strong)<=span:
            low=mid
        else:
            high=mid
    return copy.left(low).strip_edges()+"…"

func _wrap(copy: String,span: float,px: int,strong:=false,indent:=.0) -> PackedStringArray:
    var rows:=PackedStringArray()
    var room:=span-indent
    for paragraph in copy.split("\n"):
        var first:=rows.size()
        var line:=""
        for token in paragraph.split(" ",false):
            var candidate:=line+" "+token if not line.is_empty() else token
            if line!="" and d.width(candidate,px,strong)>room:
                rows.append(line)
                room=span
                line=token
            else:
                line=candidate
            # A single long proper name must not push the next panel away.
            if line==token and d.width(token,px,strong)>room:
                line=""
                for ch in token:
                    if line!="" and d.width(line+ch,px,strong)>room:
                        rows.append(line)
                        room=span
                        line=""
                    line+=ch
        if line!="":
            # Keep short endings such as “Gleis 13.” together. Never
            # rebalance across an explicit line break or add another line.
            if rows.size()>first:
                var previous:=rows[rows.size()-1]
                while d.width(line,px,strong)<span*.27:
                    var gap:=previous.rfind(" ")
                    if gap<1: break
                    var tail:=previous.substr(gap+1)+" "+line
                    if d.width(tail,px,strong)>d.width(previous.left(gap),px,strong): break
                    previous=previous.left(gap)
                    line=tail
                rows[rows.size()-1]=previous
            rows.append(line)
            room=span
    return rows

func _longest(rows: PackedStringArray,px: int,strong:=false) -> float:
    var w:=.0
    for row in rows:
        w=maxf(w,d.width(row,px,strong))
    return w

func _geometry() -> void:
    size=d.size
    small=size.x<1080. or size.y<640.
    edge=Vector2(size.x*.026,size.y*.045).round()
    bottom=size.y-edge.y
    right=size.x-edge.x
    # Keep the entire walking destination plus its distance legible, even
    # on the 800-point canvas. Never resize the map between route legs.
    var w:=roundf(clampf(size.x*.188,176.,MAP_WIDTH))
    var h:=roundf(minf(w*.628,size.y*.19))
    map_box=Rect2(edge.x,bottom-h,w,h)
    dock=roundf(clampf(size.x*.27,208.,344.))
    if game.tramfahrt.active:
        var line=game.tramfahrt.line
        var station: String=line.station_name(line.s>line.halt+.5)
        dock=maxf(TRAM_WIDTH,d.width(station,17,true)+71.)
    elif "mietfahrt" in game and game.mietfahrt.active:
        dock=300.
    elif game.ausflug.active:
        dock=246.
    elif "hbf" in game and game.hbf.ride.active:
        dock=268.
    elif game.boot.active:
        dock=BOAT_WIDTH
    elif game.fahren.active or ("rad" in game and game.rad.active):
        dock=205.

func _collect_offers() -> bool:
    if "wohnung" in game and (game.wohnung.home or game.wohnung.lift.requested()): return false
    if _panel_active or _photo or _transport or game.club.in_club or game.player.state not in ["foot","seat"]:
        return false
    var night=game.nachtleben
    var area=night.viertel
    return game.fahren._candidate!=null or game.gleis.alternative!="" or (area and (area.focus or area.kiez.active)) or night._candidate()

func draw(canvas) -> void:
    d=canvas
    game=d.game
    _geometry()
    var night=game.nachtleben
    _transport=game.fahren.active or game.tramfahrt.active or ("mietfahrt" in game and game.mietfahrt.active) or game.boot.active or game.ausflug.active or ("rad" in game and game.rad.active) or ("hbf" in game and game.hbf.ride.active)
    _photo=game.get("kater")!=null and (game.kater.active or game.kater.photo.lifetime>.0)
    _panel_active=("musikant" in game and game.musikant.active) or game.gleis.active or game.sprueche.active or night.active or (night.viertel and (night.viertel.story.active or night.viertel.kiez.joined))
    _inside=("wohnung" in game and game.wohnung.home) or game.gleis._inside or ("hbf" in game and game.hbf.inside) or (game.kaiser.venue and game.kaiser.venue.inside(game.player.global_position))
    _street=_collect_offers()
    _intro=d._intro>0. and _side_title=="" and not (_inside or _photo or _transport or _panel_active or game.club.in_club or game.lens_scope.engaged) \
        and game.player.state=="foot" and game.ordnung.level()==0 and game.streit.selected==game.streit.HANDS and game.jobs.active<0 and not game.nav.mark.is_finite()
    _status()
    _tasks()
    _location()
    if _street:
        offers.collect(d)
    elif game.has_method("draw_world_ui"):
        _controls.clear()
        transport_keys=_transport
        game.draw_world_ui(d)
        transport_keys=false
        if game.fahren.active or game.boot.active or ("rad" in game and game.rad.active):
            _transport_strip()
    _actions()
    _dialogue()

func _status() -> void:
    var police=game.ordnung
    var street=game.streit
    var level: int=police.level()
    if police.flash>.0:
        d.draw_rect(Rect2(Vector2.ZERO,size),Color(.74,.03,.075,.22*police.flash/.47))
    var equipped: bool=street.selected!=street.HANDS and not game.club.in_club
    var balance: String=game.euro(game.cash)
    if game.gleis.active and size.y<440. and level==0:
        var left: float=edge.x if game.show_meters else right-d.width(balance,15,true)
        d.words(balance,Vector2(left,edge.y+15.),15,PAPER,true,true)
        return
    var radio: String=game.funk.station_name() if game.fahren.active else ""
    var span:=maxf(166.,d.width(balance,18,true)+99.)
    if radio!="":
        span=maxf(span,d.width(radio,13,true)+51.)
    if equipped:
        span=maxf(span,166.)
    var origin:=Vector2(right-span,maxf(45.,edge.y+22.) if game.show_meters else edge.y)
    var height:=39.+(27. if level>0 else 0.)+(33. if equipped else 0.)+(27. if radio!="" else 0.)
    _panel(Rect2(origin,Vector2(span,height)))
    var start:=origin+Vector2(12.,0.)
    var x:=right-12.
    var tone:=MINT if police.health>35 else ROSE
    var hp:=clampf(police.health*.01,0.,1.)
    var centre:=start+Vector2(5.,19.5)
    d.draw_rect(Rect2(centre-Vector2(5.5,1.5),Vector2(11,3)),tone)
    d.draw_rect(Rect2(centre-Vector2(1.5,5.5),Vector2(3,11)),tone)
    _bar(start+Vector2(16.,18.),40.,hp,tone)
    d.draw_rect(Rect2(start+Vector2(65.,10.),Vector2(1.,19.)),Color(PAPER,.23))
    d.words(balance,Vector2(x-d.width(balance,18,true),origin.y+26.),18,PAPER,true)
    var y:=origin.y+39.
    if level>0:
        d.words("Polizei",Vector2(start.x,y+13.),14,Color("bed4ff"),true)
        for i in level:
            d.draw_circle(Vector2(x-4.-i*12.,y+8.),3.5,Color("bed4ff"),true,-1.,true)
        if police.arrest_progress()>.0:
            _bar(Vector2(start.x,y+18.),span-24.,police.arrest_progress(),ROSE)
        y+=27.
    if equipped:
        var slot: int=street.selected
        var label: String=street.NAMES[slot] if street.loading<=.0 else "Nachladen"
        var count: String=str(street.rounds[slot])+" / "+str(street.CAPACITY[slot])
        d.words(label,Vector2(start.x,y+13.),14,PAPER,true)
        d.words(count,Vector2(x-d.width(count,14,true),y+13.),14,GOLD,true)
        var fraction: float=1.-street.loading/street.RELOAD[slot] if street.loading>.0 else float(street.rounds[slot])/street.CAPACITY[slot]
        _bar(Vector2(start.x,y+20.),span-24.,fraction,GOLD)
        y+=33.
    if radio!="":
        d.words("Y",Vector2(start.x,y+14.),13,SEA,true)
        d.words(radio,Vector2(x-d.width(radio,13,true),y+14.),13,DIM,true)

func _bar(origin: Vector2,span: float,value: float,tint: Color) -> void:
    d.draw_rect(Rect2(origin,Vector2(span,3.)),Color(PAPER,.17))
    d.draw_rect(Rect2(origin,Vector2(span*clampf(value,.0,1.),3.)),tint)

func _location() -> void:
    var nav=game.nav
    var player=game.player
    if _panel_active or (game.club.in_club and game.club.programme.booking):
        return
    if not game.show_map or game.club.in_club:
        if nav.timer>0.:
            d.words(nav.district,Vector2(edge.x,bottom-5.),17,Color(PAPER,smoothstep(.0,.32,nav.timer)),true,true)
        return
    var label: String=nav.district
    var sub:=""
    var detail:=""
    var shortcut:=""
    if game.fahren.active:
        var guide: String=nav.drive.hint()
        if guide!="":
            label=guide
        if not nav.mark.is_finite() and game.jobs.active<0 and d._driving_intro>.0:
            shortcut="I"
            sub="Navi an"
    if nav.promenade or nav.walking:
        if nav.walking: label=nav.title
        sub=nav.turn_name
        detail="%d m"%maxi(0,roundi(nav.turn_metres))
    elif nav.mark.is_finite():
        var metres: float=nav.drive.metres_left if game.fahren.active and nav.drive.metres_left>.0 else nav.distance()
        sub=nav.title
        detail="%d m"%roundi(metres)
    elif player.state=="foot" and not _inside and nav.timer>.0 and game.jobs.active<0 and _side_title=="" \
            and game.prompt=="" and nav.offer_stroll() and not game.lens_scope.engaged:
        sub="Kiezspaziergang"
        shortcut="I"
    var w:=map_box.size.x
    var at:=map_box.position-Vector2(0.,30.)
    var px:=14 if small else 16
    var timer: String=d._time_string()
    var headroom: float=w-26.-d.width(timer,13,true)
    if d.width(label,px,true)>headroom:
        px-=1
    if d.width(label,px,true)>headroom:
        # Leave the whole location legible instead of printing over the clock.
        timer=""
        headroom=w-17.
    _panel(Rect2(at-Vector2(2.,0.),Vector2(w+4.,map_box.size.y+32.)))
    d.board.mini(map_box)
    d.words(_fit(label,headroom,px),at+Vector2(8.,20.),px,PAPER,true)
    if timer!="":
        d.words(timer,at+Vector2(w-8.-d.width(timer,13,true),20.),13,DIM,true)
    if sub!="":
        var top:=at-Vector2(2.,31.)
        var color:=GOLD if detail!="" else SEA
        _panel(Rect2(top,Vector2(w+4.,29.)))
        var x:=top.x+10.
        if shortcut!="":
            d.words(shortcut,Vector2(x,top.y+19.),13,color,true)
            x+=18.
        else:
            var centre:=Vector2(x+4.,top.y+14.)
            var path: PackedVector2Array=nav.walk_path
            if (nav.promenade or nav.walking) and path.size()>1:
                # The map stays north-up. This arrow instead matches W/A/S/D
                # and points along the immediate leg through each door.
                var heading:=path[1]-Vector2(nav.here.x,nav.here.z)
                var angle: float=game.camera.yaw-atan2(heading.x,heading.y)
                var forward:=Vector2.UP.rotated(angle)
                var side:=forward.orthogonal()
                d.draw_line(centre-forward*5.,centre+forward*5.,color,2.,true)
                d.draw_polyline(PackedVector2Array([centre+side*4.,centre+forward*5.,centre-side*4.]),color,2.,true)
            else:
                d._diamond(centre,color,4.)
            x+=15.
        var end: float=map_box.end.x-8.-d.width(detail,13,true)
        d.words(_fit(sub,end-x-6.,13),Vector2(x,top.y+19.),13,color,true)
        d.words(detail,Vector2(end,top.y+19.),13,color,true)
    if player.stamina<.945:
        _bar(Vector2(map_box.position.x,bottom-3.),w,player.stamina,SEA)

func _tasks() -> void:
    var jobs=game.jobs
    var at:=edge
    # The central police notification and its progress bar occupy the first
    # 70 points of this row. Give live objectives a narrower column there.
    var urgent: bool=game.ordnung.arrest_progress()>.0 or game.nachtleben.folgen._custody>.0
    var column:=size.x*.5-edge.x-88. if urgent else INF
    if jobs.active>=0:
        var distance: float=jobs.distance()
        var values:=PackedStringArray()
        if is_finite(distance):
            values.append("%d m"%roundi(distance))
        if jobs.timer>=.0:
            values.append("%02d s"%ceili(jobs.timer))
        var color:=GOLD if jobs.timer>=.0 and jobs.timer<10. else SEA
        at.y+=_task(at,jobs.JOBS[jobs.active][0],jobs.objective,"N","   ".join(values),color,column)+7.
        if is_finite(distance) and distance<240. and not game.club.in_club:
            var target: Vector3=jobs.target+Vector3.UP*1.25
            if not game.camera.is_position_behind(target):
                var point: Vector2=game.camera.unproject_position(target)
                if Rect2(Vector2(15.,at.y+12.),size-Vector2(30.,at.y+100.)).has_point(point):
                    d._diamond(point,SEA,8.)
    if _side_title!="" and not (urgent or _panel_active or game.club.in_club) and (jobs.active<0 or (not small and d._timer<=0.)):
        at.y+=_task(at,_side_title,_side_text,_side_key,"",GOLD)+7.
    if d._timer<=.0 or d._notice.is_empty() or (game.club.in_club and game.club.programme.booking):
        return
    var px:=14 if small else 16
    var available:=minf(496.,right-edge.x-(294. if game.show_meters else 204.))
    if at.y<edge.y+72.:
        available=minf(available,column)
    # Legacy notices separate an optional control with five spaces. Keep
    # the key distinct when the rest wraps, especially capital I next to 13.
    var parts: PackedStringArray=d._notice.split("     ",false,1)
    var key:=""
    var action:=""
    var copy: String=d._notice
    if parts.size()==2:
        var binding:=parts[1].strip_edges().split(" ",false,1)
        if binding.size()==2 and binding[0].length()==1:
            copy=parts[0]
            key=binding[0]
            action=binding[1].strip_edges()
    var control: float=_cap_width(key)+22.+d.width(action,14,true) if key!="" else .0
    if control>available*.42:
        copy=d._notice
        control=.0
    var rows:=_wrap(copy,maxf(128.,available-28.-control),px,true)
    if rows.is_empty():
        return
    var alpha:=smoothstep(.0,.24,d._timer)
    var box:=Rect2(at,Vector2(_longest(rows,px,true)+28.+control,18.+(px+5.)*rows.size()))
    _panel(box,alpha)
    for i in rows.size():
        d.words(rows[i],at+Vector2(14.,px+7.+i*(px+5.)),px,Color(PAPER,alpha),true)
    if control>.0:
        var p:=Vector2(box.end.x-control,roundf(box.get_center().y))
        p.x+=_key(key,p,SEA,false,alpha)+8.
        d.words(action,p+Vector2(0.,5.),14,Color(SEA,alpha),true)

func _task(at: Vector2,title: String,text: String,k: String,detail: String,tint: Color,column:=INF) -> float:
    var limit:=minf(column,minf(366.,size.x*.44))
    var cap:=_cap_width(k)+9. if k!="" else .0
    var px:=13 if small else 14
    var rows:=_wrap(text,limit-28.,px)
    var detail_w: float=d.width(detail,13,true)+12. if detail!="" else .0
    var label:=_fit(title,limit-28.-cap-detail_w,15)
    var used: float=cap+d.width(label,15,true)+detail_w
    var span:=maxf(used,_longest(rows,px))+28.
    var h:=40.+rows.size()*(px+5.)+(4. if not rows.is_empty() else 0.)
    _panel(Rect2(at,Vector2(span,h)))
    var x:=at.x+14.
    if k!="":
        _key(k,Vector2(x,at.y+20.),tint)
    d.words(label,Vector2(x+cap,at.y+25.),15,tint,true)
    if detail!="":
        d.words(detail,Vector2(at.x+span-detail_w-2.,at.y+25.),13,tint,true)
    for i in rows.size():
        d.words(rows[i],Vector2(x,at.y+49.+i*(px+5.)),px,PAPER)
    return h

func _action(key: String,text: String,y: float,primary: bool) -> float:
    var px: int=(15 if small else 17) if primary else 14
    var padding:=10. if small else 12.
    var span:=_cap_width(key)+padding*2.+10.
    var rows:=_wrap(text,dock-span,px,true)
    var height:=42.+maxi(0,rows.size()-1)*(px+4.)
    var box:=Rect2(0.,y-height,span+_longest(rows,px,true),height)
    box.position.x=right-box.size.x
    var opacity:=1.
    if primary:
        if text!=_last_action:
            _last_action=text
            _action_at=d._clock
        opacity=.89+.11*smoothstep(.0,.105,d._clock-_action_at)
    _panel(box,opacity)
    # Keep the cap on a common right edge even when a new label is wider.
    # The player can watch the key without following a moving word.
    var point:=Vector2(right-padding-_cap_width(key),box.get_center().y)
    _key(key,point,GOLD if primary else SEA,primary)
    point.y+=px*.35-(rows.size()-1)*(px+4.)*.5
    for row in rows:
        d.words(row,Vector2(point.x-10.-d.width(row,px,true),point.y),px,PAPER,true)
        point.y+=px+4.
    return box.position.y-5.

func _actions() -> void:
    _action_top=bottom
    if _transport or _panel_active or (game.club.in_club and game.club.programme.booking):
        _last_action=""
        return
    var key:="E"
    var label: String=game.prompt
    var secondary: String=offers.extra if _street else ""
    var y:=bottom
    if game.club.in_club:
        y=minf(y-48.,size.y-64.)
    if game.player.state=="swim" and label=="":
        key="F"
        label="Motorboot"
        var point: Vector3=game.city.river.nearest_exit(game.player.global_position)
        var delta: Vector3=game.player.global_position-point
        var distance:=maxi(1,roundi(Vector2(delta.x,delta.z).length()))
        var info:="Ausstieg  ·  %d m"%distance
        d.words(info,Vector2(right-d.width(info,15,true),y-56.),15,SEA,true,true)
    elif label=="" and _street and offers.car!="" and _car_visible():
        key="F"
        label=offers.car
    if label=="" and secondary!="":
        key="7"
        label=secondary
        secondary=""
    var talk: bool=_street and offers.nearby.size()>=2
    if label!="":
        y=_action(key,label,y,true)
    else:
        _last_action=""
    if secondary!="":
        y=_action("7",secondary,y,false)
    if "wohnung" in game:
        var tower=game.wohnung
        if tower.lift.requested():
            y=_action("3","Aussicht  ·  50" ,y,false) if tower.lift.level!=2 else _action("1","Empfang  ·  Erdgeschoss",y,false)
        if tower.home and tower.spot=="vinyl":
            y=_action("R","Nächste Platte",y,false)
        if tower.home and not tower.gast.invited() and (tower._message>.0 or tower.spot==""):
            y=_action("I","Besuch einladen",y,false)
        if tower.home and tower._message>.0 and label=="":
            y=_action("L","Licht aus" if tower.flat.lights_on else "Licht an",y,false)
    _action_top=y
    if game.club.in_club or d._caption_left>0. or talk:
        return
    if game.encounter.choices():
        var entries:=[["1","Anpöbeln"],["2","Flirten"],["3","Nach 1 € fragen"],["4","Entschuldigen"]]
        _strip(entries,map_box.end.x+16.,right-dock-GAP,bottom,true)
    elif _intro and (label=="" or key=="F"):
        var help:=[["M","Stadtplan"],[".","Handy"],["N","Aufträge"]]
        if label=="":
            help.append_array([["G","Wagen rufen"],["K","Rouge · 18+"]])
        else:
            help.append(["H","HUD aus"])
        _strip(help,map_box.end.x+16.,right-dock-GAP,bottom,false,smoothstep(.0,.32,d._intro))
    elif not _inside and label=="" and not game.lens_scope.engaged:
        # Idle equipment tips used to be permanently visible, even indoors.
        var info: String=game.streit.hint()
        if info!="" and (game.streit.selected!=game.streit.HANDS or not info.begins_with("5 ")):
            var rows:=_wrap(info,minf(494.,right-map_box.end.x-24.),14,true)
            for i in rows.size():
                var line:=rows[i]
                d.words(line,Vector2(right-d.width(line,14,true),bottom-8.-20.*(rows.size()-1-i)),14,PAPER,true,true)

func _car_visible() -> bool:
    var car=game.fahren._candidate
    if car==null or _inside or game.lens_scope.engaged or not game.player.is_on_floor():
        return false
    if absf(car.speed)>.28 or car.controlled:
        return false
    # The physics scan covers an entire hull, including parked cars behind
    # the camera. Also test the two ends of long vans in first person.
    var centre: Vector3=car.position+Vector3.UP*.94
    var along: Vector3=car.forward*car.half_length*.8
    return game.camera.is_position_in_frustum(centre) or game.camera.is_position_in_frustum(centre+along) or game.camera.is_position_in_frustum(centre-along)

func _strip(entries: Array,left: float,end: float,y: float,wrap: bool,opacity:=1.) -> void:
    var row:=[]
    var length:=.0
    var px:=13 if small else 14
    for entry in entries:
        var width: float=_cap_width(entry[0])+8.+d.width(entry[1],px,true)
        if not row.is_empty() and length+width+24.>end-left:
            if not wrap:
                break
            _strip_row(row,left,end,length,px,y,opacity)
            row=[]
            length=.0
            y-=44.
        if width+24.<=end-left:
            row.append(entry)
            length+=width+18.
    if not row.is_empty():
        _strip_row(row,left,end,length,px,y,opacity)

func _strip_row(row: Array,left: float,end: float,length: float,px: int,y: float,opacity: float) -> void:
    var x:=roundf((left+end-length-6.)*.5)
    _panel(Rect2(x,y-40.,length+6.,40.),opacity)
    x+=12.
    for entry in row:
        x+=_key(entry[0],Vector2(x,y-20.),DIM,false,opacity)+8.
        d.words(entry[1],Vector2(x,y-15.),px,Color(PAPER,opacity),true)
        x+=d.width(entry[1],px,true)+18.

func boat_keys(entries: Array) -> void:
    _controls=entries.duplicate()

func transport_hint(text: String,px: int) -> bool:
    # Controllers format their free-floating control groups as “key  verb”.
    # Only regroup these. Speed, gear, drift, exit, hit effects and progress
    # stay with their respective controllers, in their original positions.
    if not (game.boot.active or game.fahren.active) or px not in [14,15] or not text.contains("  "):
        return false
    var group:=[]
    for pair in text.split("     ",false):
        var binding:=pair.strip_edges().split("  ",false,1)
        if binding.size()!=2 or binding[0].length()>15:
            return false
        group.append([binding[0],binding[1].strip_edges()])
    if not group.is_empty():
        # The secondary equipment group only belongs here while equipped.
        # The idle reminder would widen the boat strip to six bindings.
        if px==14:
            if game.streit.selected==game.streit.HANDS:
                return true
            group.append_array(_controls)
            _controls=group
        else:
            _controls.append_array(group)
        return true
    return false

func _transport_strip() -> void:
    if d._caption_left>.0:
        return
    var left:=map_box.end.x+16. if game.show_map or game.nav.timer>.0 else edge.x
    var end:=right-dock-GAP
    if game.boot.active and size.x<=855.:
        # The original legend is omitted entirely at this width.
        _controls=[["I","Übernehmen" if game.boot._guide else "Kurs"],["F","Schwimmen"],["E","Anleger"]]
    if not _controls.is_empty():
        _strip(_controls,left,end,bottom,false)

func transport_key(key: String,base: Vector2,tint: Color) -> float:
    var primary:=key in ["E","F"]
    return _key(key,base-Vector2(0.,6.),tint if primary else DIM,primary)

func _dialogue() -> void:
    var voice: String=d._speaker
    var line: String=d._words
    var hint:=""
    var tint:=GOLD
    var alpha:=smoothstep(.0,.16,d._caption_left)
    if d._caption_left<=.0:
        if not _street or offers.nearby.size()<2:
            return
        voice=offers.nearby[0]
        line=offers.nearby[1]
        if offers.nearby.size()>2:
            hint=offers.nearby[2]
        tint=offers.speaker_color
        alpha=1.
    var px:=15 if small else 17
    var left:=map_box.end.x+16.
    var end:=right-dock-GAP
    var y:=bottom
    if _panel_active:
        left=edge.x
        end=right
        y=size.y-9.
    elif game.club.in_club:
        y=size.y-50.
    elif game.tramfahrt.active or ("mietfahrt" in game and game.mietfahrt.active) or ("hbf" in game and game.hbf.ride.active):
        # In the tram the shoulder camera fills the left half all the way
        # down to the doors. Keep announcements above the station display.
        left=roundf(size.x*.49)
        end=right
        y=bottom-88.
    elif _photo:
        # The print occupies the upper right until it fades back out.
        if game.prompt=="": end=right
    elif not _transport and (size.y<760. or game.camera.mode==1):
        # A low camera leaves no room below the player's feet. Keep the
        # caption on the free shoulder, with a permanent two-line key slot.
        left=roundf(size.x*.49)
        end=right
        y=minf(bottom-72.,_action_top-3.)
    elif end-left<260.:
        end=right
        y=bottom-99.
    var span:=minf(684.,end-left-28.)
    var speaker:=_fit(voice,span*.42,px-1)
    var prefix: float=d.width(speaker,px-1,true)+12. if speaker!="" else .0
    var lines:=_wrap(line,span,px,false,prefix)
    if lines.is_empty():
        return
    var w:=maxf(maxf(prefix+d.width(lines[0],px),_longest(lines,px)),d.width(hint,13,true))
    var height:=16.+(px+5.)*lines.size()+(21. if hint!="" else .0)
    var x:=roundf((left+end-w)*.5)
    _panel(Rect2(x-14.,y-height,w+28.,height),alpha)
    var base:=y-height+px+6.
    if speaker!="":
        d.words(speaker,Vector2(x,base),px-1,Color(tint,alpha),true)
    for row in lines:
        d.words(row,Vector2(x+prefix,base),px,Color(PAPER,alpha))
        prefix=.0
        base+=px+5.
    if hint!="":
        d.words(hint,Vector2(x,base-1.),13,Color(SEA,alpha),true)
