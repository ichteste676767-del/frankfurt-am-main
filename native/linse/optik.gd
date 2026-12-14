extends RefCounted

## No alternate camera or re-rendered city. The same view drives street LOD,
## wet roads, weather and the player's personal details. Only the temporary
## projection, fill and film response belong to this mode.
const Portrait=preload("res://linse/portraet.gd")
const Film=preload("res://linse/film.gd")
const PLAYER:=(1<<10)|(1<<11)
const LIGHT:=["Weiches Licht","Goldlicht","Ohne Licht"]
const DEPTH:=["Automatik","Durchgehend","Porträt"]
var cam: Camera3D
var actor: Portrait.Actor
var couple:=preload("res://linse/zu_zweit.gd").new()
var _game
var rig: Portrait
var _previous: Transform3D
var _cull: int
var _field: float
var _near: float
var _offset: Vector2
var _previous_lens: CameraAttributes
var _lens: CameraAttributesPractical
var _probe: PhysicsShapeQueryParameters3D
var _light: OmniLight3D
var _layer: CanvasLayer
var _grade: ShaderMaterial
var _viewport: Viewport
var _heading:=.0
var _inclination:=.0
var _portrait_angle:=.095
var _city_zoom:=1.
var _portrait_zoom:=1.
var _remote_zoom:=1.
var _remote_angle:=.084
var tripod:=false
var _offset_x:=.0
var _snap:=true
var _facing:=false
var _depth_clock:=.0
var _focus:=80.
var _meter:=80.
var eye:=Vector3.INF
var zoom:=1.
var selfie:=false
var position:=0
var light:=0
var depth:=0
var lift:=.0
var limited:=false
var plate: Film.Print

func take(owner: Node3D,game) -> void:
    _game=game
    cam=game.camera
    actor=game.player.avatar
    _viewport=cam.get_viewport()
    _previous=cam.transform
    _cull=cam.cull_mask
    _field=cam.fov
    _near=cam.near
    _offset=Vector2(cam.h_offset,cam.v_offset)
    _previous_lens=cam.attributes
    cam.near=.049
    cam.h_offset=.0
    cam.v_offset=.0
    var forward: Vector3=-cam.global_basis.z
    _heading=atan2(forward.x,forward.z)
    _inclination=clampf(asin(clampf(forward.y,-1.,1.)),-1.47,1.47)
    _probe=PhysicsShapeQueryParameters3D.new()
    var shell:=SphereShape3D.new()
    shell.radius=.082
    _probe.shape=shell
    _probe.collision_mask=1
    _probe.margin=.012
    rig=Portrait.new()
    rig.take(actor)
    if DisplayServer.get_name()=="headless": return
    _lens=CameraAttributesPractical.new()
    _light=OmniLight3D.new()
    _light.light_cull_mask=PLAYER
    _light.light_bake_mode=Light3D.BAKE_DISABLED
    _light.light_size=.236
    _light.omni_range=1.84
    _light.omni_attenuation=1.16
    _light.light_specular=.36
    _light.light_volumetric_fog_energy=.0
    _light.visible=false
    owner.add_child(_light)
    _layer=CanvasLayer.new()
    _layer.layer=7
    _layer.visible=false
    owner.add_child(_layer)
    # optik.gd on layer 2 may already have read the screen. Refresh the
    # backbuffer explicitly so its output is preserved under all film stocks.
    var copy:=BackBufferCopy.new()
    copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
    _layer.add_child(copy)
    var panel:=ColorRect.new()
    panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _layer.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _grade=ShaderMaterial.new()
    _grade.shader=preload("res://linse/entwicklung.gdshader")
    panel.material=_grade

func release() -> void:
    couple.release()
    rig.restore()
    if is_instance_valid(cam):
        cam.attributes=_previous_lens
        cam.transform=_previous
        cam.cull_mask=_cull
        cam.fov=_field
        cam.near=_near
        cam.h_offset=_offset.x
        cam.v_offset=_offset.y
        if cam.is_inside_tree(): cam.reset_physics_interpolation()
    for node in [_layer,_light]:
        if is_instance_valid(node): node.free()

