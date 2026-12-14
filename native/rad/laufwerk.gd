extends RefCounted
## Roll and crank angles follow travelled distance. The steer angle, turn
## rate, bank, and tyre contacts share the same 1.113 m wheelbase.
const M = preload("res://rad/masse.gd")
const Player = preload("res://play/player.gd")
const BASE := M.FRONT.z-M.REAR.z
const GEARS := [1.08,1.52,2.01,2.52,3.04]
const SLOPE := .31
const AIR := 3.13
const GRAVITY := 10.36
var speed:=.0
var yaw:=.0
var steer:=.0
var pitch:=.0
var lean:=.0
var wheel:=.0
var phase:=.0
var cadence:=.0
var effort:=.0
var brake:=.0
var travel:=.0
var height:=.0
var slow:=1.
var airborne:=.0
var grounded:=true
var lift:=.0
var gear:=0
var stop:=false
var skid:=.0
var shock:=.0
var struck:Node
var intensity:=.0
var rev:=.0
var burst:=false
var guard:=.0
var rain:=.0
var spin:=.0
var _angle:=.0
var _compress:=.0
var _gear_delay:=.0
var _throttle:=.0
var _recover:=false
var _block:=.0
var _buffer:=.0
var _hop:=.0
var _rest:=.0
var _offset:=.0
var _roll:=.0
var _lane:=.0
var _floor:=.0
var _sound
var _space:PhysicsDirectSpaceState3D
var _p:Player
var _bumper:=PhysicsShapeQueryParameters3D.new()
var _ray:=PhysicsRayQueryParameters3D.new()
var _hips:=PhysicsShapeQueryParameters3D.new()

func setup(body:Player,source,fx) -> void:
    _p=body
    _space=body.get_world_3d().direct_space_state
    _sound=fx
    yaw=source.yaw
    pitch=source.pitch
    _angle=pitch
    phase=source.phase
    wheel=source.wheel
    _floor=source.centre.y
    var tyre:=CapsuleShape3D.new()
    tyre.height=1.04
    tyre.radius=.194
    _bumper.shape=tyre
    _bumper.margin=.006
    _bumper.collision_mask=1|4
    _ray.collision_mask=1
    _hips.shape=_p.collider.shape
    _hips.collision_mask=1|4
    _hips.margin=.008

func _play(action:String,amount:float) -> void:
    if _sound:
        _sound.press(action,clampf(amount,.0,1.),_p.global_position)

func _ground(at:Vector3,reach:=.65,climb:=.30) -> float:
    _ray.from=at+Vector3.UP*climb
    _ray.to=at-Vector3.UP*reach
    var r:=_space.intersect_ray(_ray)
    return r.position.y if not r.is_empty() and r.normal.y>.65 else -INF

func exit_at(pos:Vector3) -> Vector3:
    var h:=_ground(pos,.42,.3)
    if not is_finite(h): return Vector3.INF
    pos.y=h+.018
    _hips.transform=Transform3D(Basis.IDENTITY,pos+_p.collider.position)
    if not _space.intersect_shape(_hips,1).is_empty(): return Vector3.INF
    _ray.from=_p.global_position+Vector3.UP*.87
    _ray.to=pos+Vector3.UP*.87
    return pos if _space.intersect_ray(_ray).is_empty() else Vector3.INF

func _clear(origin:Vector3,forward:Vector3) -> float:
    # Sweep the front half of the frame. The player's regular capsule
    # remains responsible for the rider and slides on small kerbs.
    _bumper.transform=Transform3D(Basis.IDENTITY,origin+Vector3.UP*.727)
    _bumper.motion=forward
    var hit:=_space.cast_motion(_bumper)
    return forward.length()*hit[0] if not hit.is_empty() else forward.length()

