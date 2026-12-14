extends Node3D
## A temporary, post-locomotion pose. The player owns movement, the feet,
## clip history, wardrobe, hair and facial expression throughout.
const Actor=preload("res://humans/swimmer.gd")
const Arm=preload("res://telefon/griff_hand.gd")
const Case=preload("res://telefon/griff_geraet.gd")
const STROKES:=[.0,.163,.311,.438,.583,.758,.896,1.053]
const FACE:=[&"expression",&"vergence",&"mimic",&"head_frame"]
var device
var amount:=.0
var frame:=Transform3D.IDENTITY
var actor:Actor
var right:Arm
var left:Arm
var phone:Case
var _source:Array[Transform3D]=[]
var _features:Array=[]
var _squint:=.0
var _stamp:=-1.
var _applied:=Transform3D.IDENTITY
var _phase:=.0
var _walking:=.0
var _time:=.0
var _support:=.0
var _brace:=.0
var _engaged:=.0
var _two_hands:=.0
var _thread:=false
var _typing:=.0
var _tap:=.0
var _r_pad:=Vector3.INF
var _l_pad:=Vector3.INF
var _scroll:=.0
var _sign:=1.
var lift:=.0
var _swing:=.0
var _heading:=.0
var _road:=.0
var _glance:=.0
var _next:=1.51
var _scan:=Vector2.ZERO
var _eye:=Vector2.ZERO
var _focus:=.0
var _down:=.0
var _roll:=.0
var _base:=Vector3.INF
var _slim:=false
var _turn:=.0

func setup(handy) -> void:
    name="Handygriff"
    device=handy
    hide()

func key(k:Key) -> void:
    if not device.active: return
    if k in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
        _scroll=.355
        _sign=1. if k in [KEY_PAGEDOWN,KEY_DOWN,KEY_RIGHT] else -1.
        _engaged=.53
    elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_BACKSPACE,KEY_ESCAPE] or k>=KEY_0 and k<=KEY_9:
        if device.page==device.Page.THREAD and k not in [KEY_ESCAPE,KEY_BACKSPACE]:
            _typing=STROKES.back()
        _tap=.231
        _engaged=.65

func _bind(h:Actor) -> void:
    actor=h
    right=Arm.new(h,true)
    left=Arm.new(h,false)
    _slim=h.person_id=="jessi"
    _heading=h.rotation.y
    if not phone:
        phone=Case.new()
        add_child(phone)
        phone.setup(device)

func _publish() -> void:
    for j in range(1,actor.slots.LeftUpLeg):
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,actor.matrices[j]*actor.model.inverse[j])

func _restore() -> void:
    # A reset can arrive either side of Player.advance, or after a body
    # swap. Never publish an old walking sample over a new activity.
    if not is_instance_valid(actor) or _source.is_empty() or _stamp!=actor.clock: return
    if not actor.matrices[right.wrist].is_equal_approx(_applied): return
    for j in range(1,actor.slots.LeftUpLeg): actor.matrices[j]=_source[j]
    if not _features.is_empty() and actor.parts.has("face"):
        var face:MeshInstance3D=actor.parts.face
        for i in FACE.size():
            face.set_instance_shader_parameter(FACE[i],_features[i])
        face.set_blend_shape_value(4,_squint)
    _publish()

func reset(soft:=false) -> void:
    _engaged=.0
    _typing=.0
    _two_hands=.0
    _thread=false
    _scroll=.0
    _tap=.0
    if soft and _phase>.0: return
    _restore()
    hide()
    _source.clear()
    _features.clear()
    actor=null
    right=null
    left=null
    _stamp=-1.
    _phase=.0
    lift=.0
    amount=.0
    _time=.0
    _walking=.0
    _brace=.0
    _support=.0
    _swing=.0
    _r_pad=Vector3.INF
    _l_pad=Vector3.INF
    _road=.0
    _glance=.0
    _next=1.51
    _scan=Vector2.ZERO
    _eye=Vector2.ZERO
    _focus=.0
    _down=.0
    _roll=.0
    _base=Vector3.INF
    _turn=.0

