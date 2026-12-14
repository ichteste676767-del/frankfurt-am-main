extends Node3D
## A bike stays where the rider leaves it. Fast travel to the marked
## starting point always lays out one bicycle on the station forecourt.
const Bike = preload("res://rad/radbau.gd")
const M = preload("res://rad/masse.gd")
const Stops = preload("res://rad/depots.gd")
const Drive = preload("res://rad/laufwerk.gd")
const Rider = preload("res://rad/kurbel.gd")
const Indoor = preload("res://world/innenraum.gd")
const SWING := 1.33
const CONTROLS := "W   Treten     S   Bremsen     Umschalt   Sprint     Leertaste   Springen"
const OFFER := "Mainwerk 069   ·   Rad nehmen"
enum Stage {AWAY, WALK, MOUNT, RIDE, PARK}
var depots:=Stops.new()
var motion:=Drive.new()
var sound:=preload("res://rad/radklang.gd").new()
var radler:=preload("res://rad/radler.gd").new()
var kurier:=preload("res://rad/kurier.gd").new()
var active:=false
var water:=preload("res://rad/gischt.gd").new()
var response:=preload("res://rad/ruecksicht.gd").new()
var hands:=preload("res://rad/augen.gd").new()
var source:Stops.Stand
var stage:=Stage.AWAY
var _rider:=Rider.new()
var _lamp:=SpotLight3D.new()
var _light:=.0
var _side:=1.
var _target:=Vector3.ZERO
var _outside:=Transform3D.IDENTITY
var _t:=.0
var _drag:=.0
var _lamp_mode:=-1
var _bell:=.0
var _game
var _p:CharacterBody3D
var _cam
var _last_safe:=Vector3.ZERO
var _boarding:=false
var _exit_angle:=.0
var _guarded:=false

func setup(game) -> void:
    _game=game
    _p=game.player
    _cam=game.camera
    name="Mainwerk"
    depots.setup(self,game.city)
    add_child(sound)
    sound.setup(game)
    add_child(radler)
    radler.setup(game)
    radler.parking(depots.stands)
    radler.bell.connect(_in_town)
    add_child(kurier)
    kurier.setup(game,self)
    game.departing.connect(kurier.reset)
    add_child(water)
    water.setup()
    add_child(_lamp)
    _lamp.light_color=Color("#fff2db")
    _lamp.spot_range=15.8
    _lamp.spot_angle=19.7
    _lamp.spot_attenuation=1.48
    _lamp.spot_angle_attenuation=1.83
    _lamp.light_specular=.36
    _lamp.hide()
    refresh()

func _in_town(at:Vector3) -> void:
    sound.press("bell",1.,at)

func refresh() -> void:
    depots.find(_cam.global_position,_p.global_position,source,true)
    radler.tick(.0,_cam.global_position,_p.global_position)

func arrive() -> void:
    depots.stands[0].return_home()
    refresh()
    _game.hud.notice("Mainwerk 069   ·   F  Aufsteigen",2.4)

func riding() -> bool:
    return active and stage==Stage.RIDE

func offered() -> bool:
    return not active and depots.next!=null and _p.state=="foot" and not _game.club.in_club and not _game.lens_scope.engaged and not _game.kaiser.active and not _game.hbf.at_counter()

func _choose_side(enter:bool) -> bool:
    var turn:=Basis(Vector3.UP,motion.yaw)
    var foot:Vector3=_p.global_position
    var first:=1. if not enter or (foot-source.centre).dot(turn.x)>=.0 else -1.
    for offset in [Vector2(.58,-.12),Vector2(.74,-.31),Vector2(.68,.21),Vector2(.67,-.76)]:
        for side in [first,-first]:
            var spot:=motion.exit_at(source.centre+turn*Vector3(side*offset.x,.0,offset.y))
            if spot.is_finite():
                _target=spot
                _side=side
                return true
    return false

func mount() -> bool:
    if active: return true
    depots.find(_cam.global_position,_p.global_position,null)
    if not offered(): return false
    source=depots.next
    source.obstacle.collision_layer=0
    motion=Drive.new()
    motion.setup(_p,source,sound)
    if not _choose_side(true) or not motion.exit_at(source.centre).is_finite():
        _game.hud.notice("Gerade zu eng. Warte, bis der Weg frei ist.",1.8)
        source.obstacle.collision_layer=4
        source=null
        return true
    _game.streit.stow()
    _game.handlight.enabled=false
    _cam.conversation(Vector3.INF)
    if _game.nav.promenade: _game.nav.set_pin(Vector3.INF,"")
    _cam._turn_input=.0
    active=true
    _p.social_lock=.0
    _p.state="rad"
    _p.view_yaw=INF
    _p.velocity=Vector3.ZERO
    _p.state_time=.0
    _p.pace=.0
    _last_safe=source.centre
    _light=.0
    _t=.0
    _drag=.0
    _exit_angle=.0
    _guarded=false
    source.node.show()
    stage=Stage.WALK
    return true

