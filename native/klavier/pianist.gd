extends RefCounted
## Adapt the two existing performers to the bench. Work in the actor's local
## space after sampling the physical sit, then upload the corrected bones.
const Hand=preload("res://klavier/hand.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
const Player=preload("res://play/player.gd")
const Board=preload("res://klavier/instrument.gd")
const LOWER:=1.064
var left: Hand
var right: Hand
var source:=Vector3.ZERO
var root:=Vector3.ZERO
var facing:=.0
var seated:=false
var leaving:=false
var travel:=.0
var elapsed:=.0
var blend:=.0
var _path:=Curve3D.new()
var _origin:=Vector3.ZERO
var _registration:=.0
var _actor_offset:=Vector3.ZERO
var _knees:=.0
var _balance:=.0
var _breath:=.0
var _focus:=.0
var _last:=Vector3.ZERO
var _smile:=.0
var _old_look:=Vector2.ZERO

func start(p: Player,anchor: Vector3) -> void:
    var h:=p.avatar
    _origin=anchor
    source=p.global_position
    facing=p.yaw
    _actor_offset=h.position
    _smile=h.smile
    _old_look=Vector2(h.look_yaw,h.look_pitch)
    _last=source-anchor
    root=_last
    _path.clear_points()
    _path.bake_interval=.021
    _path.add_point(root)
    var s: float=1. if root.x>.0 else -1.
    # Take the small step round the end of the bench before lowering.
    if root.z<-.76:
        var side:=Vector3(s*.619,.0,-.886)
        if absf(root.x)<.54 or root.z< -1.05:
            _path.add_point(side,Vector3(-s*.103,0,-.146),Vector3(s*.094,0,.137))
    if root.z<-.52 or absf(root.x)>.52:
        _path.add_point(Vector3(s*.528,.0,-.329),Vector3(.158*s,0,-.10),Vector3(-.174*s,0,.058))
    _path.add_point(Vector3(0.,0.,-.313))
    travel=clampf(_path.get_baked_length()/1.72,.298,1.547)
    elapsed=.0
    seated=false
    leaving=false
    _balance=.0
    _focus=.0
    _breath=.0
    _registration=.0
    blend=.0
    p.collider.disabled=true
    p.velocity=Vector3.ZERO
    p.state="klavier"
    p.state_time=.0
    p.pace=.0
    p.social_lock=.0
    h.lean=.0
    h.lock_pose=false
    if h.hold: h.hold.reset()
    if h.stand: h.stand.clear()
    Shoes.prepare(h)
    # Use this scan's open neutral hand, independent of the incoming gait.
    var saved:=h.matrices.duplicate()
    var stand: Dictionary=h.model.clips.stand
    for i in h.matrices.size():
        var q: Vector4=stand.q[i]
        h.matrices[i]=Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),stand.p[i])
    left=Hand.new(h,false)
    right=Hand.new(h,true)
    left.prepare()
    right.prepare()
    h.matrices.assign(saved)

func restore(p: Player) -> void:
    var h:=p.avatar
    h.position=_actor_offset
    h.lock_pose=false
    h.smile=_smile
    h.look_yaw=_old_look.x
    h.look_pitch=_old_look.y
    h.lean=.0
    # A reset may also follow warp(). Never drag a teleported player back.
    if p.state=="klavier":
        p.global_position=source
        p.state="foot"
        p.yaw=facing
        p.velocity=Vector3.ZERO
        p.pace=.0
        p.collider.disabled=false
        p.state_time=.0
        h.rotation.y=facing
        h.play("stand",.148)
        h.advance(.001)
        p.reset_physics_interpolation()
    seated=false