func tick(dt:float) -> void:
    if not device.active and _phase<=.0: return
    var player=device.game.player
    var h:Actor=player.avatar
    if not is_instance_valid(h) or player.state!="foot" or h.lock_pose or h.impact_pose or h.climbing or h.water_blend>.001 or (h.stage_prop and h.stage_prop.selected>=0):
        reset()
        return
    if actor!=h:
        if _phase>.0: reset()
        if not device.active: return
        _bind(h)
    _restore()
    var step:=clampf(dt,.0,.10)
    _phase=move_toward(_phase,1. if device.active else .0,step/(.63 if device.active else .48+.26*_support))
    if _phase<=.0:
        reset()
        return
    _source.assign(h.matrices)
    _stamp=h.clock
    _time+=step
    amount=smoothstep(.0,.32,_phase)
    _motion(step,player.pace)
    _body()
    _hold(step)
    _look(step)
    _applied=h.matrices[right.wrist]
    _publish()

func _motion(dt:float,speed:float) -> void:
    _walking=lerpf(_walking,smoothstep(.13,1.28,speed),1.-exp(-dt*7.9))
    var rotation_rate:=angle_difference(_heading,actor.rotation.y)/maxf(.001,dt)
    _heading=actor.rotation.y
    _turn=lerpf(_turn,clampf(rotation_rate*.18,-1.,1.),1.-exp(-dt*10.))
    var ready:=smoothstep(.72,.99,_phase)
    _engaged=maxf(.0,_engaged-dt)
    _glance=maxf(.0,_glance-dt)
    _next-=dt*_walking
    if _next<=.0:
        _glance=.46+.115*sin(_time*2.23)
        _next=2.15+.52*cos(3.87*_time)
    if absf(_turn)>.38: _glance=maxf(_glance,.23)
    var ahead:=_glance>.0 and (_engaged<=.0 or absf(_turn)>.42)
    _road=move_toward(_road,1. if ahead else .0,dt*(8.8 if ahead else 6.5))
    _down=lerpf(_down,_road,1.-exp(-dt*10.))
    if ready>.87:
        _scroll=maxf(.0,_scroll-dt)
        _tap=maxf(.0,_tap-dt)
        if _brace>.95: _typing=maxf(.0,_typing-dt)
    # The free hand joins to answer, lingers, then falls back into the
    # gait for long reads. Withdraw it first when putting the phone away.
    var conversation:bool=device.active and device.page==device.Page.THREAD
    if conversation and not _thread: _two_hands=2.14
    if not conversation and _thread: _typing=.0
    _thread=conversation
    _two_hands=maxf(1.05 if _typing>.0 else .0,_two_hands-dt)
    var compose:bool=device.active and (conversation or _typing>.0) and _two_hands>.0 and not actor.left_loaded and _phase>.54
    _support=move_toward(_support,1. if compose else .0,dt/(.516 if compose else .462))
    _brace=smoothstep(.0,1.,minf(_support,(_phase-.216)/.784))
    _swing=lerpf(_swing,_brace,1.-exp(-dt*15.))
    var chest:=actor.matrices[3].origin
    if not _base.is_finite(): _base=chest
    # Absorb some of the recorded heel-strike bounce at the elbows.
    _base=_base.lerp(chest,1.-exp(-dt*12.6))
    _base=chest+(_base-chest).limit_length(.037)

func _body() -> void:
    var w:=smoothstep(.11,.91,_phase)
    var breath:=sin(_time*2.23+(.37 if _slim else 1.))
    var bend:=(.088+.013*breath-.029*_walking-.046*_down)*w
    var p:=actor.matrices
    # Reading stays just to the right of the sternum. When the second
    # hand joins, turn the ribcage with it, leaving the hips on course.
    var forward:=p[3].basis*actor.model.inverse[3].basis.z
    var torso:=clampf(angle_difference(atan2(forward.x,forward.z),-.378),-.49,.04)
    var swing:=(lerpf(-.081,torso,_swing)+.022*_turn)*w
    # Distribute the forward bend through all three spine joints. Feet,
    # hip and root motion stay exactly on the underlying locomotion pose.
    for i in range(1,4):
        var pivot:=p[i].origin
        var twist:=Basis.from_euler(Vector3(bend/3.,swing/3.,(.017-.012*_swing)*w/3.))
        for j in range(i,actor.slots.LeftUpLeg):
            p[j]=Transform3D(twist*p[j].basis,pivot+twist*(p[j].origin-pivot))

