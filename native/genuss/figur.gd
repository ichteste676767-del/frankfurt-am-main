extends RefCounted
## The actual player rig, clothing, hair and facial scan stay on screen.
## Everything below runs after sampling locomotion and before presentation.
const SetPiece=preload("res://genuss/gedeck.gd")
const Hand=preload("res://genuss/griff.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
const Player=preload("res://play/player.gd")
const ORIGIN=preload("res://wohnung/wohnung.gd").ORIGIN
const SEAT:=Vector3(8.35,0.,6.588)
const STAND:=Vector3(8.947,0.,-2.554)
const LOWER:=1.052
const LOWER_LIP:={"kaan":Vector3(.00138,-.07325,.01770),"jessi":Vector3(-.00092,-.07371,.00976)}
var right:Hand
var left:Hand
var lips:=Vector3.ZERO
var eyes:=Vector3.ZERO
var reached:=false
var leaving:=false
var source:=Vector3.ZERO
var facing:=.0
var gait:=.0
var time:=.0
var total:=.0
var blend:=.0
var lift:=.0
var tip:=.0
var grasp:=.0
var contact:=.0
var salute:=.0
var carried:=false
var _reach:=.0
var _rest:=.0
var pressing:=.0
var pouring:=.0
var _hot:=false
var _route:=Curve3D.new()
var _last:=Vector3.ZERO
var _saved:Dictionary
var _clock:=.0
var _head:=Vector3.ZERO
var _origin:=Vector3.ZERO
var _orientation:=Basis.IDENTITY
var _yaw:=.0
var _lean:=.0
var _pleased:=.0

func start(p:Player,coffee:bool) -> void:
    var h:=p.avatar
    _hot=coffee
    source=p.global_position
    facing=p.yaw
    _saved={"offset":h.position,"pitch":h.look_pitch,"yaw":h.look_yaw,"smile":h.smile,
        "attention":h.attention,"street":h.street_attention,"speak":h.speak,"lean":h.lean,
        "collider":p.collider.disabled,"view":p.view_yaw}
    _route.clear_points()
    _route.bake_interval=.018
    var here:=source-ORIGIN
    _last=here
    _route.add_point(here)
    if coffee:
        _route.add_point(STAND)
        _yaw=PI
    else:
        # Come around the chair back from the free centre aisle. For a
        # west-side approach use the other end of the same seat.
        var side:=-1. if here.x<SEAT.x else 1.
        var gap:=SEAT.x+side*.476
        if here.x>9.64 or absf(here.x-SEAT.x)<.342:
            _route.add_point(Vector3(gap,.0,5.914),Vector3(-.109*side,0.,-.07),Vector3(.0,0.,.12))
        _route.add_point(Vector3(gap,0.,6.547),Vector3(.018*side,.0,-.126),Vector3(-.057*side,0.,.039))
        _route.add_point(SEAT+Vector3(.317*side,.0,.088))
        _yaw=.0
    gait=clampf(_route.get_baked_length()/1.48,.326,2.1)
    total=gait+(.199 if _hot else LOWER)
    p.collider.disabled=true
    p.state="genuss"
    p.state_time=.0
    p.velocity=Vector3.ZERO
    p.pace=.0
    p.social_lock=.0
    h.attention=Vector3.INF
    h.street_attention=Vector3.INF
    h.speak=.0
    h.lock_pose=false
    h.lean=.0
    if h.hold: h.hold.reset()
    if h.stand: h.stand.clear()
    Shoes.prepare(h)
    # Calibrate once from the rest take, even if E arrived mid-stride.
    var original:=h.matrices.duplicate()
    var stand:Dictionary=h.model.clips.stand
    for i in h.matrices.size():
        var q:Vector4=stand.q[i]
        h.matrices[i]=Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),stand.p[i])
    left=Hand.new(h,false)
    right=Hand.new(h,true)
    h.matrices.assign(original)
    time=.0
    _clock=.0
    _lean=.0
    _pleased=.0
    carried=false
    _rest=.0
    _head=Vector3.ZERO
    reached=false
    leaving=false
    blend=.0
    _motion("",.0)

