extends Node3D
## Three real, walkable landings in the existing tower. The visual car
## follows one continuous trajectory. Its occupants travel in car space.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const Street=preload("res://pforte/pforte.gd")
const Flat=preload("res://wohnung/wohnung.gd")
const Roof=preload("res://world/hochhaus.gd")
const LAYER:=1<<12
const PEOPLE:=(1<<10)|(1<<11)
const NUMBER:=[0,45,50]
const TITLE:=["Empfang","Wohnung","Aussicht"]
const DOOR_TIME:=.80
const REST:=Vector3(.0,.004,-1.23)
const OUT:=Vector3(.0,.004,1.51)
enum Phase {FREE,ALIGN,ENTER,FACE,CLOSE,RUN,OPEN,EXIT}
var phase:=Phase.FREE
var level:=0
var goal:=0
var opening:=.0
var speed:=.0
var threshold:=Transform3D.IDENTITY
var floor_number:=0
var guest:=false
var active:bool:
    get: return phase!=Phase.FREE
var riding:bool:
    get: return phase==Phase.RUN
var disabled:=false
var stops:Array[Transform3D]
var _host
var _game
var _player:CharacterBody3D
var _cam:Camera3D
var _material:=ShaderMaterial.new()
var _light:OmniLight3D
var _car:Node3D
var _left:Node3D
var _right:Node3D
var _deck:Node3D
var _door:Array[StaticBody3D]
var _slide:=.0
var _time:=.0
var _hold:=.0
var _duration:=.0
var _want:=false
var _saved_mask:=0
var _view:=0
var _cooldown:=.0
var _camera_lock:=false
var _local:=Vector3.INF
var _near:=false
var _rate:=1.

func setup(host) -> void:
    name="Aufzug"
    _host=host
    _game=host.game
    _player=_game.player
    _cam=_game.camera
    stops=[Street.frame().translated_local(Vector3(.0,.0,7.90)),Flat.LIFT,Transform3D(Basis.IDENTITY,Roof.CENTRE+Vector3(.0,.0,4.31))]
    threshold=stops[0]
    for i in stops.size():
        var floor_body:=Props.wall(self)
        floor_body.global_transform=stops[i]
        floor_body.name="Halt%d"%i
        Props.box(floor_body,Vector3(.0,-.076,-1.28),Vector3(2.69,.152,2.64))
        Props.box(floor_body,Vector3(.0,1.2,-2.496),Vector3(2.69,2.43,.166))
        Props.box(floor_body,Vector3(.0,2.398,-1.28),Vector3(2.69,.12,2.68))
        for s in [-1.,1.]:
            Props.box(floor_body,Vector3(s*1.306,1.2,-1.26),Vector3(.135,2.43,2.56))
            Props.box(floor_body,Vector3(s*1.112,1.2,-.067),Vector3(.585,2.4,.258))
        var blocker:=Props.wall(self)
        blocker.name="Schwelle%d"%i
        blocker.global_transform=stops[i]
        Props.box(blocker,Vector3(.0,1.14,-.029),Vector3(1.675,2.28,.092))
        _door.append(blocker)

func _prepare() -> void:
    if _car: return
    _material.shader=preload("res://wohnungsmotor/aufzug.gdshader")
    if DisplayServer.get_name()!="headless":
        _material.set_shader_parameter("druck",Pack.texture("res://content/aufzug/schrift.png"))
        _material.set_shader_parameter("grain",Pack.texture("res://content/turm/holz.jpg"))
        _material.set_shader_parameter("stone",Pack.texture("res://content/club/marble.webp"))
        _material.set_shader_parameter("scratches",Pack.texture("res://content/vorplatz/patina.png"))
    _car=Props.build(self,"res://content/aufzug/fahrt.area",func(_s): return _material,false)
    for child in _car.get_children():
        child.layers=LAYER
        child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _left=_car.get_node("Links")
    _right=_car.get_node("Rechts")
    _deck=_car.get_node("Dach")
    _light=OmniLight3D.new()
    _light.light_color=Color.html("ffdda5")
    _light.omni_range=2.63
    _light.omni_attenuation=1.04
    _light.light_cull_mask=PEOPLE|(1<<15)
    _car.add_child(_light)
    _light.position=Vector3(-.171,2.121,-.633)

func _place(i:int) -> void:
    _door[level].collision_layer=1
    level=i
    goal=i
    threshold=stops[i]
    floor_number=NUMBER[i]
    _slide=.0
    opening=.0
    _hold=.0
    _want=false

func _event(kind:String,at:Vector3=Vector3.INF) -> void:
    _host.sound(kind,threshold*Vector3(.96,1.38,-.29) if not at.is_finite() else at,goal)

func _locate() -> bool:
    var p:=_player.global_position
    var centre:=p-Flat.ORIGIN
    if absf(centre.x)>41. or absf(centre.z)>41.: return false
    var i:=2 if p.y>191. else (1 if p.y>174. else 0)
    if absf(stops[i].origin.y-p.y)>7.: return false
    if level!=i: _place(i)
    _local=threshold.affine_inverse()*p
    return _local.length_squared()<38.*38.