func _hold(dt:float) -> void:
    lift=smoothstep(.27,1.,_phase)
    var reach:=sin(lift*PI)
    var stride:=_walking*sin(TAU*actor.elapsed/actor.current.duration)
    var tremor:=sin(2.31*_time)+.25*sin(5.96*_time)
    var touch:=_digits(dt)
    var near:=.232 if _slim else .277+.037*_walking
    var offset:=lerpf(near,.186 if _slim else .232,_swing)+.009*tremor+.007*stride
    var level:=(.018 if _slim else .042)+.008*tremor-.018*_walking+.024*_swing-.037*_down
    var target:=_base+Vector3(-offset+.039*_turn,level,(.437 if _slim else .449)-.049*_swing-.006*stride-.013*_turn*_turn)
    target.y+=.004*sin(3.05*_time)-.0027*touch
    var hip:=actor.matrices[0].origin
    # At pocket height the fingers still point down. Roll the palm
    # forward as the elbow bends, keeping the wrist near neutral.
    var fingers:=Vector3(.013,-.94,.34).normalized()
    var index:=Vector3(.016,.23,1.).slide(fingers).normalized()
    var draw:=Basis(index,fingers.cross(index),fingers)*right.palm_basis.transposed()
    var wrist:=hip+Vector3(-.233 if _slim else -.258,.044,.104)
    var pocket:=wrist-draw*right.grip.origin
    var carrier:=pocket.lerp(target,lift)+Vector3(-.055,.012,.081)*reach
    var tilt:=(.376 if _slim else .422)+.031*_walking+.031*tremor+.012*stride+.016*touch
    var heading:=lerpf(-.506 if _slim else -.578,-.49,_swing)+.034*_turn
    var roll:=(.091 if _slim else .06)*(1.-_swing)+.026*sin(3.3*_time)-.016*stride
    var read:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,PI)*Basis(Vector3.BACK,roll)
    frame=Transform3D(draw.slerp(read,1.-(1.-lift)*(1.-.56*lift)),carrier)
    right.pose(actor,frame,amount)
    # Exact attachment even if the current walk frame saturated the reach.
    frame=actor.matrices[right.wrist]*right.grip.affine_inverse()
    left.pose(actor,frame,_brace)
    global_transform=actor.global_transform*frame
    var reveal:=smoothstep(.277,.46,_phase)
    visible=reveal>.0
    if visible: phone.illuminate(device,dt,reveal,smoothstep(.39,.66,_phase))

func _digits(dt:float) -> float:
    var s:=1.-_scroll/.355
    var slide:=smoothstep(.0,.267,s)*(1.-smoothstep(.73,1.,s))
    var travel:=_sign*slide*(smoothstep(.28,.74,s)-.5)
    var hit:=sin(PI*smoothstep(.0,.231,_tap))
    var tap:=maxf(hit,slide)
    # Alternate thumbs with unequal intervals and a brief, flat contact
    # at each key. Let the moving pad settle before the next thumb lands.
    var rhythm:float=STROKES.back()-_typing
    var beat:=0
    while beat<STROKES.size()-2 and rhythm>=STROKES[beat+1]: beat+=1
    var u:=inverse_lerp(STROKES[beat],STROKES[beat+1],rhythm)
    var press:=smoothstep(.0,.43,u)*(1.-smoothstep(.55,1.,u))
    var r:=maxf(tap,press if beat%2==0 else .0)
    var l:=press if beat%2==1 else .0
    var rest:=sin(3.51*_time)
    var y:=-.037+.003*rest+.031*travel
    var rp:=Vector3(.031-(.007 if _slim else .004)*r+.001*rest,y-.007*r*_brace,.027-r*(.0168 if _slim else .0134))
    var lp:=Vector3(-.023+.005*l,-.019-.013*l+.002*rest,.026-l*(.016 if _slim else .0114))
    if _typing>.0:
        var row:float=[.005,.0,-.006,.007,.003,-.003,-.004][beat]
        if beat%2==0:
            rp.y+=row*press
            rp.x+=.0017*press*cos(2.31*beat)
        else:
            lp.y+=row*press
            lp.x+=.0033*press*cos(2.31*beat)
    # A new keystroke can reverse a swipe while the pad is still down.
    _r_pad=_r_pad.move_toward(rp,.36*dt) if _r_pad.is_finite() else rp
    _l_pad=_l_pad.move_toward(lp,.36*dt) if _l_pad.is_finite() else lp
    right.thumb(_r_pad)
    left.thumb(_l_pad)
    return maxf(r,l)

