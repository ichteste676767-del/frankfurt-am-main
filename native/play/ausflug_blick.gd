extends RefCounted
## Camera rig in metres. Only the automatic tracking yields to input.
## Once the player pans, preserve the chosen bearing relative to the deck.
const Follow=preload("res://play/camera.gd")
const Line=preload("res://river/ausflug.gd")
const Player=preload("res://play/player.gd")
enum View { SHOULDER, EYES, FILM }
var view:=View.SHOULDER
var cam: Follow
var line: Line
var player: Player
var _before:=0
var _yaw:=.0
var _manual:=false
var _start:=Transform3D.IDENTITY
var _lens:=.0
var _elapsed:=.0
var _pitch:=.0
var _distance:=3.7
var _side:=.41
var _roam:=.0

static func yaw(f: Vector3) -> float:
    return atan2(f.x,f.z)

func start(camera: Follow,ship: Line,guest: Player) -> void:
    cam=camera
    line=ship
    player=guest
    _before=cam.mode
    view=View.EYES if _before==2 else View.SHOULDER
    cam._panorama=false
    cam.conversation(Vector3.INF)
    cam._turn_input=.0
    _manual=not cam.auto_follow
    _roam=.0
    crossing()

func crossing() -> void:
    _start=cam.global_transform
    _lens=cam.fov
    _elapsed=.0
    _yaw=cam.yaw
    _pitch=cam.pitch

func release(landing: bool) -> void:
    cam.mode=_before
    var first:=landing and view==View.EYES
    if landing:
        if first:
            cam.mode=2
        elif cam.mode==2:
            cam.mode=0
        cam._anchor=player.global_position
        cam._initialized=true
        cam._distance=_distance
        cam._obstacle=_distance
        cam._eye=player.avatar.height-.136 if first else 1.59
        cam._side=.0 if first else _side
        cam._lag=Vector3.ZERO
        cam._velocity=Vector3.ZERO
        cam._drift=Vector3.ZERO
        cam._bob=.0
        cam._shoulder_velocity=Vector3.ZERO
        cam._walk.clear()
    cam.set_cull_mask_value(11,not first)
    cam.set_cull_mask_value(12,not first)

func _bridge(p: Vector3) -> float:
    # Oblique Eiserner Steg. Its lowest transverse beams are at -0.93 m.
    return 1.-smoothstep(6.6,18.3,absf(p.x-427.25-.228*p.z))

func _present(origin: Vector3,look: Vector3,body: bool,fov: float,lean:=.0) -> void:
    cam.set_cull_mask_value(11,body)
    cam.set_cull_mask_value(12,body)
    cam.look_at_from_position(origin,origin+look)
    cam.fov=fov
    if lean!=.0:
        cam.rotate_object_local(Vector3.BACK,lean*cam.movement_amount)

func _eye(pos: Vector3,heading: Vector3,sit: float) -> Vector3:
    var height:=player.avatar.height-.129-.398*sit
    return pos+Vector3.UP*height+heading*.088

