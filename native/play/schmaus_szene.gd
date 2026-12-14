extends Node3D
## Shop-local +Z runs from the counter towards the customer. Only the
## skinned avatar is placed at the counter. Its physics capsule stays put.
const Setting=preload("res://play/schmaus_gedeck.gd")
const Pose=preload("res://play/atelier_pose.gd")
const Palm=preload("res://play/schmaus_hand.gd")
const Band=preload("res://play/schmaus_band.gd")
const Human=preload("res://humans/human.gd")
const Camera=preload("res://play/camera.gd")
# Measured free marble between cash register, pastry photo, scale and glass.
const OFFSETS:={
    "grill":Vector3(.058,.9595,-.625),
    "obst":Vector3(-.111,.9925,-.620),
    "cafe":Vector3(-.155,1.041,-.714)}
const CONTACT:=1.29
const LENGTH:=2.88
var setting: Setting
var body: Human
var taken:=false
var wide:=false
var end_error:=.0
var bend_degrees:=.0
var mouth_error:=.0
var _right: Palm
var _left: Palm
var _band: Band
var _pose:=Pose.new()
var _camera: Camera
var _prior:=Transform3D.IDENTITY
var _prior_mask:=0
var _prior_fov:=.0
var _prior_mode:=0
var _prior_attributes: CameraAttributes
var _prior_speak:=.0
var _lens: CameraAttributesPractical
var _azimuth:=.64
var _zoom:=.35
var _open:=.0
var _look:=.0
var _intro:=1.
var _ready_stick:=false
var _first:=true
var _motion:=.0
var _server:=Vector3.ZERO

func take(a) -> void:
    var game=a.game
    var customer: Dictionary=a.venue.spots[a.shop+"_customer"]
    var offset: Vector3=OFFSETS[a.shop]
    var facing:=Basis(Vector3.UP,customer.yaw+PI)
    global_transform=Transform3D(facing,customer.point+facing*offset)
    _server=Vector3(-offset.x,1.54-offset.y,-1.23)
    _pose.stage=global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(-.088,-offset.y,.424))
    _pose.take(game.player)
    body=_pose.actor
    _prior_speak=body.speak
    _right=Palm.new(body,true)
    _left=Palm.new(body,false)
    if DisplayServer.get_name()!="headless":
        _band=Band.new()
        add_child(_band)
        _band.hide()
    _camera=game.camera
    _prior=_camera.global_transform
    _prior_fov=_camera.fov
    _prior_mask=_camera.cull_mask
    _prior_mode=_camera.mode
    _prior_attributes=_camera.attributes
    _camera.mode=0
    _camera.set_cull_mask_value(11,true)
    _camera.set_cull_mask_value(12,true)
    _camera.set_cull_mask_value(16,true)
    _motion=clampf(_camera.movement_amount,.0,1.)
    _intro=_motion
    if game.quality>0 and _motion>.0:
        _lens=CameraAttributesPractical.new()
        _lens.dof_blur_far_enabled=true
        _camera.attributes=_lens
    setting=Setting.new()
    add_child(setting)
    setting.setup(a.shop)
    setting.offer(a.item,a.option,a.side)
    taken=true

func _reach(hand: Palm,pose: Transform3D,knuckles: Vector3,fingers: Vector3,inward: Vector3,w: float,curl: float) -> void:
    var goal:=body.global_transform.affine_inverse()*global_transform*pose
    hand.hold(body,goal*knuckles,goal.basis*fingers,goal.basis*inward,w,curl)
    if w>.998:
        end_error=maxf(end_error,hand.error)
        bend_degrees=maxf(bend_degrees,rad_to_deg(hand.bend_angle))
    # This layer is for presentation only. The locomotion blending caches
    # keep the live source pose and can resume walking on the next step.
    for j in range(hand.chain[0]-1,hand.chain[2]+1):
        RenderingServer.skeleton_bone_set_transform(body.skeleton,j,body.matrices[j]*body.model.inverse[j])
    for j in hand.chain[3]:
        RenderingServer.skeleton_bone_set_transform(body.skeleton,j,body.matrices[j]*body.model.inverse[j])

func _lips() -> Vector3:
    var axis:=body.matrices[5].basis*body.model.inverse[5].basis
    return to_local(body.eyes_world()+body.global_basis*axis.orthonormalized()*Vector3(.0,-.071,.007))