func _look(dt:float) -> void:
    var p:=actor.matrices
    var eye:=p[5]*actor.model.eye_center
    var screen:=frame.origin
    var delta:=screen-eye
    var page:=_time*2.84+.24*sin(_time*4.06)
    var s:=floorf(page)
    # Read in short fixations. On input the eyes jump to the selected
    # row or icon, using the HUD's unscaled touch rectangles. The actual
    # hit list is never edited here.
    var pick:=Vector2(.018*sin(2.86*s),.024*cos(3.77*s))
    if _typing>.0:
        pick=Vector2(.015*sin(17.2*_time),-.026)
    elif _engaged>.0:
        if _scroll>.0: pick.y+=.016*_sign
        for hit in device.panel.rects:
            if hit[1]==device.selected:
                var centre:Vector2=hit[0].get_center()
                var target:=(centre/Vector2(310.,590.)-Vector2(.5,.5))*Vector2(.078,-.156)
                pick=pick.lerp(target,.89*smoothstep(.0,.13,_engaged))
                break
    _scan=_scan.lerp(pick,1.-exp(-dt*46.))
    var w:=smoothstep(.21,.89,_phase)
    var head:=(p[5].basis*actor.model.inverse[5].basis).orthonormalized()
    var here:=atan2(head.z.x,head.z.z)
    var yaw:=lerpf(clampf(atan2(delta.x,delta.z)*.78,-.59,.48),_turn*.29,_down)
    var pitch:=lerpf(clampf(-asin(delta.normalized().y)-.195,.17,.676),.119,_down)
    _roll=lerpf(_roll,(.055-.044*_brace+.018*sin(_time*2.29))*(1.-_down),1.-exp(-dt*6.2))
    var swivel:=Basis.from_euler(Vector3((pitch+asin(clampf(head.z.y,-1.,1.)))*w,here+angle_difference(here,yaw)*w,_roll*w))*Basis(Vector3.UP,-here)
    var neck:=Basis(Quaternion.IDENTITY.slerp(swivel.get_rotation_quaternion(),.44))
    p[4].basis=neck*p[4].basis
    p[5].origin=p[4].origin+neck*(p[5].origin-p[4].origin)
    p[5].basis=swivel*p[5].basis
    var view:=(p[5].basis*actor.model.inverse[5].basis).orthonormalized()
    eye=p[5]*actor.model.eye_center
    var ray:=frame*Vector3(_scan.x,_scan.y,.005)-eye
    var street:=Vector3(_turn*.38,-.067,1.).normalized()
    var gaze:=view.transposed()*ray.normalized().slerp(street,_road)
    var aim:=Vector2(atan2(gaze.x,gaze.z),-asin(clampf(gaze.y,-1.,1.))).limit_length(.385)
    _eye=_eye.lerp(aim,1.-exp(-dt*44.))
    _focus=lerpf(_focus,atan2(actor.model.eye_span*.5,maxf(.24,ray.length()))*(1.-_road),1.-exp(-dt*24.))
    _features.clear()
    if not actor.parts.has("face"): return
    var face:MeshInstance3D=actor.parts.face
    for field in FACE:
        var value=face.get_instance_shader_parameter(field)
        if value==null:
            _features.clear()
            return
        _features.append(value)
    _squint=face.get_blend_shape_value(4)
    var expression:Vector4=_features[0]
    var mimic:Vector4=_features[2]
    var eyes:=smoothstep(.16,.68,_phase)
    var focus:=Vector2(expression.x,expression.y).lerp(_eye,eyes)
    expression.x=focus.x
    expression.y=focus.y
    mimic.z+=eyes*.105*smoothstep(.0,.22,_eye.y)*(1.-expression.z)
    var q:=view.get_rotation_quaternion()
    face.set_instance_shader_parameter("expression",expression)
    face.set_instance_shader_parameter("vergence",lerpf(_features[1],_focus,eyes))
    face.set_instance_shader_parameter("mimic",mimic)
    face.set_instance_shader_parameter("head_frame",Vector4(q.x,q.y,q.z,q.w))
    face.set_blend_shape_value(4,mimic.z)
