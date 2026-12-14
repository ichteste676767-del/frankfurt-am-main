extends RefCounted
## The physics capsule stays where the action was offered. The live,
## skinned player is registered to the shop furniture for the shot.
const Soles=preload("res://world/tram_schuhe.gd")
const Actor=preload("res://humans/human.gd")
var stage:=Transform3D.IDENTITY
var seated:=false
var booth:=false
var staged:=false
var actor: Actor
var _prior:=Transform3D.IDENTITY
var _gaze:=Vector3.INF
var _face:=Vector4.ZERO
var _locked:=false
var _shoe:=.0
var _turn:=.0
var _heading:=.0
var _finish_step:=.0
var _original:=""
var _elapsed:=.0
var _rate:=1.
var _seat_phase:=.0

func locate(spot: Dictionary,salon: bool,fitting: bool) -> void:
    seated=salon
    booth=fitting
    # +Z looks into the hairdresser's mirror. At Nachtfalter we want
    # the front of the jacket and the reflection of its back together.
    stage=Transform3D(Basis(Vector3.UP,spot.yaw+(.0 if salon or fitting else PI)),spot.point)
    if fitting:
        stage.origin.y+=.023
    elif not salon:
        stage=stage.translated_local(Vector3(-.115,.0,.27))

func take(player) -> void:
    staged=true
    actor=player.avatar
    _prior=actor.transform
    _gaze=actor.attention
    _face=Vector4(actor.smile,actor.look_yaw,actor.look_pitch,actor.lean)
    _locked=actor.lock_pose
    _finish_step=actor.finish_step
    _original=actor.clip
    _elapsed=actor.elapsed
    _rate=actor.rate
    _shoe=.014 if player.subject=="jessi" else .0
    player.velocity=Vector3.ZERO
    player.pace=.0
    actor.lean=.0
    actor.finish_step=.0
    actor.lock_pose=false
    actor.global_transform=stage
    Soles.prepare(actor)
    if actor.hold:
        actor.hold.reset()
    if actor.stand:
        actor.stand.clear()
    actor.body_motion.prepare(.0,Vector3.ZERO,.0,Vector3.ZERO,false,false)
    actor.body_motion.jump.prepare(false,false,.0,.0)
    if seated:
        # Enter the take at the transfer onto the foot plate. The two
        # recordings reach the leather at different times in the clip.
        _seat_phase=.468 if player.subject=="jessi" else .356
        actor.play("sit_down",.0,1.,true)
    else:
        actor.play("stand",.0,.88,true)
        actor.elapsed=.76

func animate(dt: float,t: float,changed: float,booked: float,angle: float,zoom: float,heading: float) -> void:
    var react:=sin(PI*smoothstep(.07,1.31,changed))
    var pleased:=sin(PI*smoothstep(.0,2.4,booked))
    # The eyes find the mirror first. A small delayed head turn reveals
    # the hairline, without following a camera all the way behind us.
    var looking:=sin(angle)*(.24 if seated else .47)
    _turn=lerpf(_turn,looking,1.-exp(-dt*3.1))
    var x:=_turn+.16*sin(1.27*t)+.087*sin(.71*t+.76)+.25*react
    var y:=.84 if seated else actor.height-.113
    y+=.041*cos(t*1.35)-react*(.081 if seated else .52)-.156*sin(TAU*smoothstep(.04,.81,booked))
    var facing:=stage.basis*Basis(Vector3.UP,heading)
    actor.attention=stage.origin+facing*Vector3(x,y,1.69)
    actor.smile=.074+.15*react+.42*pleased
    if seated:
        if t<.79:
            actor.lock_pose=true
            actor.elapsed=(_seat_phase+.27*t/.79)*actor.duration()
        else:
            actor.lock_pose=false
            actor.play("sit",.36,.87)
    else:
        var speed:=angle_difference(_heading,heading)/maxf(dt,.001) if t>dt else .0
        _heading=heading
        # Always solve the feet from the fixed shop floor. Feeding the
        # previous frame's sole correction back into the street probes
        # progressively bends both knees during a tight on-the-spot turn.
        actor.global_transform=Transform3D(facing,stage.origin)
        # The same motion bank and foot locks that drive a turn on the
        # street, with the showroom pose retained above the pelvis.
        actor.locomotion(dt,Vector3.ZERO,speed,Vector3.ZERO,true)
        actor.finish_step=1.
        actor.body_motion.prepare(dt,Vector3.ZERO,speed,Vector3.ZERO,true,false)
        # A short change of weight on trying on a piece, then clear the
        # arms so the pattern on the jacket is readable again.
        # Keep the gesture through rapid colour comparisons instead of
        # restarting the transition on every tap.
        var showing:=(changed>.24 or actor.clip=="hands_hips") and changed<3.12 and zoom<.78
        actor.play("hands_hips" if showing else "stand",.63,.88)
    actor.advance(dt)
    if seated:
        var settle:=1.-smoothstep(.0,.45,t)
        var give:=.006*sin(PI*smoothstep(.33,.63,t))
        var hip:=stage*Vector3(.0,.136+.125*settle-give,.046+.128*settle)
        actor.global_position=hip-actor.global_basis*actor.matrices[0].origin
        Soles.ground(actor,stage.origin.y-.390+_shoe-actor.global_position.y)
    elif actor.hold:
        var low:=minf(actor.hold.sole_y(actor.matrices,0),actor.hold.sole_y(actor.matrices,1))
        actor.global_position.y=stage.origin.y-low
        Soles.ground(actor,low,1.-actor.hold.weight)

func release(player) -> void:
    actor.transform=_prior
    actor.attention=_gaze
    actor.smile=_face.x
    actor.look_yaw=_face.y
    actor.look_pitch=_face.z
    actor.lean=_face.w
    actor.lock_pose=_locked
    actor.finish_step=_finish_step
    if actor.hold:
        actor.hold.reset()
    if actor.stand:
        actor.stand.clear()
    actor.body_motion.prepare(.0,Vector3.ZERO,.0,Vector3.ZERO,false,false)
    actor.body_motion.jacket.rest(actor.parts.body)
    if player.social_lock>.0 or _locked:
        actor.play(_original,.0,_rate,true)
        actor.elapsed=_elapsed
    else:
        actor.play("stand",.0,1.,true)
    actor.advance(.001)
    actor.reset_physics_interpolation()