func _feet(h,weight: float,pedal: float) -> void:
    if weight<.001 or not h.hold: return
    var pose: Array[Transform3D]=h.matrices
    var relative: Vector3=h.global_position-_origin
    for side in 2:
        var first: int=h.slots.LeftUpLeg if side==0 else h.slots.RightUpLeg
        var toe: Vector3=h.hold.toe_at(pose,side)
        var heel: Vector3=h.hold.heel_at(pose,side)
        var ankle:=pose[first+2].origin
        var aim:=Vector3(-.057,.072-.012*pedal,.063) if side else Vector3(.149,.003,-.087)
        var lift: float=asin(clampf((aim.y-.006)/heel.distance_to(toe),-.5,.5))
        var wish:=Vector3(.134 if side==0 else .094,sin(lift),cos(lift)).normalized()
        var change:=Quaternion(heel.direction_to(toe),wish)
        var turn:=Basis(Quaternion.IDENTITY.slerp(change,weight))
        var shift:=aim-relative-(ankle+turn*(toe-ankle))
        var goal:=ankle+shift*weight
        var orig:=pose[first+2]
        var orig_toe:=pose[first+3]
        var pole:=Vector3(.13 if side==0 else -.061,.19,1.)
        var prior: Vector3=pose[first+1].origin-pose[first].origin
        var axis:=pose[first].origin.direction_to(ankle)
        var bend:=prior.slide(axis).normalized().lerp(pole,weight)
        h._chain([first,first+1,first+2,[]],goal,bend)
        var foot:=pose[first+2].origin
        pose[first+2].basis=turn*orig.basis
        pose[first+3]=Transform3D(turn*orig_toe.basis,foot+turn*(orig_toe.origin-ankle))

func _music(h,board: Board,pressed: Dictionary,dt: float,anticipate: int,upcoming: int) -> void:
    var bass: Array=[]
    var melody: Array=[]
    var ordered:=pressed.keys()
    ordered.sort()
    for note in ordered:
        if note<60: bass.append(note)
        else: melody.append(note)
    while bass.size()>5: bass.pop_front()
    while melody.size()>5: melody.pop_front()
    # Long held bass notes can exceed a hand span. Let them ring as the
    # hand walks to the new chord, just as on pedal.
    while bass.size()>1 and bass.back()-bass.front()>12: bass.pop_front()
    while melody.size()>1 and melody.back()-melody.front()>12: melody.pop_front()
    left.plan(bass,dt,upcoming)
    right.plan(melody,dt,anticipate)
    var clearance:=.102-(left.wrist.x-right.wrist.x)
    if clearance>.0:
        if bass.is_empty(): left.wrist.x+=clearance
        elif melody.is_empty(): right.wrist.x-=clearance
        else:
            left.wrist.x+=clearance*.5
            right.wrist.x-=clearance*.5
    var centre: float=(left.wrist.x+right.wrist.x)*.5
    _focus=lerpf(_focus,right.wrist.x if not melody.is_empty() else centre,1.-exp(-dt*5.7))
    var shift:=centre
    if bass.is_empty() and not melody.is_empty(): shift=lerpf(centre,right.wrist.x,.52*smoothstep(.262,.56,absf(right.wrist.x)))
    if melody.is_empty() and not bass.is_empty(): shift=lerpf(centre,left.wrist.x,.52*smoothstep(.262,.56,absf(left.wrist.x)))
    _balance=lerpf(_balance,shift,1.-exp(-dt*7.9))
    _breath=lerpf(_breath,1. if not ordered.is_empty() else .0,1.-exp(-dt*4.))
    var pose: Array[Transform3D]=h.matrices
    var pivot:=pose[0].origin
    var tilt: float=(.269 if h.person_id=="kaan" else .19)+.029*sin(h.clock*1.694)+_breath*.033
    var sweep: float=clampf(-_balance*1.01,-.44,.44)-.017*cos(h.clock*1.928)
    var roll:=Basis.from_euler(Vector3(tilt,.25*_balance,sweep)*blend)
    for i in range(1,h.slots.LeftUpLeg):
        pose[i]=Transform3D(roll*pose[i].basis,pivot+roll*(pose[i].origin-pivot))
    # The source sit looks around the street. Replace that gaze (including
    # large captured neck rolls) with one directed along the playing hand.
    var glance:=Vector3(.504+.041*sin(h.clock*1.52),clampf(_focus*1.47,-.66,.66),
        .034*sin(h.clock*.925)-_balance*.23)
    var head:=Basis.from_euler(glance)
    var neck:=Basis.from_euler(glance*.67)
    var reference: PackedVector3Array=h.model.clips.stand.p
    pose[4].basis=pose[4].basis.slerp(neck*h.model.inverse[4].basis.inverse().orthonormalized(),blend)
    pose[5].basis=pose[5].basis.slerp(head*h.model.inverse[5].basis.inverse().orthonormalized(),blend)
    var height:=reference[5].distance_to(reference[4])
    var axis: Vector3=pose[4].origin.direction_to(pose[5].origin)
    var neutral: Vector3=neck*reference[4].direction_to(reference[5])
    pose[5].origin=pose[4].origin+axis.lerp(neutral,blend).normalized()*height
    var from: Vector3=h.global_position-_origin
    left.place(h,from,blend,board.depth)
    right.place(h,from,blend,board.depth)