func _brake(dt:float,push:float,sprint:bool,slowly:bool) -> void:
    var accelerating:=push>.01 and not stop
    var backing:=push<-.08 and not stop and speed<=.05 and grounded
    rev=minf(.61,rev+dt) if backing else .0
    var reverse:=rev>.49
    if speed<.0 and push>=-.08 or push<-.08 and not reverse:
        accelerating=false
    var braking:=stop or (push<-.08 and not reverse) or speed<-.0 and not reverse
    if _p.stamina<=.04: _recover=true
    elif _p.stamina>.31: _recover=false
    burst=accelerating and sprint and not _recover and not slowly
    _p.stamina=clampf(_p.stamina+dt*(-.072 if burst else .027 if accelerating else .074),.0,1.)
    brake=move_toward(brake,clampf(absf(push)*1.3,.24,1.) if braking and not stop else 1. if stop else .0,dt*9.5)
    _throttle=move_toward(_throttle,maxf(.0,push) if accelerating else .0,dt*(4.9 if accelerating else 9.))
    var top:=((12.28 if burst else 4.1 if slowly else 8.44)*(.38+.62*_throttle))
    var power:=_throttle*(3.92 if burst else 2.71)
    power*=1.-.44*smoothstep(.0,top,speed)
    power*=1.-smoothstep(.88*top,top*1.04,speed)
    power*=1.+.045*sin(phase*2.-.72)
    effort=lerpf(effort,(_throttle*(1. if burst else .65)) if grounded and speed<top+.32 else .0,1.-exp(-dt*12.))
    if not grounded: return
    if reverse:
        speed=move_toward(speed,-1.15,dt*2.9)
    elif braking or brake>.09:
        var resistance:=lerpf(7.43,5.51,rain)
        speed=move_toward(speed,.0,dt*(.31+brake*resistance))
    else:
        var drag:=.173+.0041*speed*speed+.73*(1.-smoothstep(.0,1.3,absf(speed)))
        speed=maxf(.0,speed+(power-drag-7.91*sin(_angle))*dt)
        if not accelerating and speed<.18: speed=.0
    speed=clampf(speed,-1.16,14.4)

func _corner(dt:float,axis:float) -> void:
    var v:=absf(speed)
    var limit:=lerpf(.742,.107,smoothstep(.72,9.3,v))
    var grip:=lerpf(6.52,4.91,rain)-brake*.93
    var grip_angle:=atan(grip*BASE/maxf(.16,v*v))
    var target:=clampf(axis,-1.,1.)*minf(limit,grip_angle)
    var rate:=1.-exp(-dt*(9.5+smoothstep(.0,9.,v)*4.8))
    steer=lerpf(steer,target,rate)
    spin=clampf(tan(steer)*speed/BASE,-1.73,1.73)
    if grounded and v<1.53 and not stop:
        # A foot on the pavement lets us pivot out of a tight space.
        spin=lerpf(steer*1.97*(-1. if speed<-.1 else 1.),spin,smoothstep(.04,1.53,v))
    if not grounded: spin*=.21
    yaw=wrapf(yaw+spin*dt,-PI,PI)
    var lean_to:=atan(spin*speed/9.81)
    var a:=23.6*23.6*(lean_to-_roll)-34.5*_lane
    _lane+=a*minf(dt,.032)
    _roll=clampf(_roll+_lane*dt,-.65,.65)
    lean=_roll
    var slip:=smoothstep(4.25,8.35,v)*smoothstep(.66,.93,brake)
    if slip>.22 and skid<.17 and grounded:
        _play("skid",slip)
    skid=move_toward(skid,slip if grounded else .0,dt*5.7)

func _wheel(dt:float,distance:float) -> void:
    _gear_delay=maxf(.0,_gear_delay-dt)
    var rps:float=maxf(.0,speed)/(TAU*M.RADIUS*GEARS[gear])
    if _gear_delay<=.0:
        if gear<GEARS.size()-1 and rps>1.59:
            gear+=1
            _gear_delay=.29
        elif gear>0 and rps<.92:
            gear-=1
            _gear_delay=.21
    if speed<.16: gear=0
    var forward:=distance/M.RADIUS
    if not grounded: forward=speed*dt/M.RADIUS
    wheel=fposmod(wheel+forward*(1.-skid*.14),TAU)
    var drive:float=forward/GEARS[gear]/maxf(dt,.001)
    if speed<-.05:
        cadence=drive
    elif grounded and effort>.12:
        cadence=lerpf(cadence,drive,1.-exp(-dt*24.))
    else:
        cadence=move_toward(cadence,.0,dt*28.)
    cadence=clampf(cadence,-4.,11.9)
    phase=fposmod(phase+cadence*dt,TAU)
    travel+=absf(distance)

func _launch(dt:float,jump:bool) -> void:
    _buffer=maxf(.0,_buffer-dt)
    _rest=maxf(.0,_rest-dt)
    _compress=maxf(.0,_compress-dt*4.85)
    if jump and not stop: _buffer=.21
    if _buffer>.0 and _rest<=.0 and grounded and _hop<=.0 and speed>-.1:
        _hop=.111
        _buffer=.0
    if _hop>.0:
        _hop=maxf(.0,_hop-dt)
        if _hop<=.0 and grounded:
            _rest=.68
            _p.velocity.y=AIR+.39*smoothstep(.0,9.,speed)
            _play("hop",.65+.35*effort)
            grounded=false