func restore(p:Player) -> void:
    var h:=p.avatar
    h.position=_saved.offset
    h.look_pitch=_saved.pitch
    h.look_yaw=_saved.yaw
    h.smile=_saved.smile
    h.attention=_saved.attention
    h.street_attention=_saved.street
    h.speak=_saved.speak
    h.lean=_saved.lean
    h.lock_pose=false
    if p.state=="genuss":
        p.state="foot"
        p.global_position=source
        p.velocity=Vector3.ZERO
        p.collider.disabled=_saved.collider
        p.yaw=facing
        p.state_time=.0
        p.view_yaw=_saved.view
        h.rotation.y=facing
        h.play("stand",.125)
        h.advance(.001,true)
        p.reset_physics_interpolation()
    reached=false

func _motion(action:String,t:float) -> void:
    var drinking:=action=="sip"
    var toasting:=action=="toast"
    var use:=drinking or toasting
    lift=smoothstep(.53,1.365,t)*(1.-smoothstep(1.954,2.788,t)) if use else .0
    grasp=smoothstep(.332,.523,t)*(1.-smoothstep(2.789,3.012,t)) if use else .0
    tip=smoothstep(1.049,1.487,t)*(1.-smoothstep(1.895,2.253,t)) if drinking else .0
    contact=smoothstep(1.245,1.403,t)*(1.-smoothstep(1.888,2.061,t)) if drinking else .0
    salute=lift if toasting else .0
    var pickup:=action in ["pick","put"]
    var pick_time:=minf(1.09,t) if action=="pick" else maxf(.0,1.09-t)
    var cradle:=.62 if _hot else .483
    _reach=smoothstep(.0,.511,t)*(1.-smoothstep(2.801,3.252,t)) if use else .0
    if pickup:
        _reach=smoothstep(.0,.511,pick_time)
        grasp=smoothstep(.332,.523,pick_time)
        lift=cradle*smoothstep(.53,1.09,pick_time)
    elif carried:
        _reach=1.
        grasp=1.
        var raise:=smoothstep(.909,1.365,t)*(1.-smoothstep(1.954,2.411,t)) if use else .0
        lift=lerpf(cradle,1.,raise)
        salute=raise if toasting else .0
    pressing=smoothstep(.0,.44,t)*(1.-smoothstep(.59,1.056,t)) if action=="brew" else .0
    pouring=smoothstep(.499,1.11,t)*(1.-smoothstep(2.148,2.692,t)) if action=="pour" else .0

func _stance(p:Player,dt:float) -> float:
    var h:=p.avatar
    var progress:=clampf(time/gait,.0,1.)
    var distance:=_route.get_baked_length()
    var pos:=_route.sample_baked(progress*distance,true)
    var t:=clampf((time-gait)/LOWER,.0,1.)
    var sit:=.0 if _hot else smoothstep(.042,.917,t)
    if not _hot:
        pos=pos.lerp(SEAT,sit)
    p.global_position=ORIGIN+pos
    var walk:=(pos-_last)/maxf(dt,.001)
    _last=pos
    var heading:=atan2(walk.x,walk.z) if walk.length_squared()>.015 else p.yaw
    var towards:=lerp_angle(facing,heading,smoothstep(.0,.32,progress))
    p.turn_to(lerp_angle(towards,_yaw,smoothstep(.524,.996,progress)),dt,7.15)
    p.yaw=lerp_angle(p.yaw,_yaw,smoothstep(.93,1.,progress))
    h.rotation.y=p.yaw
    p.state_time+=dt
    h.lock_pose=false
    if reached:
        h.play("stand" if _hot else "sit",.236,.822)
    elif t>.0 and not _hot:
        h.play("sit_down",.159)
        h.lock_pose=true
        h.elapsed=t*.707*h.duration()
    elif progress<.96 and distance>.16:
        h.play("stroll",.169,clampf(walk.length()*.75,.53,1.49))
    else:
        h.play("stand",.221)
    var v:=Basis(Vector3.UP,-p.yaw)*walk
    if h.body_motion:
        h.body_motion.prepare(dt,v,.0,v,false,false)
    h.locomotion(dt,v,.0,v,false)
    h.position=_saved.offset
    h.advance(dt,true)
    blend=smoothstep(.44,.967,progress) if _hot else smoothstep(.41,.961,t)
    if not _hot:
        var lock:=smoothstep(.0,.342,t)
        var hips:=h.matrices[0].origin
        var support:=.507+(.134 if p.subject=="kaan" else .118)
        # Register root travel from the very first stride. The sit take
        # begins nearly half a metre back from the origin of the stand take.
        var standing_z:float=h.model.clips.stand.p[0].z
        var slide:=standing_z*(1.-lock)-hips.z
        h.position+=h.basis.z*slide*smoothstep(.0,.33,progress)
        h.position.y+=maxf(.0,support-hips.y)*lock+minf(.0,support-hips.y)*smoothstep(.849,1.,t)
        h.position.x-=hips.x*.81*blend
    if time>.0:
        Shoes.ground(h,ORIGIN.y-h.global_position.y,minf(1.,time*6.))
    _origin=h.global_position-ORIGIN
    _orientation=h.global_basis
    return sit