func gangway(dt: float,entering: bool,z: float,ending: float) -> void:
    _elapsed+=dt
    var q:=line.quays[line.pier].global_transform
    var first:=view==View.EYES
    var transition:=2.17 if view==View.FILM and not entering else .97
    var blend:=smoothstep(.0,transition,_elapsed)
    var inside:=smoothstep(7.23,12.,z)
    var bearing:=yaw(q.basis.z) if entering else yaw(-q.basis.z)
    if entering:
        # The field opens just as the actor comes level with the rails.
        bearing=lerp_angle(bearing,yaw(line.hull.basis.z)-.087,.81*inside)
    var position:=player.global_position
    var incline:=smoothstep(-2.87,.66,z)*(1.-smoothstep(5.41,9.78,z))
    var rising:=smoothstep(1.47,6.42,z)
    var pitch:=(-.081-.259*incline) if entering else (-.081+.36*rising)
    pitch=lerpf(pitch,-.085,smoothstep(.71,.994,ending))
    cam.yaw=lerp_angle(_yaw,bearing,blend)
    cam.pitch=lerpf(_pitch,pitch,blend)
    var heading:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var direction:=heading*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    _side=lerpf(.302,.613,inside)
    var origin: Vector3
    if first:
        _distance=.0
        origin=_eye(position,heading,.0)
    else:
        var anchor:=position+Vector3.UP*1.584+heading.cross(Vector3.UP)*_side
        # The trail camera may still be above the high stone lip while the
        # player's feet are on the ramp. Follow that gradient all the way.
        var arm:=lerpf(3.21,2.486,inside)
        if not entering:
            arm=lerpf(arm,3.291,smoothstep(.56,.98,ending))
        var wish:=anchor-direction*arm
        var here:=q.affine_inverse()*wish
        var surface:=Line.ramp_height(here.z)
        wish.y=maxf(wish.y,surface+1.451)
        if not entering:
            wish.y=maxf(wish.y,position.y+1.24)
        origin=wish
        _distance=arm
    if blend<1.:
        var relative:=_start.origin-position
        if not first and relative.length_squared()>.16:
            # Orbit around the player instead of passing through their head
            # after a reversed look or an exterior tracking shot.
            var focus:=position+Vector3.UP*1.46
            var delta:=_start.origin-focus
            var end:=origin-focus
            var a:=lerp_angle(yaw(delta),yaw(end),blend)
            var length:=lerpf(Vector2(delta.x,delta.z).length(),Vector2(end.x,end.z).length(),blend)
            origin=focus+Vector3(length*sin(a),lerpf(delta.y,end.y,blend),length*cos(a))
        else:
            origin=_start.origin.lerp(origin,blend)
    _present(origin,direction,not first,lerpf(_lens,66. if first else 58.2,blend))

func mode(k: Key) -> void:
    if k==KEY_V:
        view=View.SHOULDER if view==View.EYES else View.EYES
    else:
        view=View.SHOULDER if view==View.FILM else View.FILM
    _manual=not cam.auto_follow
    cam._turn_input=.0
    _roam=.0
    _distance=14.75 if view==View.FILM else 2.935
    if view==View.FILM:
        cam.yaw=yaw(_skyline())-.543
        cam.pitch=-.193
    elif k==KEY_C:
        cam.yaw=yaw(line.hull.basis.z)
        cam.pitch=-.077

func _skyline() -> Vector3:
    return Vector3(-246.,.0,-417.)-line.hull.position

func _film(dt: float,snap: bool) -> void:
    var where:=line.hull.position
    var across:=smoothstep(124.,176.,line.station)*(1.-smoothstep(242.,294.,line.station)) if line.underway and line.pier==0 else .0
    if not _manual:
        var sweep:=lerpf(.523,.102,across)*sin(_roam*.117-.96)
        var bearing:=yaw(_skyline())+sweep
        var part:=1.-exp(-dt*1.68)
        cam.yaw=lerp_angle(cam.yaw,bearing,part)
        # Drop to the waterline after the arch so there is room above the
        # mast for the actual bank towers, even at the narrower film FOV.
        var pitch:=-.097-.08*cos(_roam*.156)+.056*sin(_roam*.08)
        cam.pitch=lerpf(cam.pitch,lerpf(pitch,.072,across),part)
    cam.pitch=clampf(cam.pitch,-.906,.078)
    var heading:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var look:=heading*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    var focus:=where+Vector3.UP*(1.767+.62*across)+line.hull.basis.z*.174
    var arm:=17.16+1.132*sin(_roam*.131)+.662*(1.-absf(line.hull.basis.z.dot(heading)))
    var desired:=focus-look*arm
    var underneath:=maxf(_bridge(focus),_bridge(desired))
    if signf(desired.x-427.-.228*desired.z)!=signf(focus.x-427.-.228*focus.z):
        underneath=1.
    desired.y=lerpf(desired.y,minf(desired.y,-1.364),underneath)
    var span:=focus.distance_to(desired)
    var clear:=maxf(.61,cam._clearance(focus,desired)-.093)
    _distance=clear if snap or _distance>clear else lerpf(_distance,clear,1.-exp(-dt*2.67))
    var lens:=focus.lerp(desired,minf(1.,_distance/maxf(span,.001)))
    _present(lens,lens.direction_to(focus),true,lerpf(52.,46.2,smoothstep(6.,14.,_distance)))