func tick(p: Player,dt: float,board: Board,pressed: Dictionary,anticipate: int,upcoming:=-1) -> bool:
    elapsed=clampf(elapsed+dt*(-1. if leaving else 1.),.0,travel+LOWER)
    seated=elapsed>=travel+LOWER-.00001
    var h:=p.avatar
    var progress:=clampf(elapsed/travel,.0,1.)
    var t:=clampf((elapsed-travel)/LOWER,.0,1.)
    var crouch:=smoothstep(.064,.906,t)
    var length:=_path.get_baked_length()
    var here:=_path.sample_baked(length*progress,true)
    root=here.lerp(Vector3(0.,.0,-.552),crouch)
    p.global_position=_origin+root
    var delta:=(root-_last)/maxf(.001,dt)
    _last=root
    var dir:=_path.sample_baked(minf(length,length*progress+.125))-_path.sample_baked(maxf(.0,length*progress-.117))
    var turn:=atan2(dir.x,dir.z)
    # Retrace the sidestep on exit. Turning through 180 degrees in the
    # knee space would sweep the player's arms through the music desk.
    var yaw:=lerp_angle(facing,turn,smoothstep(.07,.41,progress))
    yaw=lerp_angle(yaw,.0,smoothstep(.61,1.,progress))
    if t>.0: yaw=.0
    p.turn_to(yaw,dt,10.3)
    p.yaw=lerp_angle(p.yaw,.0,smoothstep(.0,.286,t))
    if leaving:
        var towards:=lerp_angle(facing,.0,smoothstep(.0,.92,progress))
        p.yaw=lerp_angle(towards,p.yaw,smoothstep(.0,.79,progress))
    h.rotation.y=p.yaw
    p.state_time+=dt
    h.lean=.0
    blend=smoothstep(.408,.952,t)
    h.look_pitch=lerpf(.119,.244+.039*sin(h.clock*1.286)-_breath*.024,blend)
    h.look_yaw=clampf(_focus,-.56,.56)*blend
    h.smile=_smile+.217*blend*_breath
    h.lock_pose=false
    if seated:
        h.play("sit",.238,.759)
    elif t>.0:
        h.play("sit_down",.16)
        h.lock_pose=true
        h.elapsed=t*.707*h.duration()
    else:
        h.play("stroll",.169,clampf(delta.length()*.768,.58,1.49)*(-1. if leaving else 1.))
    h.position=_actor_offset
    var local:=Basis(Vector3.UP,-p.yaw)*delta
    if h.body_motion:
        h.body_motion.prepare(dt,local,.0,local,false,false)
    h.locomotion(dt,local,.0,local,false)
    h.advance(dt)
    var hip:=h.matrices[0].origin
    # The captured sitting motion has its own forward step. Discard only
    # that displacement, retaining the sideways weight shift and breathing.
    var amount:=smoothstep(.0,.195,t)
    var support:=.493+(.134 if p.subject=="kaan" else .119)
    _registration=move_toward(_registration,1. if t>.0 else .0,dt*3.71)
    if _registration>.0:
        var sway:=clampf(hip.z,-.045,.045)*(1.-_registration)
        h.position-=h.basis.z*(hip.z-sway)
    h.position.y+=maxf(.0,support-hip.y)*amount
    h.position.y+=minf(.0,support-hip.y)*smoothstep(.864,1.,t)
    _knees=smoothstep(.18,.88,t)
    if t>.0:
        Shoes.ground(h,_origin.y-h.global_position.y,amount*(1.-_knees))
        _feet(h,_knees,board.pedal)
    if blend>.0: _music(h,board,pressed,dt,anticipate,upcoming)
    if t>.0:
        for i in h.matrices.size():
            RenderingServer.skeleton_bone_set_transform(h.skeleton,i,h.matrices[i]*h.model.inverse[i])
    return leaving and elapsed<=.00001