func _walk(dt:float) -> void:
    var v:Vector3=_target-_p.global_position
    v.y=.0
    _drag+=dt
    if v.length_squared()>.075*.075 and _drag<1.77:
        _p.state="foot"
        _p.advance(dt,v.normalized()*minf(1.,v.length()*6.7),false,true,false,false)
        _p.state="rad"
        return
    if v.length_squared()>.39*.39:
        reset()
        _game.hud.notice("Geh näher an den Sattel.",1.5)
        return
    _outside=_p.avatar.global_transform
    _outside.basis=_outside.basis.orthonormalized()
    _outside.origin.y=source.centre.y
    _rider.setup(_p.avatar)
    _boarding=true
    _p.pace=.0
    _p.velocity=Vector3.ZERO
    _p.yaw=motion.yaw
    stage=Stage.MOUNT
    sound.press("mount",1.,source.centre)

func _swing(dt:float) -> void:
    var on:=stage==Stage.MOUNT
    _t=clampf(_t+dt/SWING*(1. if on else -1.),.0,1.)
    var close:=smoothstep(.19,.81,_t)
    var stand:=1.-smoothstep(.12,.34,_t)
    var node:=source.node
    _p.global_position=_outside.origin.lerp(source.centre,close)
    _p.yaw=lerp_angle(_outside.basis.get_euler().y,motion.yaw,smoothstep(.04,.64,_t))
    _p.velocity=Vector3.ZERO
    var frame:=M.frame(source.centre,motion.yaw,stand*Stops.FLANK,source.pitch)
    node.global_transform=frame
    motion.steer=Stops.TURN*(1.-smoothstep(.24,.91,_t))+_exit_angle*smoothstep(.71,1.,_t)
    _rider.mount(dt,frame,motion.phase,motion.steer,_t,_outside,_side)
    _headlight(dt,frame,close)
    node.pose(motion.wheel,motion.phase,motion.steer,_rider.pedal_pitch,.0,_light,stand)
    if on and _t>=1.:
        stage=Stage.RIDE
        _p.yaw=motion.yaw
        _cam._turn_input=.0
        _game.hud.notice(CONTROLS,3.9)
    elif not on and _t<=.0:
        var exit:=_outside
        reset()
        _p.warp(exit.origin,exit.basis.get_euler().y)
        _p.avatar.reset_physics_interpolation()
        depots.find(_cam.global_position,_p.global_position,null,true)

func _stand() -> void:
    if not _choose_side(false):
        motion.stop=false
        _game.hud.notice("Zum Absteigen etwas mehr Platz lassen.",2.)
        return
    _outside=Transform3D(Basis(Vector3.UP,motion.yaw-.45*_side),_target)
    _p.velocity=Vector3.ZERO
    _p.pace=.0
    source.phase=motion.phase
    source.wheel=motion.wheel
    source.pitch=motion.pitch
    _exit_angle=motion.steer
    stage=Stage.PARK
    _t=1.
    sound.press("unmount",1.,source.centre)

func _headlight(dt:float,frame:Transform3D,opening:=1.) -> void:
    var auto:float=maxf(_game.city.weather.street_lights,smoothstep(.18,.62,motion.rain))
    _light=lerpf(_light,opening*(auto if _lamp_mode<0 else float(_lamp_mode)),1.-exp(-dt*12.))
    _lamp.visible=_light>.035
    if not _lamp.visible: return
    var turn:=Basis(M.FORK,motion.steer)
    var dir:=frame.basis*turn
    var origin:=frame*(M.STEM+turn*(Bike.HEADLIGHT-M.STEM))
    _lamp.light_energy=_light*3.1
    _lamp.look_at_from_position(origin+dir.z*.06,origin+dir.z-dir.y*.144,dir.y)

func step(dt:float,move:Vector2,sprint:bool,slow:bool,jump:bool,use:bool) -> void:
    if not active: return
    if use: ring()
    _p.wet=maxf(Indoor.rain(_game.city.sectors,_p.global_position,_game.city.weather.rain),_p.wet-dt*.017)
    _p.avatar.wetness=_p.wet
    if stage==Stage.WALK:
        _walk(dt)
    elif stage!=Stage.RIDE:
        _swing(dt)
    else:
        motion.step(dt,move,sprint,slow,jump)
        response.tick(_game,dt,motion)
        if not _p.global_position.is_finite() or _p.global_position.y<_last_safe.y-2.2:
            var safe:=_last_safe
            var yaw:=motion.yaw
            source.centre=safe
            reset()
            _p.warp(safe+Vector3.UP*.15,yaw)
            _cam.reset()
            return
        if motion.grounded:
            _last_safe=_p.global_position
        if motion.guard>.0 and not _guarded:
            _game.hud.notice("Am Rand   ·   S halten zum Zurücksetzen",1.77)
            _guarded=true
        elif motion.guard<=.0:
            _guarded=false
        var f:=motion.pose()
        source.centre=f.origin
        source.yaw=motion.yaw
        var node:=source.node
        node.global_transform=f
        node.ground(motion.height)
        water.tick(dt,f,motion,_game.city.weather.daylight,true)
        var look:=clampf(wrapf(_cam.yaw-motion.yaw,-PI,PI),-.86,.86)
        _rider.ride(dt,f,motion.phase,motion.steer,motion.speed,motion.effort,motion.lift,motion.slow,look)
        _headlight(dt,f)
        node.pose(motion.wheel,motion.phase,motion.steer,_rider.pedal_pitch,motion.brake,_light,.0)
        if motion.stop and motion.grounded and motion.slow>.94 and absf(motion.speed)<.04:
            _stand()
    _cam.follow(dt)
    hands.update(_p.avatar,active and _cam.mode==2)