func _taste(t: float,sip: bool,lift: float,swallow: float,second: bool) -> void:
    var s:=setting
    var reach:=smoothstep(.0,.56,t)*(1.-smoothstep(2.31,LENGTH,t))
    if reach<.001:
        s.fork.hide()
        return
    var grab:=smoothstep(.22,.62,t)*(1.-smoothstep(2.27,2.64,t))
    var tip:=smoothstep(.91,1.58,t)*(1.-smoothstep(1.63,2.11,t))
    var lips:=_lips()
    var start:=s.poured if sip else s.plated
    var angle:=Basis.IDENTITY
    var edge:=Vector3.ZERO
    var use_fork:=not sip and not s.hand_food
    var roll:=s.food=="dueruem"
    if sip:
        edge=Vector3(0,s.height,s.radius)
        angle=Basis(Vector3.RIGHT,tip*(.871 if second else .654))
    elif use_fork:
        var cut:=s.dish.mesh.get_aabb().size.y
        start.origin+=Vector3(-.029 if second else .037,clampf(cut*.66,.021,.063),.023)
        start.basis=Basis(Vector3.UP,-.31)
        edge=Vector3(0,.01,.006)
        angle=Basis(Vector3.UP,1.31)*Basis(Vector3.BACK,-.38)
    elif s.food=="mandel":
        edge=Vector3(0,.022,.021)
    elif roll:
        edge=Vector3(.047,.051,.056) if second else Vector3(.059,.053,.064)
        angle=Basis(Vector3.UP,-.72)*Basis(Vector3.RIGHT,-.58)
    else:
        edge=Vector3(-.031,.061,.049) if second else Vector3(0,.061,.061)
        angle=Basis(Vector3.RIGHT,-.27)
    var arc:=Vector3(.055 if sip else .018,.052,-.066)*sin(PI*lift)
    var pose:=Transform3D(start.basis.slerp(angle,lift),start.origin.lerp(lips-angle*edge,lift)+arc)
    if lift>.999:
        mouth_error=maxf(mouth_error,lips.distance_to(pose*edge))
    var prior:=body.matrices.duplicate()
    if sip:
        s.cup.transform=pose
        _reach(_right,pose,Vector3(s.radius+.005,s.height*.52,.0),Vector3(-.44,.0,-1),Vector3.LEFT,reach,.59*grab)
    elif use_fork:
        s.fork.transform=pose
        s.fork.visible=reach>.67
        s.sample.visible=grab>.62 and swallow<.35
        _reach(_right,pose,Vector3(.112,.005,.009),Vector3(-.39,.68,-.21),Vector3.FORWARD,reach,.87*grab)
    else:
        s.dish.transform=pose
        if s.food=="mandel":
            _reach(_right,pose,Vector3(.026,.011-.049*lift,-.041),Vector3(-.45,.8,.41),Vector3(-.31,-.23,1.),reach,.71*grab)
        elif roll:
            _reach(_right,pose,Vector3(.039,.039,-.012),Vector3(-.86,-.33,-.74),Vector3(-.74,.26,.72),reach,.61*grab)
        else:
            for hand: Palm in [_right,_left]:
                var sign_:=hand.direction
                _reach(hand,pose,Vector3(sign_*.082,.026,.015),Vector3(-.061*sign_,.084,-1),Vector3(-sign_,.37,.0),reach,.28*grab)
    if _band:
        _band.fit(body)
    body.matrices=prior