func requested() -> bool:
    if not _near or active or _cooldown>.0 or guest or disabled or _player.state!="foot": return false
    if absf(_local.y)>.67 or _local.z>2.65 or _local.z< -2.37: return false
    if _local.z<.24: return absf(_local.x)<1.17
    return absf(_local.x)<1.41 and _local.length_squared()<7.3

func prompt() -> String:
    if not requested(): return ""
    return "Aufzug zur Wohnung  ·  45" if level!=1 else "Zum Empfang  ·  Erdgeschoss"

func choose(i:int) -> bool:
    if not requested(): return false
    if i<0: i=1 if level!=1 else 0
    if i==level:
        _hold=2.
        _event("error")
        return true
    if _game.streit.selected!=_game.streit.HANDS: _game.streit.stow()
    _player.social_lock=.0
    _player.view_yaw=INF
    _rate=1.
    _view=0
    goal=i
    _saved_mask=_cam.cull_mask|PEOPLE
    _event("select")
    _hold=.0
    _time=.0
    phase=Phase.ENTER if _local.z<.30 or (absf(_local.x)<.27 and _local.z<1.6) else Phase.ALIGN
    return true

func key(k:Key) -> bool:
    if not active and not requested(): return false
    var stop:=-1
    match k:
        KEY_1,KEY_KP_1: stop=0
        KEY_2,KEY_KP_2: stop=1
        KEY_3,KEY_KP_3: stop=2
    if not active: return choose(stop) if stop>=0 else false
    if k==KEY_F3 or k==KEY_F11: return false
    if k==KEY_ESCAPE and phase<Phase.RUN:
        _abort()
    elif stop>=0 and stop!=level and phase<=Phase.CLOSE:
        goal=stop
        _event("select")
    elif k in [KEY_C,KEY_V] and phase>=Phase.FACE and phase<Phase.EXIT:
        _view=1-_view
        _camera_lock=false
    elif k==KEY_SPACE and phase==Phase.RUN:
        _rate=4.
    return true

func _abort() -> void:
    phase=Phase.FREE
    _hold=1.6
    _cooldown=.36
    _time=.0
    goal=level
    _player.state="foot"
    _player.collider.disabled=false
    _player.velocity=Vector3.ZERO
    _player.social_lock=.0
    _cam.cull_mask=_saved_mask
    _cam.reset()
    _camera_lock=false

func reset() -> void:
    if active: _abort()
    guest=false
    _place(0)
    _near=false
    _cooldown=.0
    speed=.0
    _local=Vector3.INF
    if _car: _car.hide()

func _move(dt:float,to:Vector3) -> float:
    var difference:=threshold*to-_player.global_position
    difference.y=.0
    var walk:=difference.limit_length(.36)/.36
    _player.advance(dt,walk,false,true,false,false)
    return difference.length()

func _face(dt:float) -> void:
    var ahead:=threshold.basis.z
    _player.turn_to(atan2(ahead.x,ahead.z),dt,5.61)
    _player.advance(dt,Vector3.ZERO,false,false,false,false)

func _next(p:Phase) -> void:
    phase=p
    _time=.0

func _inside(_dt:float) -> void:
    var l:=_local
    var look:=Vector3(.17,1.37,-.27)
    var eye:=Vector3(.749,1.762,-2.256)
    if _view==1:
        eye=Vector3(-.69,1.816,-.314)
        look=Vector3(.063,1.377,-1.33)
    else:
        var w:=smoothstep(.0,.86,clampf(-l.z,.0,1.))
        eye=Vector3(.75,1.67,-2.11).lerp(eye,w)
    if riding:
        var turn:=sin(PI*clampf(_time/_duration,.0,1.))
        eye.x+=turn*(.097 if _view==0 else .109)
        eye.y-=turn*.034
        if _view==0: look=look.lerp(Vector3(1.12,1.705,-.253),turn*.65)
    var flip:=not _camera_lock
    _cam.cull_mask=(LAYER|PEOPLE) if riding else _saved_mask
    _cam.fov=61. if _view==0 else 54.
    _cam.look_at_from_position(threshold*eye,threshold*look)
    _cam.yaw=atan2(threshold.basis.z.x,threshold.basis.z.z)
    _cam.pitch=-.111
    if flip:
        _cam.reset_physics_interpolation()
        _camera_lock=true

func _start() -> void:
    var distance:=absf(stops[level].origin.y-stops[goal].origin.y)
    _duration=2.69+distance*.054
    _player.state="lift"
    _player.collider.disabled=true
    _player.velocity=Vector3.ZERO
    _player.avatar.play("stand",.34,1.,true)
    _event("start")
    _next(Phase.RUN)

