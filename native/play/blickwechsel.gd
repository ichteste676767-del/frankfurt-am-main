extends RefCounted
## Bridge the live walking and device cameras. Both controllers keep their
## own angles, timing and controls. There is only one camera in the world.
const Follow=preload("res://play/camera.gd")
const Arcade=preload("res://play/daddel.gd")
const Glass=preload("res://play/blickwechsel_glas.gd")
enum { OFF, IN, HELD, OUT }
var _phase:=OFF
var _mode:=0
var _time:=.0
var _duration:=.0
var _walk:=Transform3D.IDENTITY
var _device:=Transform3D.IDENTITY
var _walk_fov:=.0
var _device_fov:=.0
var _walk_mask:=0
var _device_mask:=0
var _vinyl:=false
var _first:=true
var _arc:=.0
var _side:=.0
var _corner:=false
var _pin:=false
var _overhead:=false
var _meter:=false
var _waiting:=false
var _restart:=false
var _shown:=Transform3D.IDENTITY
var _shown_fov:=.0
var _glass: Glass

func facing(cam: Follow) -> Vector3:
    # E uses the same walking direction as movement and the prompt, even
    # when the camera is still leaving a neighbouring machine.
    return -_walk.basis.z if _phase==OUT else -cam.global_basis.z

func align() -> void:
    if _glass:
        _glass.align()

func _release() -> void:
    if _glass:
        _glass.release()
        _glass=null

func cancel(cam: Follow) -> void:
    _release()
    if _phase==OUT and _mode==cam.mode:
        cam.global_transform=_walk
        cam.fov=_walk_fov
        cam.cull_mask=_walk_mask
    _phase=OFF

func open(cam: Follow,site: String) -> void:
    # Reopening during the pull-back should pick up the shot on screen,
    # while finish() must still have the real on-foot view to restore.
    _restart=_phase==OUT
    var seen:=_shown if _restart and _waiting else cam.global_transform
    var lens:=_shown_fov if _restart and _waiting else cam.fov
    var mask:=cam.cull_mask
    cancel(cam)
    if cam.mode==2 or cam.movement_amount<=.0:
        return
    _vinyl=site.begins_with("vinyl_")
    if not _vinyl and site not in [Arcade.RIDE,Arcade.APPLE,Arcade.NET,Arcade.PIN,Arcade.SHIP,Arcade.DESK,Arcade.KISS]:
        return
    _pin=site in [Arcade.PIN,Arcade.SHIP]
    _meter=site==Arcade.KISS
    _walk=seen
    _walk_fov=lens
    _walk_mask=mask
    _mode=cam.mode
    _first=true
    _phase=IN
    _time=.0

func enter(cam: Follow,dt: float,activity,opening:=false) -> void:
    if _phase==OFF or _phase==OUT:
        return
    if opening and not _first:
        return
    # E runs inside the final walking tick. Take the normal booth framing
    # now so reopening cannot show one stray frame of the wide view.
    if opening and _vinyl:
        activity.booth.frame(activity)
    if not _vinyl and activity is Arcade and activity.console:
        _shoulder(cam,activity)
    if _phase!=IN:
        return
    var changed:=_vinyl and not _first and _device.origin.distance_squared_to(cam.global_position)>.25
    if changed:
        # F or the quiz may select a different listening bar on the way
        # in. Continue from the visible frame, with controls still live.
        _walk=_shown
        _walk_fov=_shown_fov
        _walk_mask=cam.cull_mask
        _restart=true
        _time=.0
    _device=cam.global_transform
    _device_fov=cam.fov
    if _first or not _vinyl:
        # The deck takes the body layers once. Cabinets update them as
        # the view continues from the controls on to the tilted screen.
        _device_mask=cam.cull_mask
    if _first or changed:
        _first=false
        _start(cam)
        if _pin and DisplayServer.get_name()!="headless":
            _glass=Glass.new()
            _glass.mount(activity,cam)
    _time+=dt
    if _time>=_duration or not _bridge(cam,_time/_duration):
        _release()
        cam.cull_mask=_device_mask
        _phase=HELD
    _shown=cam.global_transform
    _shown_fov=cam.fov