func _compose(dt: float,move: Vector2,a,lift: float) -> void:
    _ready_stick=_ready_stick or move.length_squared()<.04 or a.time>.62
    if _ready_stick:
        _azimuth=clampf(_azimuth+move.x*dt*1.63,.18,1.59)
        _zoom=clampf(_zoom+move.y*dt*.87,.0,1.)
    var damping:=1.-exp(-dt*7.8)
    var trade: bool=a.paid
    var shot:=smoothstep(.0,.94,a.clock) if trade else .0
    if _motion==.0: shot=1. if trade else .0
    _intro=(1.-smoothstep(.17,1.57,a.time))*_motion
    _open=lerpf(_open,1. if wide else .0,damping)
    _look=lerpf(_look,shot,damping) if _motion>0. else shot
    var span:=lerpf(.462,.224,_zoom)
    var center:=Vector3(.0,.051,.0)
    var radius:=.486
    var theta:=_azimuth+.025*_motion*sin(a.time*.68)
    var eye:=Vector3(sin(theta)*radius,.422+.125*_zoom,cos(theta)*radius)
    var see:=maxf(_open,_intro*.61)*(1.-_look)
    # Draw back towards the real counter when the seller is addressed.
    eye=eye.lerp(Vector3(.564+.27*(_azimuth-.64),.77,1.286),see)
    center=center.lerp(Vector3(.016,.413,-.34),see)
    span=lerpf(span,1.53+.44*(.35-_zoom),see)
    var head:=to_local(body.eyes_world())
    var target:=Vector3(-.046,clampf(head.y*.59,.31,.44),.257)
    var focus:=lift*_motion
    target=target.lerp(head+Vector3(.0,-.072,-.058),focus*.88)
    var seat:=Vector3(.914,head.y-.052,-.308)
    seat.z+=(_azimuth-.64)*.34
    if a.second:
        seat.z-=.235*focus
    seat.y+=focus*.078
    eye=eye.lerp(seat,_look)
    center=center.lerp(target,_look)
    span=lerpf(span,1.249-.569*focus+(.35-_zoom)*.19,_look)
    var size:=_camera.get_viewport().get_visible_rect().size
    var aspect:=size.x/maxf(1.,size.y)
    var border: float=a.menu_fraction(size)*(1.-_look)
    var room:=maxf(.27,aspect*(1.-border-.075))
    span=maxf(span,lerpf(.418 if setting.food!="" and setting.drink!="" else .261,.53,_look)/room)
    var right:=eye.direction_to(center).cross(Vector3.UP).normalized()
    var dist:=eye.distance_to(center)
    # Keep the tray in the optically free part of the window, including 4:3.
    var aim:=center+right*(border*.49*aspect*span)+Vector3.DOWN*.058*_look
    _camera.fov=clampf(rad_to_deg(2.*atan(span*.5/dist)),16.,88.)
    _camera.look_at_from_position(to_global(eye),to_global(aim))
    if _lens:
        _lens.dof_blur_far_distance=dist+.163+see*.86
        _lens.dof_blur_far_transition=.88+see*1.16
        _lens.dof_blur_amount=.031
    if _first:
        _camera.reset_physics_interpolation()
        body.reset_physics_interpolation()
        _first=false

func frame(dt: float,move: Vector2,a) -> void:
    var t: float=a.clock if a.paid else -.1
    var sip: bool=a.sip
    var lift:=smoothstep(.56,1.25,t)*(1.-smoothstep(1.66,2.34,t))
    var swallow:=smoothstep(1.27,1.49,t)
    var pleased:=sin(PI*smoothstep(1.29,3.54,t))
    var gaze:=_server if wide or a.time<.54 or t>2.36 else Vector3(.0,.116,-.206)
    gaze=gaze.lerp(Vector3(.0,.69,-1.) if sip else Vector3(.0,.36,-.66),lift)
    gaze.x+=.043*sin(1.35*a.time)
    body.attention=to_global(gaze)
    body.smile=.081+.33*pleased
    body.speak=.8*sin(PI*smoothstep(.98,1.59,t))+.18*pleased
    body.play("stand",.3,.81)
    body.advance(dt)
    if _band and not a.visited.is_empty():
        _band.stitch(body,a.visited)
        _band.fit(body)
        _band.show()
    if a.paid:
        _taste(t,sip,lift,swallow,a.second)
    var taken_sips:=swallow+(1. if a.second else .0)
    setting.animate(a.time,lift,sip,taken_sips if sip else .0)
    _compose(dt,move,a,lift)

func restore(player) -> void:
    if taken:
        if is_instance_valid(_camera):
            _camera.mode=_prior_mode
            _camera.cull_mask=_prior_mask
            _camera.attributes=_prior_attributes
            _camera.global_transform=_prior
            _camera.fov=_prior_fov
            _camera.reset_physics_interpolation()
        if is_instance_valid(body) and body==player.avatar:
            body.speak=_prior_speak
            _pose.release(player)
        taken=false
    hide()
    queue_free()