func stock(film: int,format: int,exposure: int) -> void:
    if not _layer: return
    _layer.visible=film!=0 or exposure!=0 or plate!=null
    _grade.set_shader_parameter("stock",film)
    _grade.set_shader_parameter("gain",pow(2.,float(exposure)/3.))
    var size:=_viewport.get_visible_rect().size
    var target:=Film.gate(size,format).size
    _grade.set_shader_parameter("gate",target/size)
    _grade.set_shader_parameter("overlay",plate!=null)
    _grade.set_shader_parameter("plate",plate.texture if plate else null)
    if plate:
        var factor:=target/plate.texture.get_size()
        _grade.set_shader_parameter("cover",factor/maxf(factor.x,factor.y))

func turn(delta: Vector2,sensitivity: float,invert: bool) -> void:
    var speed:=sensitivity/clampf(zoom,.76,8.)
    _heading=wrapf(_heading-speed*delta.x,-PI,PI)
    var tilt: float=delta.y*speed*.8*(-1. if invert else 1.)
    if tripod:
        _remote_angle=clampf(_remote_angle+tilt,-.317,.51)
    elif selfie:
        _portrait_angle=clampf(_portrait_angle+tilt,-.49,.62)
    else:
        _inclination=clampf(_inclination-tilt,-1.48,1.48)

func magnify(delta: float) -> void:
    if tripod: _remote_zoom=clampf(_remote_zoom*exp(delta),.71,2.77)
    elif selfie: _portrait_zoom=clampf(_portrait_zoom*exp(delta),.68,1.67)
    else: _city_zoom=clampf(_city_zoom*exp(delta),.64,8.)

func stand() -> void:
    tripod=not tripod
    selfie=true
    _snap=true

func flip() -> void:
    selfie=not selfie
    tripod=false
    _snap=true

func _room(start: Vector3,finish: Vector3) -> float:
    var arm:=finish-start
    _probe.transform=Transform3D(Basis.IDENTITY,start)
    _probe.motion=arm
    var result:=cam.get_world_3d().direct_space_state.cast_motion(_probe)
    return arm.length()*(result[0] if not result.is_empty() else 1.)

func _clear_axis(start: Vector3) -> void:
    # First try the requested direction, then the nearer unblocked side.
    # This sweep is only needed close to a wall, not while freely panning.
    var test:=Vector3(.0,sin(_portrait_angle)*.62,-.69)
    if _room(start,start+Basis(Vector3.UP,_heading)*test)>.505: return
    var best:=.0
    var goal:=_heading
    for i in range(1,13):
        for sign_x in [-1.,1.]:
            var candidate: float=_heading+sign_x*i*PI/12.
            var clearance:=_room(start,start+Basis(Vector3.UP,candidate)*test)
            if clearance>best:
                best=clearance
                goal=candidate
        if best>.593: break
    _heading=goal
    limited=true

func frame(dt: float,posture: int,expression: int,format: int,opening: bool) -> void:
    if selfie!=_facing:
        if not selfie:
            couple.release()
            rig.restore()
        _facing=selfie
    var target:=_remote_zoom if tripod else (_portrait_zoom if selfie else _city_zoom)
    zoom=target if _snap else lerpf(zoom,target,1.-exp(-dt*17.))
    cam.cull_mask=(_cull|PLAYER) if selfie else (_cull & ~PLAYER)
    var anchor: Vector3=actor.global_position+Vector3.UP*(actor.height-.144)
    limited=false
    if selfie:
        if not tripod: _clear_axis(anchor)
        couple.tick(_game,dt,Basis(Vector3.UP,_heading+PI),posture)
        if _light: _light.light_cull_mask=PLAYER|((1<<15) if couple.weight>.0 else 0)
    if tripod:
        _distant(dt,posture,expression,format,opening)
    elif selfie:
        _portrait(dt,posture,expression,format,opening,anchor)
    else:
        _city(dt,anchor)
    if _light: _light.visible=selfie and light!=2
    if _snap:
        cam.reset_physics_interpolation()
        actor.reset_physics_interpolation()
    _snap=false
    if plate and _grade:
        var mask:=Vector4.ZERO
        if selfie and not cam.is_position_behind(eye):
            var size:=_viewport.get_visible_rect().size
            var point:=cam.unproject_position(eye)/size
            var distance: float=-cam.to_local(eye).z
            var inverse:=2.*distance*tan(deg_to_rad(cam.fov)*.5)
            mask=Vector4(point.x,point.y,inverse*size.x/(size.y*.119),inverse/.151)
        _grade.set_shader_parameter("subject",mask)

