extends Node3D
## An espresso at the machine or apple wine at the table. The apartment
## owns input, time, rendering, sound and the lifetime of this activity.
const SetPiece=preload("res://genuss/gedeck.gd")
const Flat=preload("res://wohnung/wohnung.gd")
const ORIGIN=Flat.ORIGIN
const DURATION:={"brew":2.914,"pour":3.166,"toast":3.269,"sip":3.269,"pick":1.09,"put":1.09}
const FULL:=.814
const INK:=Color("0d1117e8")
const TEXT:=Color("f7efdf")
const GOLD:=Color("ffc887")
const COOL:=Color("a5e0d9")
var game
var active:=false
var spot:=""
var action:=""
var clock:=.0
var level:=.0
var heat:=.0
var flow:=.0
var actor:=preload("res://genuss/figur.gd").new()
var lens:=preload("res://genuss/blick.gd").new()
var setting:SetPiece
var minimal:=false
var holding:=false
var _coffee:SetPiece
var _dining:SetPiece
var _queued:=""
var _depart:=false
var _abort_back:=false
var _was_ready:=false
var _start_level:=.0
var _held:=.0
var _day:=.72
var _light:=1.
var _room
var _host

func setup(owner_) -> void:
    name="Küche"
    game=owner_
    position=ORIGIN
    visible=false
    set_process_input(false)

func _input(event:InputEvent) -> void:
    # spiel.gd deliberately withholds mouse input from walking while the
    # apartment owns the player. Keep our view steerable during every sip.
    if active and not _depart and event is InputEventMouseMotion:
        if game.get("screen")=="play" and not game.get("manual"):
            game.camera.turn(event.screen_relative)

func _prepare() -> void:
    _host=game.get("wohnung")
    if not _host: _host=get_parent()
    _room=_host.get("flat") if _host else null
    if spot=="coffee":
        if not _coffee:
            _coffee=SetPiece.new()
            add_child(_coffee)
            _coffee.build(true)
        setting=_coffee
    else:
        if not _dining:
            _dining=SetPiece.new()
            add_child(_dining)
            _dining.build(false)
        setting=_dining
    setting.attach(_room)
    setting.show()
    show()

func begin(where:String) -> bool:
    if active or where not in ["coffee","dining"] or game.player.state!="foot": return false
    spot=where
    _prepare()
    actor.start(game.player,setting.coffee)
    lens.take(game.camera)
    action=""
    _queued=""
    _was_ready=false
    _depart=false
    minimal=false
    holding=false
    clock=.0
    flow=.0
    level=.0
    heat=.0
    active=true
    set_process_input(true)
    tick(.0)
    return true

func _sound(kind:String,at:Vector3,idx:int=0) -> void:
    if _host and _host.has_method("sound"):
        _host.sound(kind,ORIGIN+at,idx)

func _start(next:String) -> void:
    action=next
    _start_level=level
    clock=.833 if holding and next in ["sip","toast"] else .0
    _held=.0
    _queued=""

func _fill() -> String:
    return "brew" if setting.coffee else "pour"

func _choose(next:String) -> void:
    if next=="hold":
        if holding: _start("put")
        elif level>.012: _start("pick")
        return
    if holding and ((next=="refill" and level<FULL-.03) or (next=="drink" and level<.012)):
        _start("put")
        _queued="refill"
        return
    if next=="drink": next="sip" if level>.012 else _fill()
    if next=="toast" and level<.012: return
    if next=="refill":
        if level>FULL-.03: return
        next=_fill()
    _start(next)

func key(k:Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11,KEY_H]: return false
    if k==KEY_ESCAPE:
        if _depart:
            reset()
        else:
            _depart=true
            _abort_back=action=="pick" or (action!="put" and clock<1.6)
            _queued=""
        return true
    if _depart: return true
    match k:
        KEY_C: lens.cycle()
        KEY_TAB: minimal=not minimal
        KEY_E,KEY_SPACE,KEY_Q,KEY_R:
            var which:="drink"
            if k==KEY_Q: which="toast"
            elif k==KEY_R: which="refill"
            elif k==KEY_SPACE: which="hold"
            if not _was_ready or not action.is_empty():
                _queued="" if _queued==which else which
            else:
                _choose(which)
    return true

func _down(key_code:Key,button:JoyButton) -> bool:
    if Input.is_physical_key_pressed(key_code): return true
    if game.get("manual"): return false
    for pad in Input.get_connected_joypads():
        if Input.is_joy_button_pressed(pad,button): return true
    return false