func _move(dt:float,forward:Vector3) -> float:
    var point:=_p.global_position
    var before:=speed
    var vertical:=_p.velocity.y
    var dir:=forward*signf(speed)
    var distance:=absf(speed)*dt
    if distance>.00001:
        var offset:=.695 if speed>=.0 else .684
        var reach:=offset+distance
        var front:=_clear(point,dir*reach)
        var safe:=_ground(point+dir*(reach+.055),1.02 if not grounded else .58,.36)
        if not is_finite(safe) and grounded and height<.05:
            # Empty space beyond the quay. Never advance on a vertical
            # wall, or mistake a road crossing the river for water.
            front=.0
            guard=.38
        if front<reach-.00001:
            if absf(before)>1.94 and front>.0:
                var t:=_bumper.transform
                _bumper.transform.origin+=dir*(front+.012)
                var contacts:=_space.intersect_shape(_bumper,1)
                _bumper.transform=t
                if not contacts.is_empty() and contacts[0].collider is Node:
                    struck=contacts[0].collider.get_parent()
                    intensity=absf(before)
            speed=signf(speed)*maxf(.0,front-offset)/maxf(dt,.001)
            _block=.22
    _p.velocity=forward*speed
    _p.velocity.y=vertical-GRAVITY*dt
    _p.move_and_slide()
    var progress:=(_p.global_position-point).dot(forward)
    if grounded and _p.is_on_wall() and absf(speed)>.18 and absf(progress)<absf(speed)*dt*.71:
        if _p._try_step(forward*speed*dt,absf(progress)):
            progress=(_p.global_position-point).dot(forward)
        else:
            speed=move_toward(speed,.0,absf(speed)*.72)
    # The first powered stroke can add less than .03 m/s per tick.
    # A speed dead zone here would strand the crank near top dead centre.
    if absf(speed)<.00001: speed=.0
    var impact:=absf(before-speed)
    if impact>1.48:
        shock=clampf(impact/8.,.0,1.)
        _play("bump",shock)
        _compress=maxf(_compress,shock)
    var hit:=_p.is_on_floor()
    if not hit:
        airborne+=dt
    else:
        if airborne>.12:
            _compress=clampf(-vertical/3.5,.25,1.)
            _play("land",_compress)
        airborne=.0
    grounded=hit
    return progress

func _contact(dt:float,forward:Vector3) -> void:
    var p:=_p.global_position
    var front:=_ground(p+forward*M.FRONT.z,2.)
    var back:=_ground(p+forward*M.REAR.z,2.)
    var contact:=is_finite(front) and is_finite(back) and absf(front-back)<.43
    if contact:
        _angle=lerpf(_angle,atan((front-back)/BASE),1.-exp(-dt*22.))
        _floor=(back+front)*.5
    elif grounded:
        _angle=move_toward(_angle,.0,dt*1.9)
        _floor=p.y
    var rise:=clampf(_floor-p.y,-.124,.142) if grounded else .0
    _offset=lerpf(_offset,rise,1.-exp(-dt*29.))
    height=clampf(p.y-_floor,.0,4.) if not grounded else .0
    var arc:=clampf(_p.velocity.y/AIR,-1.,1.)*.154 if not grounded else .0
    pitch=lerpf(pitch,clampf(_angle,-SLOPE,SLOPE)+arc-.039*_compress,1.-exp(-dt*17.))
    lift=clampf(height*2.27+.54*float(_hop>.0)+.94*_compress+.18*shock,.0,1.)
    slow=lerpf(slow,(1.-smoothstep(.17,1.02,absf(speed))) if grounded else .0,1.-exp(-dt*10.4))

func pose() -> Transform3D:
    return M.frame(_p.global_position+Vector3.UP*(_offset+absf(sin(pitch-_angle))*.35),yaw,lean,pitch)

func step(dt:float,move:Vector2,sprint:bool,slowly:bool,jump:bool) -> void:
    if dt<=.0: return
    struck=null
    intensity=.0
    shock=maxf(.0,shock-dt*2.72)
    guard=maxf(.0,guard-dt)
    _block=maxf(.0,_block-dt)
    _launch(dt,jump)
    _brake(dt,move.y,sprint,slowly)
    _corner(dt,-move.x)
    var forward:=Vector3(sin(yaw),.0,cos(yaw))
    var progress:=_move(dt,forward)
    _wheel(dt,progress)
    _contact(dt,forward)
    _p.pace=absf(speed)
    _p.yaw=yaw
    _p.state_time+=dt