func _body(p:Player,dt:float,action:String,t:float) -> void:
    var h:=p.avatar
    var pose:=h.matrices
    var bend:=_reach
    var filling:=smoothstep(.0,.49,t)*(1.-smoothstep(2.7,3.11,t)) if action=="pour" else .0
    var reaching:=bend*(1.-lift)
    var tilting:=tip*(1.-salute)
    var lean:=(.045 if _hot else .18)+(.307 if _hot else .197)*reaching+.187*filling+.135*pressing
    lean+=.016*sin(_clock*1.72)-tilting*.112
    var pan:=.145*filling-.115*reaching+.07*sin(_clock*.873)
    var roll:=-.045*pressing-.064*reaching+.059*filling
    # While the cup rests in the hand, let the shoulders settle towards
    # the light. The live scan keeps breathing and looking across the view.
    var linger:=1. if carried and action=="" else .0
    _rest=lerpf(_rest,linger,1.-exp(-dt*4.85))
    lean-=.137*_rest
    pan-=.26*_rest
    _lean=lerpf(_lean,lean,1.-exp(-dt*13.))
    # Move the shoulders with the lift, but let the neck counter the back
    # angle. The scan's torso and the chain lengths are preserved.
    var turn:=Basis.from_euler(Vector3(_lean,pan,roll)*blend)
    var pivot:=pose[0].origin
    for i in range(1,h.slots.LeftUpLeg):
        pose[i]=Transform3D(turn*pose[i].basis,pivot+turn*(pose[i].origin-pivot))
    var glance:=.12+.071*sin(_clock*.921)
    var tilt:=(.238 if _hot else .072)+.037*sin(_clock*1.12)
    var watch:=(.47 if _hot else .39)*maxf(reaching,filling)
    if action=="brew": watch=.288
    var gaze:=Vector3(lerpf(tilt+watch,-.232,tilting)-.113*salute,
        lerpf(glance,-.293,maxf(reaching,pressing))-.17*filling-.264*salute,
        .032*sin(1.39*_clock)+.041*salute)
    gaze=gaze.lerp(Vector3(-.059+.052*sin(_clock*1.01),-.56+.175*sin(_clock*.73),.028),_rest)
    _head=_head.lerp(gaze,1.-exp(-dt*11.))
    for j in [4,5]:
        var aim:=Basis.from_euler(_head*(.65 if j==4 else 1.))
        var previous:Basis=(pose[j].basis*h.model.inverse[j].basis).orthonormalized()
        var adjust:=Basis.IDENTITY.slerp(aim*previous.transposed(),blend)
        pose[j].basis=adjust*pose[j].basis
        if j==4:
            pose[5].origin=pose[4].origin+adjust*(pose[5].origin-pose[4].origin)
    # The centre of the bottom lip was sampled at the seam of the oral
    # cavity on each mesh. Include the small forward roll as lips close.
    var lower:Vector3=LOWER_LIP.get(p.subject,LOWER_LIP.kaan)
    var skull:=pose[5].basis*h.model.inverse[5].basis
    eyes=_origin+_orientation*(pose[5]*h.model.eye_center)
    lips=eyes+_orientation*skull*(lower+Vector3(0.,-.001,.005))
    if not h.parts.has("face") or blend<.001: return
    var face:MeshInstance3D=h.parts.face
    var close:=contact*(.71+.28*sin(smoothstep(1.33,1.83,t)*PI))
    if close>.0:
        face.set_blend_shape_value(0,maxf(face.get_blend_shape_value(0),close))
        face.set_blend_shape_value(2,maxf(face.get_blend_shape_value(2),.18*contact))
        face.set_blend_shape_value(6,.27*contact)
        face.set_blend_shape_value(7,.33*contact)
    var rotation:=skull.orthonormalized().get_rotation_quaternion()
    face.set_instance_shader_parameter("head_frame",Vector4(rotation.x,rotation.y,rotation.z,rotation.w))

