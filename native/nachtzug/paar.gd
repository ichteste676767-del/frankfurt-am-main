extends Node3D
## Seats, crowds and stair movement still belong to the city. These two
## characters are guests on the existing station rig. Keep the parent in
## station coordinates so its ankle and trolley IK can read the ramp.
const Tin=preload("res://nachtzug/blech.gd")
const Station=preload("res://hbf/lage.gd")
class Dancer extends "res://hbf/pendler/figur.gd":
    var hand:=Vector3.INF
    var back:=Vector3.INF
    var weight:=.0
    var leading:=false
    var partner_height:=1.7

    func _around() -> void:
        # Egon is taller. Aim for the other person's back, otherwise
        # his hands meet at the back of Hedi's head during the farewell.
        for arm in [_left,_right]:
            var side:=1. if arm==_left else -1.
            var wrist: int=arm[2]
            var level:=partner_height*(.59 if leading else .758)
            var target:=Vector3(.158*side,level,partner_at.z+.086)
            _chain(arm,matrices[wrist].origin.lerp(target,reach),Vector3(side,-.45 if leading else -.08,.3))
            _hand_turn(arm,Basis(Vector3.BACK,-1.34*side)*Basis(Vector3.RIGHT,.04),embrace)

    func adjust_pose(pose: Array[Transform3D]) -> void:
        super.adjust_pose(pose)
        if weight<=.001 or _left.is_empty(): return
        var side:=1. if leading else -1.
        for pair in [[_left if leading else _right,hand,side],[_right if leading else _left,back,-side]]:
            var arm: Array=pair[0]
            var wrist: int=arm[2]
            var local:=to_local(pair[1])
            var pole:=Vector3(pair[2],-.62,-.69)
            _chain(arm,matrices[wrist].origin.lerp(local,weight),pole)

var artist:=Dancer.new()
var cans: Tin
var woman:=false
var _flower: MeshInstance3D
var _placed:=false
var _flying: Transform3D
var _resting: Transform3D
var _set_down:=-1.
var _speaking:=.0
var _mood:=.0
var _wave:=.0
var _gesture:=""
var _last:=Vector3.INF
var _stride:=.0
var _ground:=.0

func setup(is_hedi: bool) -> void:
    woman=is_hedi
    name="Hedi" if woman else "Egon"
    add_child(artist)
    artist.setup("oma" if woman else "banker",1,9.42 if woman else 1.94)
    artist.blend_arms(true)
    artist.leading=woman
    if woman:
        artist.variation(Vector3(1.38,.42,.55),Vector3(.58,.68,.86))
        artist.equip("roll",Color("ee334e"))
        cans=Tin.new()
        add_child(cans)
        cans.setup(artist.item)
    else:
        artist.variation(Vector3(.44,.94,1.28),Vector3(.76,.87,1.))
        artist.equip("flower",Color("f49e35"))
    _flower=Tin.rosette(artist,woman)
    artist.item.detail(false)
    hide()

func say(seconds: float,action: String) -> void:
    _speaking=seconds
    _mood=seconds+.52
    _gesture=action

func wave() -> void:
    _wave=1.75

func put_down(frame: Transform3D) -> void:
    if _placed: return
    _placed=true
    _set_down=.0
    _flying=artist.item.global_transform
    _resting=frame
    artist.prop=""
    artist.left_loaded=false
    artist.item.top_level=true
    artist.item.global_transform=_flying
    _wave=.0

func rest() -> void:
    hide()
    if cans: cans.hide()
    if artist.item.top_level: artist.item.hide()
    _last=Vector3.INF
    _stride=.0

func _dress() -> void:
    var j: int=artist.slots.Head if woman else artist.slots.Spine02
    var pose:=artist.matrices[j]
    var rot:=(pose.basis*artist.model.inverse[j].basis).orthonormalized()
    var off:=Vector3(-.085,.124,.026) if woman else Vector3(.105,.058,.128)
    _flower.transform=Transform3D(rot*Basis(Vector3.UP,-.91 if woman else .23),pose.origin+rot*off)

