extends MeshInstance3D
## A single physical keepsake. A throw commits to an intercept at release.
## The helmsman can still dodge, reverse or come back for a missed catch.
const Yard=preload("res://mainfunk/werft.gd")
const Guest=preload("res://mainfunk/gast.gd")
const GRAVITY:=9.81
const PLACE:=Vector3(.158,.795,-2.066)
enum { REST, AIR, FLOATING, SCOOP, DECK, PASS, TOW }
var state:=REST
var source: Guest
var receiver: Guest
var velocity:=Vector3.ZERO
var age:=.0
var _point:=Vector3.ZERO
var _phase:=.0
var _flight:=.0
var _angle:=.0
var _spin:=.0
var _spring:=.0
var _tilt:=.0
var _roll:=.0
var _recoil:=.0
var _shade: MeshInstance3D
var _probe:=PhysicsRayQueryParameters3D.new()

func setup(boat) -> void:
    name="Käptn Schorsch"
    mesh=Yard.new().captain()
    _shade=MeshInstance3D.new()
    _shade.mesh=Yard.new().shade()
    _shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _shade.position=PLACE-Vector3.UP*.005
    _shade.rotation.x=.025
    boat.hull.add_child(_shade)
    _shade.hide()
    _probe.collision_mask=1
    _probe.exclude=boat._traffic.bodies
    hide()

func _change(mode: int) -> void:
    state=mode
    if _shade:
        _shade.visible=mode==DECK
    age=.0

func moor(guest: Guest) -> void:
    if is_instance_valid(receiver):
        receiver.catching=.0
    if is_instance_valid(source):
        source.cradling=.0
        source.release_duck(.0)
    receiver=null
    source=guest
    _change(REST)
    _tilt=.0
    _roll=.0
    _spring=.0
    _recoil=.0
    velocity=Vector3.ZERO
    visible=guest!=null
    if guest:
        guest.cradling=1.
        _held()
        reset_physics_interpolation()

func _held() -> void:
    var seat:=source.socket()
    global_transform=Transform3D(source.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-.078+.055*sin(_phase*3.)),seat)

func _fly(target: Vector3,duration: float,spin: float) -> void:
    _flight=duration
    _point=global_position
    velocity=(target-_point)/duration+Vector3.UP*(GRAVITY*.5*duration)
    _angle=global_rotation.y
    _spin=spin

func cast_off(boat,impact: bool) -> void:
    _held()
    var direction:=Vector3(sin(boat.yaw),.0,cos(boat.yaw))
    var run: Vector3=boat._velocity
    var distance:=global_position.distance_to(boat._centre)
    var t:=.89 if impact else clampf(.69+.025*distance,.78,1.26)
    # The rail takes much of MONA's speed on a strike. On a clean pass
    # the crew must lead by a whole boat length, often several.
    if impact:
        # The sideways skid dies out as the grip recovers. Integrate the
        # transient for a fraction of a second, not the entire flight.
        var keel: Vector3=direction*boat.speed
        run=keel+(run-keel)*.26
    var dest: Vector3=boat._centre+run*t-direction*(1.35 if impact else 1.97)
    dest.y=boat._height+PLACE.y
    _change(AIR)
    _fly(dest,t,(1. if source.position.x<.0 else -1.)*(6.62 if impact else 3.42))
    source.cradling=.0
    source.release_duck(.0)

func overboard(boat) -> void:
    var side: Vector3=boat.hull.global_basis.x
    _change(AIR)
    _fly(global_position+side*(4.7 if boat._spin<.0 else -4.7)-boat.hull.global_basis.z*2.9-Vector3.UP*1.1,.71,7.3)

func relay(guest: Guest) -> void:
    receiver=guest
    _change(PASS)
    var delta:=guest.socket()-global_position
    var t:=clampf(.66+delta.length()*.027,.75,1.3)
    _fly(guest.socket()+guest.ship.hull.basis.z*guest.ship.speed*t,t,4.7)

func _scoop(boat) -> void:
    _change(SCOOP)
    _point=boat.hull.to_local(global_position)
    _angle=wrapf(global_rotation.y-boat.yaw-PI,-PI,PI)
    velocity=Vector3.ZERO
    _spring=1.44
    _recoil=2.74

