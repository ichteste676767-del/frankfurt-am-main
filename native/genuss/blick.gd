extends RefCounted
## The walking camera still receives mouse and controller deltas. Consume
## those deltas around the drink without changing the saved walking preset.
const ORIGIN=preload("res://wohnung/wohnung.gd").ORIGIN
var mode:=0
var orbit:=Vector2.ZERO
var zoom:=.0
var _source:=Transform3D.IDENTITY
var _angles:=Vector2.ZERO
var _last:=Vector2.ZERO
var _mask:=0
var _fov:=.0
var _near:=.0
var _cut:=false

func take(camera) -> void:
    _source=camera.global_transform
    _mask=camera.cull_mask
    _angles=Vector2(camera.yaw,camera.pitch)
    _last=_angles
    _fov=camera.fov
    _near=camera.near
    mode=0
    orbit=Vector2.ZERO
    zoom=.0
    _cut=false

func cycle() -> void:
    mode=(mode+1)%3
    orbit=Vector2.ZERO
    zoom=.0
    _cut=true

func restore(camera,walk:bool) -> void:
    camera.cull_mask=_mask
    camera.near=_near
    camera.fov=_fov
    if walk:
        camera.yaw=_angles.x
        camera.pitch=_angles.y
        camera.global_transform=_source
        camera.reset_physics_interpolation()

func step(camera,actor,table,dt:float) -> void:
    var hot:bool=table.coffee
    var manual:=Vector2(angle_difference(_last.x,camera.yaw),camera.pitch-_last.y)
    manual.x+=dt*1.12*(int(Input.is_physical_key_pressed(KEY_LEFT))-int(Input.is_physical_key_pressed(KEY_RIGHT)))
    manual.y+=dt*.78*(int(Input.is_physical_key_pressed(KEY_UP))-int(Input.is_physical_key_pressed(KEY_DOWN)))
    var pull:=.0
    var pads:=Input.get_connected_joypads()
    if not pads.is_empty():
        var pad:=pads[0]
        var stick:=Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
        if stick.length_squared()>.036:
            manual-=stick*Vector2(1.33,.81)*dt
        pull=Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y)
        if absf(pull)<.22: pull=.0
    orbit+=Vector2(manual.x,-manual.y)
    orbit.x=clampf(orbit.x,-.77 if hot else -1.32,.81 if hot else 1.32)
    orbit.y=clampf(orbit.y,-.32,.63)
    zoom=clampf(zoom+dt*.43*(pull+int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))),-.31,.46)
    var face:Vector3=actor.eyes
    var item:Vector3=table.vessel.position+Vector3.UP*(.04 if hot else .074)
    var hand:float=actor.lift
    var t:float=smoothstep(.0,actor.total*.93,actor.time)
    var anchor:Vector3=face.lerp(item,.46)
    var aim:Vector3
    var eye:Vector3
    var fov:=41.
    match mode:
        1:
            # Follow the liquid into the face instead of cutting to a
            # second character, prop inspection view or disconnected hands.
            aim=item.lerp(face,.085+.334*hand)
            if not hot:
                aim.x+=actor.pouring*.124
                aim.y+=actor.pouring*.091
            eye=aim+(Vector3(-.446,.046,.342) if hot else Vector3(.526,.135,.296))
            eye.y-=hand*.089
            fov=29.+hand*4.4
            if hot:
                eye.x+=.061*hand
                eye.z-=.351*hand
                eye.y+=.107*hand
            else:
                eye+=actor.pouring*Vector3(.127,.013,.222)
                fov+=9.8*actor.pouring
        2:
            if hot:
                eye=Vector3(9.729,1.616,-1.695)
                aim=Vector3(9.062,anchor.y,-2.961)
            else:
                eye=Vector3(7.738,1.542,5.972)
                aim=Vector3(8.592,1.143,7.383)
            fov=49.5
        _:
            if hot:
                eye=Vector3(7.918,1.508,-2.747)
                aim=Vector3(8.995,lerpf(1.38,1.311,clampf((1.642-face.y)*8.,.0,1.))+.098*hand,-2.766)
            else:
                eye=Vector3(7.269,1.382,7.434)
                aim=Vector3(8.325,lerpf(1.096,1.034,clampf((1.318-face.y)*8.,.0,1.))+.059*hand,6.828)
            fov=(47.5 if hot else 43.)-(4.25 if hot else 3.2)*hand
    var delta:=eye-aim
    var horiz:=Basis(Vector3.UP,orbit.x)
    var axis:=delta.cross(Vector3.UP).normalized()
    eye=aim+horiz*Basis(axis,orbit.y)*delta*(1.+zoom)
    if hot:
        eye.z=maxf(-3.086,eye.z)
        eye.y=clampf(eye.y,1.067,1.791)
        if eye.x>8.34 and eye.x<9.43 and eye.y<1.574:
            eye.z=maxf(-2.828,eye.z)
    else:
        eye.y=clampf(eye.y,1.032,1.829)
    # Manual zoom must stay outside the hair and the near side of the
    # machine. Push along the chosen side of the view, never through it.
    var relative:=eye-face
    if relative.length_squared()<.317*.317:
        eye=face+relative.normalized()*.317
    var camera_pose:=Transform3D(Basis.looking_at(aim-eye),ORIGIN+eye)
    var frame:=_source.interpolate_with(camera_pose,t)
    camera.global_transform=frame
    camera.near=lerpf(_near,.027,t)
    camera.fov=lerpf(_fov,fov,t)
    camera.set_cull_mask_value(11,frame.origin.distance_to(ORIGIN+face)>.253)
    camera.set_cull_mask_value(12,true)
    var direction:Vector3=-frame.basis.z
    camera.yaw=atan2(direction.x,direction.z)
    camera.pitch=asin(clampf(direction.y,-1.,1.))
    _last=Vector2(camera.yaw,camera.pitch)
    if _cut:
        _cut=false
        camera.reset_physics_interpolation()