func _advance(dt:float) -> void:
    var prev:=clock
    if _depart:
        flow=.0
        if not action.is_empty():
            var rate:=-3.68 if _abort_back else 3.68
            clock=clampf(clock+dt*rate,.0,DURATION[action])
            if clock==.0 or clock>=DURATION[action]:
                if action=="put": holding=false
                action=""
        if action.is_empty() and holding:
            holding=false
            _abort_back=false
            _start("put")
        elif action.is_empty():
            actor.leaving=true
        return
    if not actor.reached: return
    if not _was_ready:
        _was_ready=true
        var waiting:=_queued
        _start(_fill())
        _queued=waiting
    if action.is_empty(): return
    var linger:=(action=="sip" and _held<.985 and _down(KEY_E,JOY_BUTTON_X)) or (action=="toast" and _down(KEY_Q,JOY_BUTTON_RIGHT_SHOULDER))
    if linger and clock>=1.633 and clock<1.849:
        _held+=dt
    else:
        clock+=dt
    flow=.0
    match action:
        "brew":
            if prev<.475 and clock>=.475: _sound("coffee",SetPiece.SWITCH)
            flow=smoothstep(.672,.889,clock)*(1.-smoothstep(2.431,2.707,clock))
            level=lerpf(_start_level,FULL,smoothstep(.71,2.713,clock))
            heat=maxf(heat,smoothstep(.788,1.56,clock))
        "pour":
            if prev<1.133 and clock>=1.133: _sound("drink",SetPiece.GLASS,1)
            if prev<2.694 and clock>=2.694: _sound("cup",SetPiece.JUG,1)
            flow=smoothstep(1.106,1.244,clock)*(1.-smoothstep(2.014,2.159,clock))
            level=lerpf(_start_level,FULL,smoothstep(1.152,2.178,clock))
        "pick","put":
            if prev<.527 and clock>=.527: _sound("cup",setting.base.origin,int(not setting.coffee))
        "sip","toast":
            if not holding and prev<.517 and clock>=.517: _sound("cup",setting.base.origin,int(not setting.coffee))
            if action=="sip":
                var gulp:=.415 if setting.coffee else .277
                var swallowed:=gulp*smoothstep(1.386,1.831,clock)
                level=maxf(.0,_start_level-swallowed-minf(1.,_held)*gulp)
                if prev<1.518 and clock>=1.518: _sound("drink",actor.lips)
            if not holding and prev<2.794 and clock>=2.794: _sound("cup",setting.base.origin,int(not setting.coffee))
    var end:float=2.441 if holding and action in ["sip","toast"] else DURATION[action]
    if clock>=end:
        if action=="pick": holding=true
        elif action=="put": holding=false
        action=""
        clock=.0
        if not _queued.is_empty():
            var delayed:=_queued
            _queued=""
            _choose(delayed)

func tick(dt:float) -> void:
    if not active: return
    var p=game.player
    if p.state!="genuss":
        reset()
        return
    _advance(dt)
    actor.carried=holding
    if actor.step(p,setting,dt,action,clock,level):
        reset()
        return
    var city=game.get("city")
    if city: _day=city.weather.daylight
    if _room: _light=move_toward(_light,1. if _room.lights_on else .0,dt*3.86)
    heat=maxf(.0,heat-dt*.017)
    setting.lighting(_day,_light)
    if not setting.coffee: setting.hand_contact(p.avatar)
    setting.frame(dt,level,flow,actor.contact,heat,actor.lift,clock)
    lens.step(game.camera,actor,setting,dt)

func reset() -> void:
    if not active: return
    var walk:bool=game.player.state=="genuss"
    actor.restore(game.player)
    lens.restore(game.camera,walk)
    setting.detach()
    setting.hide()
    hide()
    active=false
    holding=false
    set_process_input(false)
    action=""
    _queued=""
    spot=""
    _depart=false
    _was_ready=false

func _header() -> String:
    if action=="toast": return "Gude, Frankfurt!"
    if action=="brew": return "Siebträger"
    if action=="pour": return "Einschenken"
    return "Espresso" if setting.coffee else "Apfelwein"

func _control(d,x:float,y:float,key_name:String,label:String,highlight:bool,available:=true) -> void:
    var width:float=d.width(key_name,14,true)
    var color:=GOLD if highlight else COOL
    if not available: color=Color(TEXT,.41)
    d.draw_rect(Rect2(x,y-15.,width+11.,21.),Color(color,.22 if highlight else .09))
    d.words(key_name,Vector2(x+5.,y),14,color,true)
    d.words(label,Vector2(x+width+18.,y),15,TEXT if available else Color(TEXT,.47))

func draw(d) -> void:
    if not active or minimal or _depart: return
    var w:=994.
    var size:float=minf(1.,(d.size.x-32.)/w)
    var x:float=floorf(.5*(d.size.x/size-w))
    var y:float=d.size.y/size-37.
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*size)
    d.draw_rect(Rect2(x,y-25.,w,41.),INK)
    d.draw_rect(Rect2(x,y-25.,3.,41.),GOLD)
    x+=16.
    d.words(_header(),Vector2(x,y+1.),16,TEXT,true)
    d.draw_rect(Rect2(x,y+7.,102.,2.),Color("ffffff26"))
    d.draw_rect(Rect2(x,y+7.,102.*level/FULL,2.),GOLD)
    var can_fill:=level<FULL-.03 and action not in ["brew","pour"] and _was_ready
    var empty:=level<.012 and can_fill
    var label:="Trinken"
    if empty: label="Neu brühen" if setting.coffee else "Einschenken"
    if _queued=="drink": label="Vorgemerkt"
    _control(d,x+145.,y,"E",label,_queued in ["","drink"])
    _control(d,x+281.,y,"Q","Zum Wohl" if _queued=="toast" else "Zuprosten",_queued=="toast",not empty)
    _control(d,x+407.,y,"R","Auffüllen",_queued=="refill",can_fill)
    _control(d,x+510.,y,"Leertaste","Abstellen" if holding or action=="pick" else "Halten",_queued=="hold",not empty or holding)
    _control(d,x+681.,y,"C","Blick",false)
    _control(d,x+760.,y,"Tab","Hilfe",false)
    _control(d,x+853.,y,"Esc","Gehen" if setting.coffee else "Aufstehen",false)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