func reset() -> void:
    if not active: return
    if _game.hud._notice==CONTROLS:
        _game.hud.notice("",.0)
    _lamp.hide()
    water.reset()
    hands.release()
    _light=.0
    if _boarding: _rider.release()
    _boarding=false
    _p.avatar.transform=Transform3D(Basis(Vector3.UP,_p.yaw),Vector3.ZERO)
    if _p.state=="rad":
        _p.state="foot"
        _p.velocity=Vector3.ZERO
        _p.pace=.0
    if stage==Stage.RIDE:
        source.centre=_last_safe
        source.wheel=motion.wheel
        source.phase=motion.phase
        source.pitch=.0
    source.park()
    source=null
    active=false
    stage=Stage.AWAY
    sound.tick(.0,_p.global_position,.0,.0,.0,.0,true,false)

func ring() -> void:
    if _bell>.0: return
    _bell=.29
    sound.press("bell",1.,source.centre)
    radler.ring(source.centre)
    kurier.bell()
    response.ring(_game,source.centre,motion.speed)

func key(k:Key) -> bool:
    if not active: return false
    match k:
        KEY_F:
            if stage==Stage.RIDE:
                motion.stop=not motion.stop
            elif stage==Stage.WALK:
                reset()
            elif stage==Stage.MOUNT:
                stage=Stage.PARK
        KEY_E,KEY_Q: ring()
        KEY_I: kurier.key(k)
        KEY_L:
            _lamp_mode=posmod(_lamp_mode+2,3)-1
            _game.hud.notice(["Licht automatisch","Licht aus","Licht an"][_lamp_mode+1],1.65)
        KEY_C: _cam.cycle()
        KEY_V: _cam.eyes()
        KEY_SPACE: _game._jump=true
        KEY_Y:
            if _game.kaiser.vinyl: _game.kaiser.vinyl.headphones()
        KEY_M,KEY_ESCAPE,KEY_P,KEY_H,KEY_TAB,KEY_F3,KEY_F11,KEY_Z,KEY_N: return false
    return true

func tick(dt:float) -> void:
    _bell=maxf(.0,_bell-dt)
    depots.find(_cam.global_position,_p.global_position,source)
    var film:float=maxf(_game.city.weather.rain,_game.city.sectors.boden.retained_water()*.49)
    motion.rain=film
    Bike.wet(film)
    radler.tick(dt,_cam.global_position,_p.global_position)
    kurier.tick(dt)
    sound.tick(dt,source.centre if active else _p.global_position,motion.speed,motion.phase,motion.effort,motion.brake,motion.grounded,riding())

func draw(d) -> void:
    var pos:=Vector2(d.size.x*.974-188.,d.size.y*.951-67.)
    d.draw_rect(Rect2(pos,Vector2(188.,67.)),d.INK)
    d.words("069",pos+Vector2(13.,29.),17,d.AMBER,true)
    d.words("%3d"%roundi(absf(motion.speed)*3.6),pos+Vector2(72.,31.),26,d.LIGHT,true)
    d.words("km/h",pos+Vector2(141.,30.),13,d.GREY)
    var run:="%.2f km"%(motion.travel*.001) if motion.travel>=1000. else "%d m"%roundi(motion.travel)
    var status:="Gang %d   ·   "%(motion.gear+1)+run
    if not riding() or motion.stop:
        status="Absteigen" if stage==Stage.PARK or motion.stop else "Aufsteigen"
    elif motion.speed<-.05:
        status="Zurücksetzen"
    d.words(status,pos+Vector2(13.,52.),14,d.AQUA,true)
    d.draw_rect(Rect2(pos+Vector2(.0,64.),Vector2(188.*_p.stamina,3.)),d.AMBER if motion.burst else d.AQUA)
    if d._caption_left<=.0 and riding():
        d._legend([["F","Absteigen"],["I","Post" if kurier.active else "Kurier"],["E","Klingeln"],["L","Licht"],["V","Sicht"]],d.size.x*.5-187.,d.size.y*.945)
    kurier.draw(d)