func _steer(dt: float,sit: float,shift: float) -> void:
    var bow:=yaw(line.hull.basis.z)
    var outward:=line.pier==0
    var sway:=clampf(line.station/58.,.0,1.)
    var onset:=smoothstep(.0,.94,sway)
    var aim:=bow-.102
    var rise:=-.097
    if outward and line.underway:
        # Include the bank towers on the starboard side as the bridge
        # approaches. Straighten gently on the turn into St. Leonhard.
        var watch:=smoothstep(67.,132.,line.station)*(1.-smoothstep(214.,317.,line.station))
        aim=lerp_angle(aim,yaw(_skyline())+.147,.686*watch)
        rise+=.157*watch
    elif line.underway:
        var dom:=Vector3(675.,.0,-227.)-line.hull.position
        aim=lerp_angle(aim,yaw(dom),.738*onset)
        rise+=.107*onset
    elif line.pier==1:
        aim=lerp_angle(aim,yaw(_skyline()),.304)
    var street:=lerp_angle(aim,bow-PI*.5,sit)
    var follow:=1.-exp(-dt*(1.12+.6*shift))
    cam.yaw=lerp_angle(cam.yaw,street,follow)
    cam.pitch=lerpf(cam.pitch,lerpf(rise,.027,sit),follow)

func deck(dt: float,move: Vector2,turn: float,sit: float,crew: Array,snap:=false) -> void:
    _roam+=dt
    cam._turn_input=maxf(.0,cam._turn_input-dt)
    if cam._turn_input>.0 or move.length_squared()>.11:
        _manual=true
    if view==View.FILM:
        _film(dt,snap)
        return
    cam.yaw+=turn
    if not _manual:
        _steer(dt,sit,move.length())
    cam.pitch=clampf(cam.pitch,-1.237 if view==View.EYES else -.711,1.012 if view==View.EYES else .593)
    var eye:=view==View.EYES
    var pos:=player.global_position
    var heading:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var side:=heading.cross(Vector3.UP)
    var look:=heading*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    if eye:
        _present(_eye(pos,heading,sit),look,false,66.,line._trim.z*.497)
        return
    var focus:=pos+Vector3.UP*(1.508-.392*sit)
    var arm:=lerpf(3.217,2.059,sit)
    _side=lerpf(.612,.429,sit)
    var from:=focus+side*_side
    var to:=from-look*arm
    # Stay above the passengers while looking up at the towers. Gently
    # pull the arm inside any passenger that would cover the protagonist.
    # A seated camera must still clear the top rail behind the backrest.
    # Lower the point of interest, keep the lens just above the gunwale.
    to.y=maxf(to.y,pos.y+1.47+.142*sit)
    to.y=lerpf(to.y,minf(-1.312,to.y),maxf(_bridge(to),_bridge(from)))
    var solid:=cam._clearance(from,to)-.078
    var path:=from.direction_to(to)
    var length:=from.distance_to(to)
    var clearance:=length
    for h in crew:
        var delta: Vector3=h.eyes_world()-from
        var along:=delta.dot(path)
        if along<-.21 or along>length+.52:
            continue
        var radius:=(delta-path*along).length()
        if radius<.615:
            var weight:=smoothstep(-.21,.785,along)*(1.-smoothstep(length-.14,length+.52,along))
            weight*=1.-smoothstep(.277,.615,radius)
            var space:=lerpf(length,maxf(.472,along-.457),weight)
            clearance=minf(clearance,space)
    var allowed:=clampf(minf(solid,clearance),.38,length)
    if snap:
        _distance=allowed
    else:
        _distance=lerpf(_distance,allowed,1.-exp(-dt*(15.1 if _distance>allowed else 4.82)))
        _distance=clampf(_distance,.38,maxf(.38,solid))
    var lens:=from+path*_distance
    var corrected:=path*-1.
    var tilt:=clampf(cam.pitch-asin(clampf(corrected.y,-1.,1.)),-.24,.236)
    var pitch:=asin(clampf(corrected.y,-1.,1.))+tilt*.654
    var gaze:=heading*cos(pitch)+Vector3.UP*sin(pitch)
    _present(lens,gaze,true,lerpf(58.2,53.7,sit),line._trim.z*.217)
