extends RefCounted
## Final step at the counter. Large displacements go through Player.advance
## (including collision, pressure and footsteps). The last short step is a
## split stance inside the standing footprint. Never move the visual root
## off the player or reset the walk cycle on E / Esc.
const Human=preload("res://humans/human.gd")
const Arm=preload("res://play/handgriff_arm.gd")
const Player=preload("res://play/player.gd")
const ARC:=["salon_cabinet","salon_bembel","salon_lichtstau"]
const DECK:=["vinyl_listen","vinyl_listen2"]
const PIN:=["salon_flipper","salon_flipper2"]
var mechanism:=preload("res://play/handgriff_mechanik.gd").new()
var left: Arm
var right: Arm
var actor: Human
var site:=""
var model:=Transform3D.IDENTITY
var weight:=.0
var stick:=Vector2.ZERO
var press:=.0
var button:=.0
var _wanted:=Vector2.ZERO
var _held:=.0
var _switch:=.0
var _pulse:=.0
var _time:=.0
var _stance:=Vector3.ZERO
var _heading:=.0
var _age:=.0
var _clock:=-1.
var _base: Array[Transform3D]=[]
var _feet: Array=[]
var _relative:=Transform3D.IDENTITY
var _pose_only:=false
var _last: Array[Transform3D]=[]
var _arc: Array[Quaternion]=[]
var _detach:=.0
var _yaw:=.0
var _counter_turn:=.0

func prepare(venue) -> void:
    for id in ARC+DECK:
        if not venue.spots.has(id): continue
        var mark: Dictionary=venue.spots[id]
        mechanism.engage(venue,id,Transform3D(Basis(Vector3.UP,mark.yaw-PI),mark.point))
        mechanism.release()

func begin(p: Player,id: String,mark: Dictionary) -> void:
    if site==id and actor==p.avatar:
        return
    clear()
    actor=p.avatar
    site=id
    model=Transform3D(Basis(Vector3.UP,mark.yaw-PI),mark.point)
    _heading=mark.yaw
    if site in ARC or site in DECK: mechanism.engage(p.district.sectors.kaiser,id,model)
    _pose_only=id not in ARC and id not in DECK and id not in PIN and id not in ["vinyl_browse","salon_orakel"]
    left=Arm.new(actor,false)
    right=Arm.new(actor,true)
    for side in ["Left","Right"]:
        _feet.append([actor.slots[side+"UpLeg"],actor.slots[side+"Leg"],actor.slots[side+"Foot"],[]])

func clear() -> void:
    mechanism.release()
    if is_instance_valid(actor) and actor.clock==_clock and not _base.is_empty():
        actor.matrices.assign(_base)
        _publish()
    _base.clear()
    _last.clear()
    _arc.clear()
    _detach=.0
    _feet.clear()
    actor=null
    left=null
    right=null
    _time=.0
    weight=.0
    _age=.0
    _clock=-1.
    _pulse=.0
    press=.0
    _switch=.0
    button=.0
    _held=.0
    _wanted=Vector2.ZERO
    stick=Vector2.ZERO
    _stance=Vector3.ZERO
    site=""

func walk(p: Player,dt: float) -> void:
    var wish:=Vector3.ZERO
    var yaw:=_heading
    if not _pose_only:
        var at:=model.affine_inverse()*p.global_position
        var distance:=Vector3(at.x-clampf(at.x,-.054,.054),.0,at.z-clampf(at.z,-.1,.297))
        var d:=distance.length()
        if d>.018:
            var travel:=model.basis*(-distance/d)
            # Stop short of the panel so the leading foot can still land.
            var speed:=minf(d*9.,sqrt(12.6*d))
            wish=travel*minf(1.,speed/Player.WALK)
            yaw=lerp_angle(_heading,atan2(travel.x,travel.z),smoothstep(.19,.62,d))
    var old:=p.view_yaw
    # The controller already supports facing a point while sidestepping.
    # Limit the pivot as on a normal walking turn, even when arriving from
    # the counter behind the player. Never change the camera's yaw.
    p.view_yaw=p.yaw+clampf(angle_difference(p.yaw,yaw),-.54,.54)
    p.advance(dt,wish,false,true,false,false)
    p.view_yaw=old

func key(k: Key) -> void:
    if k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
        _wanted=Vector2(-1.,.0) if k in [KEY_LEFT,KEY_A] else Vector2.RIGHT if k in [KEY_RIGHT,KEY_D] else Vector2.UP if k in [KEY_UP,KEY_W] else Vector2.DOWN
        _held=.142
    if k in [KEY_SPACE,KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_Q]:
        _switch=1. if k==KEY_Q else .0
        _pulse=.217

func _controls(dt: float,axis: Vector2,held: bool) -> void:
    _held=maxf(.0,_held-dt)
    _pulse=maxf(.0,_pulse-dt)
    var target:=Vector2(axis.x,-axis.y)
    if _held>.0 and target.length_squared()<.09:
        target=_wanted
    stick=stick.move_toward(target.limit_length() if held else Vector2.ZERO,dt*11.)
    button=move_toward(button,_switch,dt*7.)
    press=move_toward(press,1. if held and _pulse>.075 else .0,dt*13.)