func _city(dt: float,anchor: Vector3) -> void:
    var direction:=Basis(Vector3.UP,_heading)*Vector3(.0,sin(_inclination),cos(_inclination))
    var origin:=anchor+Vector3.UP*lift
    if absf(lift)>.01: origin=anchor+(origin-anchor).limit_length(_room(anchor,origin))
    var end:=origin+direction*.187
    var lens:=origin+direction*minf(.187,_room(origin,end))
    cam.global_transform=Transform3D(Basis.looking_at(direction),lens)
    cam.fov=rad_to_deg(2.*atan(.513/zoom))
    if not _lens: return
    var telephoto:=smoothstep(2.15,5.75,zoom)
    if depth==1 or (depth==0 and telephoto<.01):
        cam.attributes=_previous_lens
        return
    _depth_clock-=dt
    if _depth_clock<=.0 or _snap:
        _depth_clock=.102
        var ray:=PhysicsRayQueryParameters3D.create(lens,lens+direction*72.,1|4)
        var hit:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
        _meter=clampf(lens.distance_to(hit.position),.4,72.) if not hit.is_empty() else 72.
    _focus=_meter if _snap else lerpf(_focus,_meter,1.-exp(-dt*9.2))
    _depth(_focus,.079 if depth==2 else .046*telephoto,1.82+_focus*.71)

func _depth(distance: float,strength: float,transition: float) -> void:
    _lens.dof_blur_far_enabled=true
    _lens.dof_blur_far_distance=distance+.17
    _lens.dof_blur_far_transition=transition
    _lens.dof_blur_amount=strength
    cam.attributes=_lens