func _cup_pose(set_piece:SetPiece,level:float) -> Transform3D:
    var start:=set_piece.base
    if lift<=.00001: return start
    var full:=clampf(level,.0,1.)
    var angle:=atan2((1.-full)*(.0542 if _hot else .123),.0347 if _hot else .038)
    var tilt:=Basis(Vector3.RIGHT,-tip*(angle+.068))
    var to:=start.basis*tilt
    var target:=lips-to*set_piece.edge
    if salute>.0:
        var cheers:=eyes+start.basis*Vector3(-.151,-.114+.045*sin(_clock*3.1),.341)
        target=target.lerp(cheers,smoothstep(.0,.93,salute))
        to=start.basis*Basis(Vector3.RIGHT,.063*salute)
    var goal:=start.origin.lerp(target,lift)
    var arc:=sin(lift*PI)
    if _hot:
        # Draw clear of both the portafilter and the spout before lifting.
        var draw:=smoothstep(.0,.391,lift)
        var carry:=smoothstep(.236,1.,lift)
        var near:=start.origin+start.basis*Vector3(-.019,.008,-.25)
        goal=start.origin.lerp(near,draw).lerp(target,carry)
        goal.y+=.051*sin(PI*carry)
    else:
        goal.y+=.119*arc
    goal+=start.basis*Vector3(-.047*arc,.0,-.032*arc)
    return Transform3D(to,goal)

func _pitcher_pose(t:float) -> Transform3D:
    var tilt:=smoothstep(.812,1.248,t)*(1.-smoothstep(2.013,2.369,t))
    var angle:=tilt*(1.281+.047*sin(4.3*t))
    var axis:=Basis(Vector3.BACK,angle)
    var tip_goal:=SetPiece.GLASS+Vector3(.034,.204+.013*sin(4.7*t),.008)
    var out:=SetPiece.JUG.lerp(tip_goal-axis*SetPiece.SPOUT,pouring)
    out.y+=.087*sin(pouring*PI)
    return Transform3D(axis,out)

func _hands(p:Player,set_piece:SetPiece,action:String,t:float,level:float) -> void:
    var h:=p.avatar
    var inv:=Transform3D(_orientation,_origin).affine_inverse()
    var pose:=_cup_pose(set_piece,level)
    set_piece.vessel.transform=pose
    var reach:=_reach
    if not _hot:
        var pitcher:=_pitcher_pose(t) if action=="pour" else Transform3D(Basis.IDENTITY,SetPiece.JUG)
        set_piece.jug.transform=pitcher
        var wrap:=smoothstep(.25,.493,t)*(1.-smoothstep(2.695,2.966,t))
        var weight:=smoothstep(.0,.49,t)*(1.-smoothstep(2.701,3.133,t))
        left.pitcher(h,inv*pitcher,weight if action=="pour" else .0,wrap if action=="pour" else .0,
            inv*Vector3(8.544,.869,6.998),blend)
        right.glass(h,inv*pose,false,reach,grasp,inv*Vector3(8.173,.862,6.989),blend)
    elif pressing>.0:
        right.button(h,inv*SetPiece.SWITCH,pressing)
    elif reach>.0:
        right.glass(h,inv*pose,true,reach,grasp)

func step(p:Player,set_piece:SetPiece,dt:float,action:String,t:float,level:float) -> bool:
    time=clampf(time+dt*(-1.42 if leaving else 1.),.0,total)
    _clock+=dt
    reached=time>=total-.00001
    _motion(action,t)
    var h:=p.avatar
    var happy:=.39*salute
    if action=="sip" and t>1.61: happy=.41
    _pleased=lerpf(_pleased,happy,1.-exp(-dt*(6.1 if happy>.0 else 1.34)))
    h.smile=lerpf(_saved.smile,.067+_pleased,blend)
    h.look_pitch=.109
    h.look_yaw=.0
    _stance(p,dt)
    _body(p,dt,action,t)
    _hands(p,set_piece,action,t,level)
    for i in h.matrices.size():
        RenderingServer.skeleton_bone_set_transform(h.skeleton,i,h.matrices[i]*h.model.inverse[i])
    return leaving and time<=.00001
