extends RefCounted
## Dolly and orbit are independent. If the curtain, mirror or a counter
## shortens the boom, widen the lens to keep the same framing.
const Pose=preload("res://play/atelier_pose.gd")
const Camera=preload("res://play/camera.gd")
const Mirror=preload("res://play/atelier_spiegel.gd")
const Lights=preload("res://play/atelier_licht.gd")
const Card=preload("res://play/atelier_karte.gd")
const SALON:=[Vector2(.48,.82),Vector2(1.46,.79),Vector2(2.80,.71),Vector2(-1.17,.0)]
const STORE:=[Vector2(.50,.0),Vector2(.24,.67),Vector2(2.94,.62),Vector2(-.42,1.)]
var angle:=.0
var zoom:=.0
var shot:=0
var clean:=false
var _panel:=1.
var _lights: Lights
var _cam: Camera
var _mirror: Mirror
var _destination:=Vector2.ZERO
var _aim:=Vector3.INF
var _distance:=INF
var _motion:=.0
var _prior:=Transform3D.IDENTITY
var _prior_fov:=.0
var _prior_mask:=0
var _prior_mode:=0
var _prior_attributes: CameraAttributes
var _lens: CameraAttributesPractical
var _first:=true
var _manual:=false
var _queued:=false
var _speed:=.0
var _reveal:=false
var _count:=0

func next(dir: int,salon: bool) -> void:
    var views: Array=SALON if salon else STORE
    shot=wrapi(shot+dir,0,views.size())
    _destination=views[shot]
    _queued=true
    _manual=true

func take(owner: Node,game,pose: Pose) -> void:
    _cam=game.camera
    _count=owner.names.size()
    _prior=_cam.global_transform
    _prior_mask=_cam.cull_mask
    _prior_fov=_cam.fov
    _prior_mode=_cam.mode
    _prior_attributes=_cam.attributes
    _motion=_cam.movement_amount
    _cam.mode=0
    _cam.set_cull_mask_value(11,true)
    _cam.set_cull_mask_value(12,true)
    if not _queued:
        _destination=SALON[0] if pose.seated else STORE[0]
        if pose.booth:
            _destination.x=.085
    angle=_destination.x
    zoom=_destination.y
    if game.quality>0 and _motion>.0:
        _lens=CameraAttributesPractical.new()
        _lens.dof_blur_far_enabled=true
        _cam.attributes=_lens
    if not pose.booth and DisplayServer.get_name()!="headless":
        _mirror=Mirror.new()
        owner.add_child(_mirror)
        _mirror.setup(_cam,pose.stage,pose.seated,game.quality)
    if DisplayServer.get_name()!="headless":
        _lights=Lights.new()
        owner.add_child(_lights)
        _lights.setup(pose.stage,pose.seated,pose.booth,game.quality)

func reveal(salon: bool,subject: String) -> void:
    if not salon or _manual or _reveal or _motion<=.0:
        return
    # A plait and a low knot look nearly identical from in front.
    # Make the first selection reveal the silhouette. Leave subsequent
    # comparisons registered to the same angle until the player moves.
    _reveal=true
    shot=1
    _destination.x=1.63 if subject=="jessi" else 1.14
    _destination.y=.77 if subject=="jessi" else .87

func input(dt: float,move: Vector2) -> void:
    if move.length_squared()>.002:
        _manual=true
        _destination.x=wrapf(_destination.x+move.x*dt*2.15,-PI,PI)
        _destination.y=clampf(_destination.y+move.y*dt*.87,.0,1.)
    var gap:=angle_difference(angle,_destination.x)
    var rate:=1.04 if _reveal and not _manual else 2.73
    _speed=move_toward(_speed,clampf(gap*7.,-rate,rate),dt*(4.4 if _reveal and not _manual else 15.))
    angle=wrapf(angle+clampf(_speed*dt,-absf(gap),absf(gap)),-PI,PI)
    zoom=lerpf(zoom,_destination.y,1.-exp(-dt*6.2))

func turn(pose: Pose) -> float:
    if pose.seated:
        return .0
    # Stay in the clear arc that looks through the fitting-room opening
    # or across the low bench. The wearer steps through the rest of the
    # requested rotation. Continuous through ±PI, also in reverse.
    var pan:=.066+.218*sin(angle) if pose.booth else .46+.263*sin(angle-.5)
    return wrapf(pan-angle,-PI,PI)