func _props(dt: float,pace: float) -> void:
    if _placed:
        artist.item.show()
        if _set_down<1.:
            _set_down=minf(1.,_set_down+dt*1.07)
            var mix:=smoothstep(.0,1.,_set_down)
            var landed:=_flying.interpolate_with(_resting,mix)
            landed.origin.y+=sin(PI*mix)*(.085 if woman else .26)
            artist.item.global_transform=landed
    if cans:
        cans.show()
        var y:=_resting.origin.y-.041 if _placed else global_position.y
        if not _placed and position.x> -56. and position.x< -47.:
            y=Station.floor_y(Station.local(artist.item.global_position).x)
        cans.tow(dt,y)
        cans.flutter(dt)
    artist.pull=move_toward(artist.pull,smoothstep(.15,1.22,pace),dt*2.96)
    _dress()

func _floor_position(at: Vector3) -> Vector3:
    var local:=Station.local(at)
    if local.x> -100. and local.x<.6 and absf(local.z)<3.:
        at.y=Station.floor_y(local.x)
        return at
    var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.27,at-Vector3.UP*.32,1)
    var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    if not hit.is_empty() and absf(hit.position.y-at.y)<.185:
        at.y=hit.position.y
    return at

func pose(dt: float,at: Vector3,watch: Vector3,player: Vector3,rain: float,dance:=false,hold:=false) -> void:
    var snap:=not _last.is_finite() or _last.distance_squared_to(at)>9.
    if not snap:
        at=_last.move_toward(at,6.46*dt)
    var step:=(at-_last)/maxf(.001,dt) if not snap else Vector3.ZERO
    _last=at
    step.y=.0
    var pace:=step.length()
    _stride=lerpf(_stride,pace,1.-exp(-dt*17.))
    var grounded:=_floor_position(at)
    _ground=grounded.y if snap else move_toward(_ground,grounded.y,dt*1.45)
    global_position=Vector3(at.x,_ground,at.z)
    show()
    var target:=watch-at
    var motion:=pace>.195 and not dance and artist.reach<.01
    var facing:=step if motion else target
    var before:=rotation.y
    if facing.x*facing.x+facing.z*facing.z>.001:
        var angle:=atan2(facing.x,facing.z)-Station.YAW
        rotation.y=angle if snap or hold else rotate_toward(before,angle,dt*(6.9 if motion else 3.64))
    var spin:=.0 if snap else angle_difference(before,rotation.y)/maxf(.001,dt)
    var near:=player.distance_to(at)
    artist.set_detail(0 if near<8. else 1)
    _speaking=maxf(.0,_speaking-dt)
    _mood=maxf(.0,_mood-dt)
    _wave=maxf(.0,_wave-dt)
    artist.wave=move_toward(artist.wave,1. if _wave>.0 and not dance else .0,dt*3.1)
    artist.weight=move_toward(artist.weight,1. if hold else .0,dt*3.6)
    artist.speak=.8 if _speaking>.0 else .0
    artist.smile=.86 if dance or _gesture=="laugh" and _mood>.0 else .34
    artist.attention=watch if not motion or step.normalized().dot(target.normalized())>.14 else at+step+Vector3.UP*1.46
    artist.wetness=rain
    var style:="listen" if woman else "stand"
    var tempo:=.96
    if _mood>.0: style=_gesture
    if artist.reach>.01:
        style="stand"
    elif dance and not hold:
        style="dance2" if woman else "dance"
    elif motion or hold:
        style="walk" if _stride<1.55 else ("quickwalk" if _stride<2.1 else ("run2" if _stride<3.68 else "run"))
        tempo=clampf(_stride/maxf(.25,artist.natural_speed(style)),.58,1.32)
    artist.play(style,.20,tempo)
    var velocity:=global_basis.transposed()*step
    if snap and artist.hold: artist.hold.reset()
    artist.locomotion(dt,velocity,spin,velocity,motion or hold)
    artist.advance(dt)
    _props(dt,pace)
    if snap: reset_physics_interpolation()