func step(p: Player,dt: float,axis: Vector2,held: bool,vinyl) -> void:
    if not is_instance_valid(actor) or p.avatar!=actor or p.state!="foot":
        clear()
        return
    _controls(dt,axis,held)
    mechanism.update(dt,held,stick*weight,button,press*weight,vinyl)
    # New samples from Human advance every physics tick. Preview callers
    # sometimes evaluate the same pose twice without advancing the clock.
    if actor.clock==_clock and not _base.is_empty():
        actor.matrices.assign(_base)
    _age+=dt
    var at:=model.affine_inverse()*p.global_position
    var facing:=absf(angle_difference(p.yaw,_heading))
    var planted:=absf(at.x)<.099 and at.z<.342 and at.z>-.171 and absf(at.y)<.085
    if _pose_only:
        planted=false
    var ready:=held and planted and facing<.45 and p.pace<.77
    if ready and _time<.01:
        _stance=Vector3(at.x,.0,at.z)
    if not held and _detach<=.0 and not _last.is_empty() and p.pace>.08:
        _detach=_time
        _counter_turn=.0
        _arc.resize(_last.size())
        _arc.fill(Quaternion.IDENTITY)
    elif held:
        _detach=.0
    var rate:=1./.427 if ready else 1./.37
    if _detach>.0:
        # A half-finished reach still needs time to stop and reverse.
        rate=sqrt(_detach)/.486
    _time=move_toward(_time,1. if ready else .0,dt*rate)
    weight=smoothstep(.0,1.,_time)
    if _time<=.0:
        if not held: clear()
        return
    _clock=actor.clock
    _base.assign(actor.matrices)
    if _detach>.0:
        _depart(p.yaw)
        _publish()
        return
    _relative=actor.global_transform.affine_inverse()*model
    _pose()
    if site in ARC:
        _arcade()
    elif site in DECK or site=="vinyl_browse":
        _records(vinyl)
    else:
        _cabinet()
    _last.assign(actor.matrices)
    _yaw=p.yaw
    _publish()

func _depart(yaw: float) -> void:
    # On a walking exit, continuing to aim a hand back at the fixed deck
    # would flip the elbow through the ribs as soon as the player turns.
    # Release from the exact last frame in parent space instead. The live
    # gait keeps running, so a change of direction is available immediately.
    var u:=1.-_time/_detach
    var back:=smoothstep(.0,1.,u)
    _counter_turn+=angle_difference(_counter_turn,_yaw-yaw)
    var planted:=Basis(Vector3.UP,_counter_turn)
    var turn:=clampf(_counter_turn,-1.52,1.52)*(1.-smoothstep(.358,1.,u))
    var swivel:=Basis(Vector3.UP,turn)
    var pose:=actor.matrices
    var hips:=_base[0].origin
    pose[0].origin=hips+planted*(_last[0].origin-hips)*(1.-back)
    pose[0].basis=swivel*_last[0].basis.slerp(_base[0].basis,back)
    for j in range(1,pose.size()):
        var parent:=actor._arm_parent[j]
        var start:=_last[parent].affine_inverse()*_last[j]
        var end:=_base[parent].affine_inverse()*_base[j]
        var arc:=(end.basis*start.basis.inverse()).orthonormalized().get_rotation_quaternion()
        if arc.dot(_arc[j])<.0: arc=-arc
        _arc[j]=arc
        var k:=back
        if j<actor.slots.LeftShoulder: k=smoothstep(.0,.75,u)
        elif j<actor.slots.LeftUpLeg: k=smoothstep(.0,.579,u)
        var spin:=end.basis if k>.999 else Basis(Quaternion.IDENTITY.slerpni(arc,k))*start.basis
        var rest:=start.origin.lerp(end.origin,k)
        var sample:=pose[parent]*Transform3D(spin,rest)
        if j==actor.slots.LeftArm or j==actor.slots.RightArm:
            sample.basis=Basis(Vector3.RIGHT,-.16*sin(k*PI)*_detach)*sample.basis
        pose[j]=sample

func _publish() -> void:
    for j in actor.matrices.size():
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,actor.matrices[j]*actor.model.inverse[j])

