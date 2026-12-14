extends RefCounted

## Physical response of the playable body in the local +Z forward / +X
## left frame. Capture already supplies the gait. Use actual acceleration,
## the remaining steering angle and the two moving ankles for the changes
## the player can make between the recorded steps.
var ready:=false
var ground_contact:=preload("res://humans/tritt.gd").new()
var jacket:=preload("res://humans/jacke.gd").new()
var jump:=preload("res://humans/sprung.gd").new()
const Hands=preload("res://humans/handspiel.gd")
var hands: Hands
var _weight:=.0
var _history:=Vector3.ZERO
var _drive:=.0
var _bank:=.0
var _turn:=.0
var _speed:=.0
var _stride:=.0
var _breath:=.0
var _exertion:=.0
var _dt:=.0
var _swing:=.0
var _watch:=.0
var _personal:=1.
var _front:Vector3
var _last_look:=INF
var _spin:=.0
var free_step:=false

func _init(actor) -> void:
    _personal=.82 if actor.person_id=="jessi" else 1.
    ground_contact.curve.transfer=.014 if actor.person_id=="jessi" else .010
    _front=actor.model.inverse[actor.slots.Head].basis.z.normalized()
    if actor.person_id in ["jessi","kaan"] and not actor._arm_offset.is_empty():
        hands=Hands.new(actor)

func prepare(dt: float,measured: Vector3,yaw_rate: float,wish: Vector3,ground: bool,fixed_view: bool,playing:=false) -> void:
    _dt=dt
    _spin=yaw_rate*dt
    free_step=playing and ground and not fixed_view
    if not free_step:
        if hands and not playing: hands.clear()
        ground_contact.curve.clear()
        _last_look=INF
    ready=ground
    measured.y=.0
    if not ground:
        ground_contact.clear()
        _weight=.0
        _turn=.0
        _bank=.0
        _drive=.0
        _stride=.0
        _watch=.0
        _swing=.0
        _history=measured
        _speed=measured.length()
        return
    _weight=move_toward(_weight,1.,dt*7.2)
    var speed:=measured.length()
    _speed=lerpf(_speed,speed,1.-exp(-dt*11.))
    # Express both velocities in the current frame. The steering input
    # alone cannot tell a running turn from rotating on the spot.
    _history=_history.rotated(Vector3.UP,-yaw_rate*dt)
    var change:=measured-_history
    _history=_history.lerp(measured,1.-exp(-dt*5.7))
    var lead:=.0
    if wish.length_squared()>.14 and not fixed_view:
        lead=atan2(wish.x,wish.z)
        if absf(lead)>2.43 and absf(yaw_rate)>.1:
            lead=signf(yaw_rate)*absf(lead)
    var response:=1.-exp(-dt*14.)
    _drive=lerpf(_drive,clampf(change.z*.077,-.13,.14),response)
    var desired:=lerpf(_turn,clampf(lead,-1.15,1.15),1.-exp(-dt*(19. if absf(lead)>absf(_turn) else 10.)))
    _turn=move_toward(_turn,desired,dt*8.6)
    var corner:=clampf(yaw_rate*minf(4.,speed)*.0042,-.067,.067)
    _bank=lerpf(_bank,clampf(-change.x*.061-corner,-.18,.18),response)
    _swing=lerpf(_swing,smoothstep(.15,1.1,speed)*(1.-smoothstep(.42,1.49,absf(measured.x))),response)
    # Recover over a few breaths after a run. Fade to the original idle
    # completely while talking, jumping, climbing or in a vehicle.
    _exertion=move_toward(_exertion,smoothstep(2.42,5.63,_speed),dt*.37)
    _breath=fmod(_breath+dt*(2.5+2.6*_exertion),TAU)

static func _pivot(rotation: Basis,point: Vector3) -> Transform3D:
    return Transform3D(rotation,point-rotation*point)