func _shoulder(cam: Follow,salon: Arcade) -> void:
    # The original close-up hides the operator while their head is still
    # in the picture. Pass in front of the cheek, keeping the live glass
    # in shot until its switch to the exact, full-resolution HUD plane.
    if salon.zoom<=.0 or not salon.console.tube.visible:
        return
    var u:=clampf(salon.zoom/.77,.0,1.)
    var arc:=4.*u*(1.-u)
    var offset:=cam.global_basis*Vector3(.144,.022,-.108)*arc*arc
    var from:=cam.global_position
    cam.global_position=from+offset.limit_length(cam._clearance(from,from+offset))
    var show:=u<.78
    cam.set_cull_mask_value(11,show)
    cam.set_cull_mask_value(12,show)

func leave(cam: Follow) -> void:
    _release()
    if _phase!=IN and _phase!=HELD:
        return
    # Esc belongs to input, often between physics ticks. Give back the
    # camera immediately, retaining this view for any intervening draw.
    _waiting=true
    _shown=cam.global_transform
    _shown_fov=cam.fov
    _hold.call_deferred(cam,cam.cull_mask)
    if _phase==IN and not _first and not _restart:
        # Reverse a partial approach in place, even halfway through a
        # doorway. Never take a second trip over the player's shoulder.
        _time=_duration-_time
    else:
        _device=cam.global_transform
        _device_fov=cam.fov
        _device_mask=cam.cull_mask
        _time=.0
    _phase=OUT

func restored(cam: Follow) -> void:
    if _phase==OUT:
        _walk=cam.global_transform
        _walk_fov=cam.fov
        _walk_mask=cam.cull_mask

func _hold(cam: Follow,mask: int) -> void:
    if _phase==OUT and _waiting and is_instance_valid(cam) and cam.mode==_mode:
        cam.global_transform=_shown
        cam.fov=_shown_fov
        cam.cull_mask=mask

func back(cam: Follow,dt: float) -> void:
    if _phase!=OUT:
        return
    _waiting=false
    if cam.mode!=_mode or cam.movement_amount<=.0 or cam.target.state!="foot" or cam.focus_weight>.0:
        _phase=OFF
        return
    # Follow already ran, including its world collision sweep and the
    # player's current mouse/stick input. Never steer back to a saved yaw.
    _walk=cam.global_transform
    _walk_mask=cam.cull_mask
    if _time==.0:
        _start(cam)
    _time+=dt
    if _time>=_duration or not _bridge(cam,1.-_time/_duration):
        _phase=OFF

func _start(cam: Follow) -> void:
    var span:=_walk.origin.distance_to(_device.origin)
    _arc=wrapf(_walk.basis.get_euler().y-_device.basis.get_euler().y,-PI,PI)
    _duration=maxf(clampf(.285+.059*span,.29,.69),.23+.16*absf(_arc))
    _side=.0 if _device_mask&(1<<10) else (.186 if _vinyl else .45)
    _overhead=_pin and _device.basis.z.y>.72 and span>.85
    _corner=_overhead or cam._clearance(_walk.origin,_device.origin)+.001<span