func _air(dt: float,boat) -> void:
    var from:=global_position
    velocity.y-=GRAVITY*.5*dt
    var at:=from+velocity*dt
    velocity.y-=GRAVITY*.5*dt
    var turn:=age*_spin
    if state==PASS:
        var remaining:=maxf(.0,_flight-age)
        receiver.catching=smoothstep(.0,.48,age)
        var projected:=receiver.socket()+receiver.ship.hull.basis.z*receiver.ship.speed*remaining
        at=_point.lerp(projected,clampf(age/_flight,.0,1.))+Vector3.UP*(GRAVITY*.5*age*remaining)
    _probe.from=from+Vector3.UP*.26
    _probe.to=at+Vector3.UP*.26
    var wall:=get_world_3d().direct_space_state.intersect_ray(_probe)
    if wall:
        if receiver:
            receiver.catching=.0
            receiver=null
        _change(AIR)
        velocity=velocity.bounce(wall.normal)*.28
        at=wall.position+wall.normal*.12-Vector3.UP*.26
    var spin:=Basis(Vector3.UP,_angle+turn)*Basis(Vector3.RIGHT,.29*sin(turn))*Basis(Vector3.BACK,.36*sin(turn*1.63))
    global_transform=Transform3D(spin,at)
    if state==PASS and age>=_flight:
        moor(receiver)
        return
    var deck: Vector3=boat.hull.to_local(at)
    if boat.active and state==AIR and velocity.y<.0 and age>.27 and deck.y<=.986 and deck.y>-.24 and absf(deck.x)<1.32 and absf(deck.z)<3.15:
        _scoop(boat)
        return
    if at.y<=boat.river.surface_at(at)-.094:
        if receiver:
            receiver.catching=.0
            receiver=null
        _change(FLOATING)
        boat.river.splash(at,velocity.limit_length(6.6))
        velocity.y=.0
        velocity=velocity.limit_length(3.2)
        _angle=global_rotation.y
        _spring=-1.24

func _floating(dt: float,boat) -> void:
    var at:=global_position
    var current: Vector3=boat.river.current_at(at)
    velocity=velocity.lerp(current,1.-exp(-dt*2.1))
    var to:=at+velocity*dt
    if boat.river.water_at(to):
        at=to
    else:
        velocity*= -.4
    _angle+=dt*(.31+_spin*exp(-age*2.4))
    var wave: float=boat.river.surface_at(at)-.116
    _spring+=dt*((wave-at.y)*123.-_spring*6.92)
    at.y+=dt*_spring
    var tip:=.12*sin(2.17*_phase)+.42*_spring
    global_transform=Transform3D(Basis(Vector3.UP,_angle)*Basis(Vector3.RIGHT,tip)*Basis(Vector3.BACK,.14*sin(_phase*4.8)),at)
    # The gunwales can scoop her up on either side, also in reverse.
    if not boat.active:
        if at.distance_squared_to(boat.player.global_position)<1.76 and age>.21:
            _change(TOW)
        return
    var local: Vector3=boat.hull.to_local(at)
    if age>.34 and absf(local.x)<2.06 and absf(local.z)<3.17:
        boat.river.splash(at,Vector3.DOWN*2.3)
        _scoop(boat)

func splash_down(boat) -> void:
    if state==DECK or state==SCOOP:
        _change(AIR)
        velocity=boat._velocity*.31
        _spin=3.
        _angle=global_rotation.y

func _tow(dt: float,boat) -> void:
    if boat.active:
        _scoop(boat)
        return
    # Stay just outside the swimmer's stroke. This has no collider and
    # never modifies the swimmer or sets a destination for them.
    var p: Vector3=boat.player.global_position
    var axis:=Basis(Vector3.UP,boat.player.yaw)
    var target:=p+axis*Vector3(.68,.0,-.86)
    var here:=global_position
    target.y=here.y
    if not boat.river.water_at(target):
        target=p
        target.y=here.y
    here=here.lerp(target,1.-exp(-dt*5.36))
    here.y=boat.river.surface_at(here)-.117
    _angle=lerp_angle(_angle,boat.player.yaw,1.-exp(-dt*2.7))
    global_transform=Transform3D(Basis(Vector3.UP,_angle)*Basis(Vector3.RIGHT,.15*sin(_phase*4.)),here)

func _aboard(dt: float,boat) -> void:
    var lift:=.0
    var yaw:=PI-.62
    var seat:=PLACE
    if state==SCOOP:
        var t:=minf(1.,age/.49)
        seat=_point.lerp(PLACE,smoothstep(.0,1.,t))
        yaw=lerp_angle(PI+_angle,yaw,t)
        lift=sin(PI*t)*(.44+maxf(.0,.78-_point.y)*.86)
        if t>=1.:
            _change(DECK)
    else:
        _spring+=dt*(-99.*_tilt-5.3*_spring+.72*boat._surge)
        _tilt+=dt*_spring
        _recoil+=dt*(-83.*_roll-4.9*_recoil+6.*boat._roll_rate)
        _roll+=dt*_recoil
        lift=.081*absf(sin(age*15.))*exp(-age*4.6)
        yaw+=.23*sin(_phase*1.73)+.25*boat.steer
    _shade.visible=state==DECK or age>.34
    _shade.transparency=clampf(lift*2.,.0,1.)
    var pose:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,_tilt)*Basis(Vector3.BACK,_roll)
    global_transform=boat.hull.global_transform*Transform3D(pose,seat+Vector3.UP*lift)

func tick(dt: float,boat) -> void:
    age+=dt
    _phase+=dt
    match state:
        REST:
            if source:
                _held()
        AIR,PASS:
            _air(dt,boat)
        FLOATING:
            _floating(dt,boat)
        SCOOP,DECK:
            _aboard(dt,boat)
        TOW:
            _tow(dt,boat)
