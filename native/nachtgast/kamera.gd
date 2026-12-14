extends RefCounted
## Blocking in the apartment's own coordinate system. Never move a body
## across the room to accommodate a shot. Preserve the walking lens exactly.
const ORIGIN:=preload("res://wohnung/wohnung.gd").ORIGIN
var choice:=0
var _owns:=false
var _before:Transform3D
var _fov:=.0
var _mask:=0
var _attributes:CameraAttributes
var _lens:CameraAttributesPractical
var _shot:=""
var _at:=Vector3.ZERO
var _eye:=Vector3.ZERO
var _focal:=.0
var _side:=.0

func release(cam:Camera3D) -> void:
    if _owns:
        cam.global_transform=_before
        cam.cull_mask=_mask
        cam.fov=_fov
        cam.attributes=_attributes
        cam.reset_physics_interpolation()
    _owns=false
    _shot=""
    _side=.0

func _take(cam:Camera3D,quality:int) -> void:
    if _owns: return
    _owns=true
    _mask=cam.cull_mask
    _before=cam.global_transform
    _fov=cam.fov
    _attributes=cam.attributes
    if quality>=2 and not _lens:
        _lens=CameraAttributesPractical.new()
        _lens.dof_blur_far_enabled=true
        _lens.dof_blur_amount=.053
        _lens.dof_blur_far_transition=6.57

func _clear(cam,from:Vector3,to:Vector3) -> float:
    return cam._clearance(from,to) if cam.has_method("_clearance") else from.distance_to(to)

func update(scene,dt:float) -> void:
    var app=scene.game
    var cam=app.camera
    var mode:String=scene.mode
    var guest=scene.actor
    var mov:float=clampf(cam.movement_amount,.0,1.)
    if mode in ["contacts","invite"] or (mode=="arrival" and scene.journey=="call"):
        _take(cam,app.quality)
        cam.set_cull_mask_value(11,false)
        cam.set_cull_mask_value(12,false)
        cam.set_cull_mask_value(16,false)
        cam.look_at_from_position(ORIGIN+Vector3(4.81,1.56,6.14),ORIGIN+Vector3(-.84,1.35,12.84))
        cam.fov=51.
        cam.attributes=_attributes
        _shot="messages"
        return
    if not guest or mode=="where" or (mode!="private" and (choice==2 or mov<=.0)):
        release(cam)
        return
    _take(cam,app.quality)
    var host=app.player.avatar
    var g:Vector3=guest.eyes_world()
    var h:Vector3=host.eyes_world()
    var axis:Vector3=host.global_position-guest.global_position
    axis.y=.0
    if axis.length_squared()<.001: axis=Vector3.FORWARD
    axis=axis.normalized()
    var across:=Vector3.UP.cross(axis)
    var centre:=g.lerp(h,.5)-Vector3.UP*.175
    var beat:float=scene.elapsed
    var osc:float=scene.life*.43
    var frame:="face"
    var see_host:=false
    var lens:=31.9
    var aim:=g-Vector3.UP*.125
    var eye:=g+axis*1.24
    var focus:=true
    if mode=="arrival":
        frame="arrival"
        var entrance:float=smoothstep(.86,4.12,beat)*mov
        var ad:float=1. if guest.position.x<.0 else -1.
        eye=ORIGIN+Vector3(ad*(.37+entrance*1.39),1.35+.119*entrance,6.51+entrance*.49)
        aim=ORIGIN+Vector3(.0,1.14,2.52)
        aim=aim.lerp(g-Vector3.UP*.251,smoothstep(.87,2.77,beat))
        lens=29.2+entrance*7.9
        focus=false
    elif mode=="private":
        frame="window"
        focus=false
        var p:=smoothstep(.0,5.2,beat)*mov
        eye=ORIGIN+Vector3(10.43+.164*p,1.66,9.25)
        aim=eye+Vector3(.911,-.257+.041*p,.426)
        lens=35.4-p*3.1
    else:
        if _side==.0:
            var dir:=1. if across.z<.0 else -1.
            var av:=_clear(cam,centre,centre+across*dir*2.08)
            var bv:=_clear(cam,centre,centre-across*dir*2.08)
            _side=-dir if bv>av+.33 else dir
        across*=_side
        var close:bool=scene.book.page in ["flirt","ask","after","consent","again"]
        var clink:bool=mode in ["toast","play","input","wait"]
        var touch:bool=scene.book.page=="hand" and beat<2.8
        var wide:bool=choice==1 or touch or clink or (mode=="talk" and scene.book.page in ["story","glasses","menu"] and not scene.hands.holding)
        if mode=="kiss":
            frame="kiss"
            var lean:=smoothstep(.04,1.47,beat)*(1.-smoothstep(2.07,3.01,beat))
            var up:=Vector3.UP
            aim=g-up*.042
            eye=g+axis*(.876-.41*lean)+across*(.18-.117*lean)+up*(.018-.049*lean)
            lens=28.7
        elif wide:
            frame="pair"
            see_host=true
            var headroom:float=.15 if not clink else .22
            var drop:float=.0
            if touch: drop=.115
            var separation:=g.distance_to(h)
            var ratio:float=clampf(cam.get_viewport().get_visible_rect().size.aspect(),.78,2.3)
            var dist:=maxf(1.81,(separation+.735)/(ratio*.62))
            aim=centre+Vector3.UP*(.175-headroom-drop)
            eye=centre+across*dist+axis*.21+Vector3.UP*(.125+.045*sin(osc)*mov+drop)
            lens=34.81
            var clearance:=_clear(cam,aim,eye)
            if clearance<eye.distance_to(aim)-.07:
                if clearance>1.16:
                    eye=aim.move_toward(eye,clearance)
                    lens=minf(58.,lens*dist/clearance)
                else:
                    frame="face"
                    see_host=false
        if frame=="face":
            var range_:=1.04 if close else 1.28
            var oblique:=.208 if close else .39
            if scene.hands.serving: range_+=.174
            var sway:=.046*sin(osc)*mov
            var tilt:=.036 if close else .091
            aim=g-Vector3.UP*(.076 if close else .119)-across*.045
            eye=g+axis*(range_+sway)+across*(oblique+.035*cos(osc)*mov)+Vector3.UP*tilt
            lens=27.8 if close else 32.7
            var available:=_clear(cam,aim,eye)
            if available<eye.distance_to(aim)-.07:
                var length:=eye.distance_to(aim)
                eye=aim.move_toward(eye,maxf(.41,available))
                lens=minf(60.,lens*length/maxf(.41,available))
    if _shot!=frame:
        _shot=frame
        _eye=eye
        _at=aim
        _focal=lens
    else:
        # Keep the look alive without transmitting every nod to the lens.
        var follow:=1.-exp(-dt*(9.6 if mode in ["arrival","kiss"] else 4.3))
        _eye=_eye.lerp(eye,follow)
        _at=_at.lerp(aim,follow)
        _focal=lerpf(_focal,lens,follow)
    cam.set_cull_mask_value(11,see_host)
    cam.set_cull_mask_value(12,see_host)
    cam.set_cull_mask_value(16,mode!="private")
    cam.look_at_from_position(_eye,_at)
    cam.fov=_focal
    if _lens and app.quality>=2 and focus:
        _lens.dof_blur_far_distance=_eye.distance_to(_at)+(.47 if see_host else .172)
        cam.attributes=_lens
    else:
        cam.attributes=_attributes