func _bend(cam: Follow,dolly: float) -> Vector3:
    # A doorway may separate an off-axis shoulder camera from the deck.
    # Follow the player's own line through the opening instead of cutting
    # the corner. The first leg is the regular camera arm in reverse.
    var anchor:=cam._anchor+Vector3.UP*cam._eye
    var pivot:=anchor
    if _overhead:
        # Clear the lintel before climbing above the playfield, passing
        # over the right shoulder and keeping the flippers in sight.
        var offset:=_device.basis.x*.63+Vector3.UP*(2.14-cam._eye)
        pivot+=offset.limit_length(cam._clearance(pivot,pivot+offset))
    var length:=pivot.distance_to(_walk.origin)
    var right:=pivot.distance_to(_device.origin)
    var along:=dolly*(length+right)
    var radius:=minf(.52,minf(length,right)*.7)
    var eye:=Vector3.ZERO
    if absf(along-length)<radius:
        var u:=.5+.5*(along-length)/radius
        var a:=pivot.move_toward(_walk.origin,radius)
        var b:=pivot.move_toward(_device.origin,radius)
        eye=a.lerp(pivot,u).lerp(pivot.lerp(b,u),u)
    elif along<length:
        var u:=along/length
        var straight:=_walk.origin.lerp(anchor,u)
        eye=straight+(pivot-anchor)*smoothstep(.38,1.,u)
        # A nearby jamb can skim the raised arm. Give up the lateral
        # offset before shortening the lens by the depth of the wall.
        if _overhead and cam._clearance(anchor,eye)+.001<eye.distance_to(anchor):
            var clear:=straight
            for i in 4:
                var test:=clear.lerp(eye,.5)
                if cam._clearance(anchor,test)+.001<test.distance_to(anchor):
                    eye=test
                else:
                    clear=test
            eye=clear
    else:
        eye=pivot.move_toward(_device.origin,along-length)
    if _overhead:
        var arm:=eye-anchor
        eye=anchor+arm.limit_length(cam._clearance(anchor,eye))
    return eye

func _bridge(cam: Follow,t: float) -> bool:
    var span:=_walk.origin.distance_to(_device.origin)
    if span<.035:
        return false
    var k:=smoothstep(.0,1.,t)
    # Spend more time in the final metre where perspective changes most.
    var dolly:=k+.65*k*(1.-k)
    var eye:=_walk.origin.lerp(_device.origin,dolly)
    var wing:=6.75*k*k*(1.-k)
    eye+=(_device.basis.x*_side+Vector3.UP*.145)*wing*minf(1.,span*.7)
    if _meter:
        eye+=_device.basis.x*(.52*k*wing)
    if _corner or cam._clearance(_walk.origin,eye)+.001<_walk.origin.distance_to(eye):
        _corner=true
        eye=_bend(cam,dolly)
    # Track one continuous yaw even when the player drags the mouse past
    # the opposite heading in the middle of the return.
    var far_angles:=_walk.basis.get_euler()
    var near_angles:=_device.basis.get_euler()
    _arc+=wrapf(far_angles.y-near_angles.y-_arc,-PI,PI)
    var angles:=far_angles.lerp(near_angles,k)
    angles.y=near_angles.y+_arc*(1.-k)
    var frame:=Basis.from_euler(angles)
    var focus:=smoothstep(.27,.79,_walk.basis.z.dot(_device.basis.z))
    if _overhead:
        # As the lens becomes nearly vertical, track only the pitch.
        # A full look_at would swivel around the playfield's normal.
        var aim:=_device.origin-_device.basis.z*1.54
        var pitch:=asin(clampf(eye.direction_to(aim).y,-1.,1.))
        angles.x=lerpf(angles.x,pitch,.78*sin(k*PI))
        frame=Basis.from_euler(angles)
    elif focus>.0:
        # Lead with the eyes. Frame the screen or the record, keeping the
        # line of sight on the same part of the room throughout the arc.
        var aim:=_device.origin-_device.basis.z*(.78 if _vinyl else .94)
        var ahead:=_walk.origin-_walk.basis.z*_walk.origin.distance_to(aim)
        var gaze:=eye.direction_to(ahead.lerp(aim,k))
        var lead:=smoothstep(.25,.78,gaze.dot(-frame.z))
        if lead>.0:
            frame=frame.slerp(Basis.looking_at(gaze),(.12 if _meter else .74)*focus*lead)
    cam.global_transform=Transform3D(frame,eye)
    cam.fov=lerpf(_walk_fov,_device_fov,k)
    var head:=cam.target.avatar.joint("Head")+Vector3.UP*.09
    var show:=eye.distance_squared_to(head)>.325*.325 and k<(.80 if _meter else .99)
    cam.cull_mask=_walk_mask if show else _device_mask
    if eye.distance_squared_to(head)<.23*.23:
        cam.set_cull_mask_value(11,false)
        cam.set_cull_mask_value(12,false)
    return true