func _pose() -> void:
    var vinyl:=site.begins_with("vinyl_")
    var stance:=smoothstep(.0,.84,_time)
    var long_step:=smoothstep(.03,.31,_stance.z)
    var advance:=_stance.z+(.131 if site in PIN else .091 if vinyl else .038)
    var shorter:=1.-smoothstep(.465,.53,left._reach)
    if site=="vinyl_browse" or site in PIN:
        advance+=(.083 if site in PIN else .047)*shorter
    var split:=Vector3(_stance.x,.0,advance)
    var pelvis:=Vector3(split.x*.85,-.016,split.z*(.96-.19*long_step))*stance
    var pose:=actor.matrices
    var sole: Array[Vector3]=[]
    for i in 2:
        var foot: int=_feet[i][2]
        var start: int=_feet[i][0]
        var knee: int=_feet[i][1]
        var u:=smoothstep(.009,.645,_time) if i==0 else smoothstep(.49,.99,_time)
        var step:=split*Vector3(1.,1.,1.02 if i==0 else .44*long_step)
        step.x+=.028 if i==0 else -.028
        var landing:=step*u
        landing.y=.063*sin(u*PI)*smoothstep(.014,.24,step.length())
        sole.append(pose[foot].origin+landing)
        # Keep the trailing heel down. Lower the pelvis just far enough
        # to leave a slight bend in each knee, conserving both leg lengths.
        var thigh:=pose[start].origin
        var reach:=thigh.distance_to(pose[knee].origin)+pose[knee].origin.distance_to(pose[foot].origin)-.004*stance
        var delta:=thigh+pelvis-sole[i]
        var down:=sqrt(maxf(.01,reach*reach-delta.x*delta.x-delta.z*delta.z))
        pelvis.y-=maxf(.0,delta.y-down)
    pose[0].origin+=pelvis
    for i in 2:
        var leg: Array=_feet[i]
        var k: int=leg[0]
        var a:=pose[k].origin
        var pole:=(pose[k+1].origin-a).slide(a.direction_to(pose[k+2].origin)).normalized()
        for j in range(k,k+3):
            pose[j].origin+=pelvis
        actor._chain(leg,sole[i],pole.lerp(Vector3(.055 if i==0 else -.055,.0,1.),stance))
        pose[k+2].basis=_base[k+2].basis
        pose[k+3].origin=_base[k+3].origin+pose[k+2].origin-_base[k+2].origin
    var bend:=.32 if vinyl else .211
    if site=="vinyl_browse": bend+=.048*shorter
    if site in PIN: bend=.611+.031*shorter
    elif site=="salon_orakel": bend=.419
    bend+=.135*long_step+.008*sin(_age*3.1)
    var lean:=Basis(Vector3.RIGHT,bend*weight)*Basis(Vector3.UP,(-stick.x*.034+.013*sin(_age*1.711))*weight)
    var hips:=pose[0].origin
    for j in range(1,int(actor.slots.LeftUpLeg)):
        pose[j]=Transform3D(lean*pose[j].basis,hips+lean*(pose[j].origin+pelvis-hips))
    var gaze:=.54 if vinyl or site in PIN else .094
    var nod:=Basis(Vector3.RIGHT,(gaze-bend)*weight)
    pose[4].basis=nod*pose[4].basis
    pose[5]=Transform3D(nod*pose[5].basis,pose[4].origin+nod*(pose[5].origin-pose[4].origin))

func _reach(arm: Arm,point: Vector3,direction: Vector3,inward: Vector3,curl: float,pad:=-1) -> void:
    var amount:=smoothstep(.078 if arm==left else .176,.92 if arm==left else 1.,_time)
    arm.grasp(actor,_relative*point,_relative.basis*direction,_relative.basis*inward,amount,curl,pad)

func _arcade() -> void:
    var grip:=Vector3(-.222,1.211,-.548)+Vector3(stick.x,.0,stick.y)*.021
    _reach(left,grip,Vector3(.34,-.14,-1.),Vector3(1.,-.64,.14),.57)
    var tap:=Vector3(.077+.077*button,1.09-.026*press,-.599-.014*button)
    _reach(right,tap,Vector3(-.21,-.19-.128*press,-1.),Vector3.DOWN,.039,6)

func _cabinet() -> void:
    if site=="salon_orakel":
        _reach(right,Vector3(.044,1.018-.016*press,-.552),Vector3(-.33,-.43,-1.),Vector3.DOWN,.52)
        return
    for side in [-1,1]:
        var force:=maxf(.0,side*stick.x)
        var button_centre:=Vector3(side*(.418-.006*force),.843,-.676)
        _reach(left if side<0 else right,button_centre,Vector3(side*.17,-.58,-1.),Vector3(-side,-.29,.0),.176,6)

func _records(store) -> void:
    if not store.booth: return
    if site=="vinyl_browse":
        var face: Basis=store.booth.held().basis
        for side in [-1,1]:
            var hand:=left if side<0 else right
            var grip: Vector3=store.booth.edge(side)
            _reach(hand,grip,face*Vector3(-.22*side,-.26,-1.),face*Vector3(-side,-.27,.0),.574)
            var thumb: Vector3=store.booth.edge(side,true)
            hand.pinch(actor,_relative*thumb,smoothstep(.54,1.,_time))
            var sleeve: Transform3D=store.booth.held()
            hand.wrap(actor,_relative*sleeve,smoothstep(.52,.98,_time))
    else:
        var scratch: float=store.booth.stroke
        var tap: float=store.booth.touch
        var disc:=Vector3(-.042,1.218,-.802)
        var arc:=Vector3(-.067,.0,.108).rotated(Vector3.UP,-.615*scratch)
        arc.y+=.018*(1.-smoothstep(.0,.36,absf(scratch)))
        _reach(left,disc+arc,Vector3(.34,-.16,-1.),Vector3.DOWN,.016,6)
        var pitch: float=store.booth.slider
        _reach(right,Vector3(.183,1.215-.012*tap,-.725+pitch),Vector3(-.081,-.213,-1.),Vector3.DOWN,.043,6)