func frame(dt: float,time: float,changed: float,booked: float,pose: Pose) -> void:
    var intro: float=(1.-smoothstep(.0,1.42,time))*_motion if not _manual else .0
    var drift:=_motion*(.021*sin(time*.78)+.033*sin(time*.35))
    var view:=angle+turn(pose)+drift+(.71 if pose.seated else -.28)*intro
    var local:=Vector3(sin(view),0,cos(view))
    var side:=pose.stage.basis*Vector3(local.z,.0,-local.x)
    var approach:=pose.stage.basis*local
    var pulse:=_motion*sin(PI*smoothstep(.04,1.42,minf(changed,booked)))
    var actor:=pose.actor
    var head:=actor.joint("Head").lerp(actor.eyes_world(),.60)
    var height:=actor.height
    var target:=head
    var span:=.0
    var radius:=.0
    var rise:=.0
    if pose.seated:
        # A long lens for individual fibres. Pull back just enough to
        # show the nape, the seat and the lit ring on the wider preset.
        var behind:=smoothstep(.0,.82,-local.z)
        # Centre on the head, not the eyes. Otherwise a braid leaves
        # the free side of the frame at full zoom in square windows.
        var neck:=actor.joint("Head")
        var centre:=smoothstep(.15,.83,zoom)
        target.x=lerpf(head.x,neck.x,centre)
        target.z=lerpf(head.z,neck.z,centre)
        target.y+=lerpf(-.267,.031,zoom)-behind*.061+.025
        span=lerpf(1.66,.47,pow(zoom,.68))+intro*.355+.118*behind
        radius=lerpf(1.59,1.035,zoom)+intro*.13
        rise=lerpf(.244,.105,zoom)+.162*behind+.009*sin(time*.69)*_motion
    else:
        var waist:=pose.stage*Vector3(.0,height*.503,.0)
        var chest:=actor.joint("Hips").lerp(head,.46)
        var wide:=smoothstep(.0,.62,zoom)
        var close:=smoothstep(.64,1.,zoom)
        target=waist.lerp(chest,wide).lerp(head-Vector3.UP*.075,close)
        span=lerpf(height*1.235,1.32,wide)-.61*close+.12*intro
        radius=lerpf(2.68,1.68,wide)-.45*close+.24*intro
        rise=lerpf(.154,.101,wide)-.061*close
    span*=1.-pulse*.045
    if _first:
        _aim=target
    else:
        _aim=_aim.lerp(target,1.-exp(-dt*9.2))
    # A sphere sweep also reserves space for the corners of the lens
    # while passing the folded curtain, narrow shelves and glass.
    var boom:=approach*radius+Vector3.UP*rise
    var length:=boom.length()
    var clearance:=maxf(.41,_cam._clearance(_aim,_aim+boom)-.054)
    var stop:=minf(length,clearance)
    _distance=stop if _first or stop<_distance else lerpf(_distance,stop,1.-exp(-dt*6.8))
    var pos:=_aim+boom*(_distance/length)
    var size:=_cam.get_viewport().get_visible_rect().size
    var aspect:=size.x/maxf(1.,size.y)
    _panel=lerpf(_panel,.0 if clean else 1.,1.-exp(-dt*8.5))
    var scale:=Card.scale_for(size,_count)
    var edge: float=(scale*Card.WIDTH+Card.inset_for(size,scale))/maxf(1.,size.x)*_panel
    var shift:=minf(.32,.5*edge*aspect)
    # Reserve actual horizontal space for the hair, even in a tall
    # window. The physical lens is vertical-FOV, the card is in HUD units.
    var room:=maxf(.32,aspect*(1.-edge-.083))
    # Keep before/after aligned when switching from a knot to a braid.
    var width:=.482 if pose.seated and actor.person_id=="jessi" else .405
    span=maxf(span,width/room)
    var bias:=side*span*shift
    _cam.fov=clampf(rad_to_deg(2.*atan(span*.5/_distance)),19.,96.)
    _cam.look_at_from_position(pos,_aim+bias)
    if _lens:
        _lens.dof_blur_far_distance=_distance+.24
        _lens.dof_blur_far_transition=2.2 if pose.seated else 3.8
        _lens.dof_blur_amount=.033 if pose.seated else .012+.015*zoom
    if _first:
        _cam.reset_physics_interpolation()
        actor.reset_physics_interpolation()
        _first=false
    if _mirror:
        _mirror.reflect(_cam,head)
    if _lights:
        _lights.contact(actor)

func restore() -> void:
    _cam.attributes=_prior_attributes
    _cam.mode=_prior_mode
    _cam.global_transform=_prior
    _cam.fov=_prior_fov
    _cam.cull_mask=_prior_mask
    _cam.reset_physics_interpolation()
    if _mirror:
        _mirror.stop()
        _mirror=null
    if _lights:
        _lights.hide()
        _lights.queue_free()
        _lights=null