func _portrait(dt: float,posture: int,expression: int,format: int,opening: bool,anchor: Vector3) -> void:
    var heading:=_heading+PI
    var axis:=Basis(Vector3.UP,heading)
    eye=rig.pose(dt,heading,_portrait_angle,posture,expression,_snap)
    var radial:=axis*Vector3(.0,sin(_portrait_angle),cos(_portrait_angle))
    var reach:=.561*actor.height/1.82
    var arm:=eye+radial*reach-anchor
    if couple.weight>.0:
        # Share the optical axis without sending the player's hand beyond
        # its reach. Aim between the two eye rays, not the two world points.
        arm+=axis.x*(couple.eyes()-eye).dot(axis.x)*.20*couple.weight
    var lens:=anchor+arm.limit_length(_room(anchor,anchor+arm))
    var distance:=maxf(.14,lens.distance_to(eye))
    var direction:=lens.direction_to(eye)
    if distance<.31: limited=true
    var size:=_viewport.get_visible_rect().size
    var bounds:=Film.gate(size,format).size
    var sides:=bounds.x/bounds.y
    var height:=.61/zoom
    if couple.weight>.0:
        var between:=direction.angle_to(lens.direction_to(couple.eyes()))
        var needed:=2.*distance*tan(between*.5+.303)/sides
        height=lerpf(height,maxf(.685,needed)/zoom,couple.weight)
    var width:=height*minf(sides,2.1)
    var composure: float=[0.,-.17,.17][position]*minf(1.,sides/1.25)
    # Reserve room for the entire sweep, not the instantaneous position of
    # a waving fingertip. Otherwise the skyline swims as the hand moves.
    var sweep: float=[.0,.301,.411,.27,.17,.415][posture]*actor.height/1.82
    var reserve:=clampf(sweep/width-.439,-.17,.114)
    composure=maxf(composure,reserve+composure*.34)
    _offset_x=composure if _snap else lerpf(_offset_x,composure,1.-exp(-dt*12.))
    var y:=clampf(.17*height,.0,maxf(.0,height*.5-.16))
    var x:=width*_offset_x
    var upright:=Basis.looking_at(direction)
    var aim: Vector3=eye-upright.y*y+upright.x*x
    if couple.weight>.0:
        var centre:=(direction+lens.direction_to(couple.eyes())).normalized()
        var group:=lens+centre*distance-upright.y*minf(height*.128,.102)+upright.x*x*.32
        aim=aim.lerp(group,couple.weight)
    cam.fov=clampf(rad_to_deg(2.*atan(.5*height*size.y/bounds.y/distance)),24.,98.)
    cam.global_transform=Transform3D(Basis.looking_at(lens.direction_to(aim)),lens)
    rig.finish(lens,opening)
    if not _light: return
    _light.global_position=lens-axis.x*.216+Vector3.UP*.15
    _light.light_color=Color("ffeadd") if light==0 else Color("ffc089")
    _light.light_energy=(.294 if light==0 else .60)*clampf(distance/.56,.55,1.13)
    if depth!=1:
        _depth(distance,.019 if depth==0 else .09,3.25 if depth==0 else .98)
    else:
        cam.attributes=_previous_lens

func _distant(dt: float,posture: int,expression: int,format: int,opening: bool) -> void:
    var size:=_viewport.get_visible_rect().size
    var bounds:=Film.gate(size,format).size
    var span:=actor.height*1.29/zoom
    var aim:=actor.global_position+Vector3.UP*maxf(actor.height*.516,actor.height-span*.391)
    var heading:=_heading+PI
    var axis:=Basis(Vector3.UP,heading)
    var radial:=axis*Vector3(.0,sin(_remote_angle),cos(_remote_angle))
    if couple.weight>.0:
        var apart:=couple.guest.global_position-actor.global_position
        aim+=apart*(.5*couple.weight)
        span=maxf(span,1.58*couple.weight*bounds.y/bounds.x/zoom)
    var arm:=radial*2.43
    var distance:=_room(aim,aim+arm)
    if distance<.74:
        # Keep the lens on the near side of a wall. Retreat to the handheld
        # framing when there is no room to put the camera down.
        tripod=false
        _snap=true
        zoom=_portrait_zoom
        limited=true
        var anchor:=actor.global_position+Vector3.UP*(actor.height-.144)
        _clear_axis(anchor)
        _portrait(dt,posture,expression,format,opening,anchor)
        return
    var lens:=aim+radial*distance
    rig.remote(dt,heading,lens,posture,expression,_snap,opening)
    eye=actor.eyes_world()
    var side: float=[.0,-.17,.17][position]
    _offset_x=side if _snap else lerpf(_offset_x,side,1.-exp(-dt*15.))
    aim+=axis.x*span*minf(2.1,bounds.x/bounds.y)*_offset_x
    cam.global_transform=Transform3D(Basis.looking_at(lens.direction_to(aim)),lens)
    cam.fov=clampf(rad_to_deg(2.*atan(.5*span*size.y/bounds.y/distance)),17.,98.)
    if not _light: return
    _light.global_position=eye+radial*.71+Vector3.UP*.27-axis.x*.32
    _light.light_color=Color("ffeadd") if light==0 else Color("ffc089")
    _light.light_energy=.42 if light==0 else .79
    if depth!=1:
        _depth(distance+.29,.016 if depth==0 else .081,3.98 if depth==0 else 1.49)
    else:
        cam.attributes=_previous_lens