func _arm(pose: Array[Transform3D],j: int,side: float,run: float,turn: float) -> void:
    # Let the elbow fold independently while the cuff, wrist and fingers
    # stay with the forearm. The outside arm balances a change of heading.
    var swing:=_stride*side
    var out:=maxf(.0,-side*turn)
    var travel:=swing*lerpf(.088,.169,run)*_personal
    travel*=1.-.56*smoothstep(4.,5.8,_speed)
    var upper:=travel+_drive*.72+out*.043
    var arm:=pose[j+1].origin-pose[j].origin
    var back:=atan2(-arm.z,-arm.y)
    # Keep a power swing below the shoulder when the torso is already
    # pitching into the first stride.
    upper-=maxf(.0,back+upper-.84-.193*run)*.85
    var open:=side*(.021*_swing*_personal+.139*out+.07*absf(_bank))
    var fore:=minf(.0,travel*.46)-.044*_swing-.046*out
    var shoulder:=_pivot(Basis.from_euler(Vector3(upper,.0,open)),pose[j].origin)
    pose[j]=shoulder*pose[j]
    var elbow:=shoulder*_pivot(Basis(Vector3.RIGHT,fore),pose[j+1].origin)
    for k in range(j+1,j+18):
        pose[k]=elbow*pose[k]

func apply(pose: Array[Transform3D],slots: Dictionary,tracked: bool) -> Vector2:
    ready=false
    if _weight<.001:
        return Vector2.ZERO
    var run:=smoothstep(1.68,3.04,_speed)
    var sprint:=smoothstep(3.43,5.52,_speed)
    var feet:=pose[slots.LeftFoot].origin-pose[slots.RightFoot].origin
    _stride=lerpf(_stride,clampf(feet.z*1.67,-1.,1.)*_swing,1.-exp(-_dt*27.))
    var chest:=pose[slots.Spine].origin-pose[0].origin
    var pitch:=atan2(chest.z,chest.y)
    var bank:=atan2(-chest.x,chest.y)
    var rest:=_exertion*(1.-smoothstep(.18,1.43,_speed))
    var breathing:=rest*(.064+.029*sin(_breath))
    var bend:=_drive+breathing+_swing*(.052+run*.018+sprint*.046)
    # Some takes already lean heavily into a corner. Correct the missing
    # balance rather than stacking a second full turn on the performer's.
    bend=clampf(bend,-.115-pitch,.295-pitch)
    # The captured performer may still be leaning into a hairpin
    # after the player's next step has straightened the trajectory.
    var balance:=.067+.079*run+.042*absf(_turn)
    var load:=ground_contact.curve.load
    var roll:=clampf(_bank,-.244-bank,.244-bank)
    if free_step:
        roll=clampf(clampf(bank,-balance,balance)+_bank+.011*load,-.235,.235)-bank
    var twist:=_turn*.224+_stride*(.063-.034*run)*(_personal if free_step else 1.)
    var target:=Vector3(bend,twist,roll)*_weight
    var pivot:=pose[slots.Spine02].origin
    var lower:=_pivot(Basis.from_euler(target*.55),pivot)
    var shoulder:=lower*_pivot(Basis.from_euler(target*.45),pose[slots.Spine01].origin)
    if free_step and not tracked and _speed>.06:
        var rest_axis:=shoulder*pose[slots.Head].origin-pivot
        var stable:=_pivot(ground_contact.curve.balance(rest_axis,_dt),pivot)
        lower=stable*lower
        shoulder=stable*shoulder
    else:
        ground_contact.curve.release_neck()
    pose[slots.Spine02]=lower*pose[slots.Spine02]
    for k in range(slots.Spine01,slots.LeftUpLeg):
        pose[k]=shoulder*pose[k]
    _arm(pose,slots.LeftArm,1.,run,_turn)
    _arm(pose,slots.RightArm,-1.,run,_turn)
    if hands:
        if jump.pending:
            hands.clear()
        else:
            hands.apply(pose,_dt,_speed,_spin,_exertion,free_step)
    if tracked:
        _last_look=INF
        return Vector2.ZERO
    # Aim early into the bend. Retain the little unprompted glances in
    # the recording while the feet finish turning under the shoulders.
    var axis:=pose[slots.Head].basis*_front
    var heading:=atan2(axis.x,axis.z)
    var desired:=clampf(_turn*.56,-.63,.63)
    var yaw:=lerpf(-target.y*.72,clampf(desired-heading,-.53,.53),smoothstep(.018,.39,absf(_turn)))
    _watch=lerpf(_watch,yaw,1.-exp(-_dt*27.))
    # Limit the combined turn of the eyes, chest and turning capsule.
    # A hard reversal must not swing the head twice during the pivot.
    if is_finite(_last_look):
        var prior:=_last_look-_spin
        var limit:=10.37*_dt
        var next:=prior+clampf(angle_difference(prior,heading+_watch),-limit,limit)
        _watch=clampf(angle_difference(heading,next),-.56,.56)
    _last_look=heading+_watch
    return Vector2(_watch,-target.x*.75)