func _journey(dt:float) -> void:
    var from:=stops[level]
    var to:=stops[goal]
    var t:=clampf(_time/_duration,.0,1.)
    # Constant-speed middle section, rounded acceleration and braking.
    var a:=minf(.3,1.95/_duration)
    var f:=(t-.5*a)/(1.-a)
    if t<a: f=t*t/(2.*a*(1.-a))
    if t>1.-a: f=1.-(1.-t)*(1.-t)/(2.*a*(1.-a))
    threshold=from.interpolate_with(to,f)
    speed=(to.origin.y-from.origin.y)*minf(1.,minf(t,1.-t)/a)/((1.-a)*_duration)
    floor_number=roundi(lerpf(NUMBER[level],NUMBER[goal],f))
    _player.global_position=threshold*REST
    _player.yaw=atan2(threshold.basis.z.x,threshold.basis.z.z)
    _player.avatar.rotation.y=_player.yaw
    _player.avatar.advance(dt)
    _player.state_time+=dt
    if t<1.: return
    _place(goal)
    _player.state="foot"
    _player.collider.disabled=false
    _player.velocity=Vector3.ZERO
    _player.saved_ground=threshold*OUT
    _player.state_time=.0
    _cam.far=7800. if level>0 else 2180.
    _cam.cull_mask=_saved_mask
    speed=.0
    _event("arrive")
    _game.nav._time=.0
    _game.nav.timer=3.12
    _next(Phase.OPEN)

func drive(dt:float) -> void:
    _time+=dt*(_rate if riding else 1.)
    _local=threshold.affine_inverse()*_player.global_position
    match phase:
        Phase.ALIGN:
            var align:=Vector3(.0,.004,1.12)
            if _move(dt,align)<.225: _next(Phase.ENTER)
            _cam.follow(dt)
        Phase.ENTER:
            var target:=REST if opening>.71 or _local.z<.17 else Vector3(.0,.004,.52)
            if _move(dt,target)<.079 and target==REST:
                _next(Phase.FACE)
            _cam.follow(dt)
        Phase.FACE:
            _face(dt)
            if _time<.279: _cam.follow(dt)
            else: _inside(dt)
            if _time>.725:
                _next(Phase.CLOSE)
        Phase.CLOSE:
            _face(dt)
            _inside(dt)
            if _time>1.16 and opening<=.001: _start()
        Phase.RUN:
            _journey(dt)
            _inside(dt)
            if _time>1.15 and _view!=0 and _duration-_time<1.15:
                _view=0
                _camera_lock=false
        Phase.OPEN:
            _face(dt)
            _inside(dt)
            if _time>1.37: _next(Phase.EXIT)
        Phase.EXIT:
            if _move(dt,OUT)<.166 or _time>3.74:
                _next(Phase.FREE)
                _cooldown=.46
                _hold=1.38
                _camera_lock=false
                _cam.reset()
            elif _time<.53:
                _inside(dt)
            else:
                if _camera_lock:
                    _camera_lock=false
                    _cam.reset()
                _cam.follow(dt)
    if phase in [Phase.ALIGN,Phase.ENTER] and _time>4.21:
        _abort()
        _game.hud.notice("Vor die geöffnete Tür treten",2.5)

func tick(dt:float) -> void:
    _cooldown=maxf(.0,_cooldown-dt)
    if not active:
        _near=_locate()
        if not _near:
            if _car and _car.visible:
                _car.hide()
                _place(level)
            return
    _prepare()
    _car.visible=true
    _car.global_transform=threshold
    _deck.visible=level==2 and not riding
    _local=threshold.affine_inverse()*_player.global_position
    var at_door:=absf(_local.x)<1.21 and absf(_local.y)<.79 and _local.z<1.93 and _local.z> -2.50
    _hold=maxf(.0,_hold-dt)
    var open:=phase in [Phase.ALIGN,Phase.ENTER,Phase.FACE,Phase.EXIT] or (phase==Phase.OPEN and _time>.24)
    if not active:
        if _host.gast.invited():
            _hold=.08 if guest or (at_door and _local.z<.49) else .0
        elif at_door:
            _hold=1.12
    open=open or (not active and _hold>.0)
    if _want!=open:
        if open and _slide==.0 and phase==Phase.FREE: _event("call")
        _event(("reverse" if _slide>.01 else "open") if open else "close")
        _want=open
    _slide=move_toward(_slide,1. if _want else .0,dt/DOOR_TIME)
    opening=smoothstep(.0,1.,_slide)
    _left.position.x=-.838*opening
    _right.position.x=.838*opening
    _door[level].collision_layer=0 if opening>.618 else 1
    _light.light_energy=3.12 if _local.z<.39 else .78
    _material.set_shader_parameter("passenger",_local)
    _material.set_shader_parameter("daylight",_game.city.weather.daylight)
    _material.set_shader_parameter("outdoor",level==2 and not riding)
    _material.set_shader_parameter("indicator",Vector4(floor_number,signf(speed),opening,goal if active else -1.))

