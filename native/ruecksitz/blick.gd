extends RefCounted
## Nuri checks the glass for a beat, then returns to the street.
## Keep this separate from the conversation, steering and camera clocks.
const Mirror=preload("res://ruecksitz/innenspiegel.gd")
const Human=preload("res://humans/swimmer.gd")
var glance:=.0
var listening:=.0
var reply:=.0
var voice:=.0
var _time:=.0
var _line:=""
var _question:=false
var _quiet:=false
var _nod:=10.
var _delay:=.0
var _pauses:=PackedFloat32Array()
var _reaction:=Vector2.ZERO
var _since:=10.
var _answer:=10.
var _duration:=.0
var _lead:=.0
var _wait:=12.
var _scan:=.0
var _image:=Mirror.reflected(Mirror.BENCH)

static func _beat(t: float,rise: float,end: float,decay: float) -> float:
    return smoothstep(.0,rise,t)*(1.-smoothstep(end,end+decay,t))

func _phrase(driver,answered: bool) -> void:
    _since=.0
    _duration=driver._reply_time
    _delay=.42 if answered else .0
    if answered:
        _answer=.0
        _nod=-.56
    # The subtitle supplies a phrase clock, not a recorded voice.
    # Hold the jaw on the full stop and give the passenger the first beat.
    _pauses.clear()
    var words: String=driver.saying
    for i in range(1,words.length()-2):
        if words[i] in [".","?","!",",","…"] and words[i+1]==" ":
            _pauses.append(_delay+(_duration-_delay)*float(i+1)/words.length())

func _speech() -> float:
    var gate:=smoothstep(_delay,_delay+.09,_since)*smoothstep(.0,.13,_duration-_since)
    for pause in _pauses:
        gate*=smoothstep(.052,.126,absf(_since-pause))
    return gate

func advance(ride,dt: float) -> void:
    var driver=ride.driver
    var car=ride.car
    var speaking: bool=ride.active and driver.talking()
    _time+=dt
    _since+=dt
    _answer+=dt
    _nod+=dt
    if speaking and _line!=driver.saying:
        _phrase(driver,_question and driver.choices.is_empty() and not ride.requested)
    if driver.quiet and not _quiet:
        _nod=.0
        _answer=10.
        voice=.0
    _quiet=driver.quiet
    _line=driver.saying
    _question=not driver.choices.is_empty()
    var stopped:=1.-smoothstep(.2,2.,car.speed)
    # Right after boarding, on the punchline, and once more to listen
    # at the end of a question. Quiet mode still permits a traffic check.
    var first:=_beat(_since-.08,.21,.56+stopped*.42,.23)
    var ask:=_beat(_since-_duration+.34,.17,.48+stopped*.77,.27) if _question else .0
    var answer:=_beat(_answer,.14,.67,.26)
    var social:=maxf(maxf(first,ask),answer) if not driver.quiet else .0
    if ride.phase==ride.BOARD: social=smoothstep(.64,1.3,ride.time)
    if ride.phase==ride.RIDE and ride.time<.36 and not driver.quiet:
        social=maxf(social,1.-smoothstep(.19,.36,ride.time))
    if ride.phase==ride.EXIT: social=1.
    _wait-=dt
    _scan=maxf(.0,_scan-dt)
    if social>.0: _wait=9.+2.4*sin(_time*.48)
    if _wait<=.0:
        _wait=12.4+3.1*cos(_time*1.71)
        _scan=.55
    var check:=_beat(.55-_scan,.16,.29,.26)
    var available: float=(1.-smoothstep(.052,.172,absf(car.steer)))*(1.-smoothstep(.8,2.4,-car.acceleration))
    var target:=maxf(social,check)*available if ride.active else .0
    # Eyes acquire a new target before the neck finishes following it.
    _lead=lerpf(_lead,target,1.-exp(-dt*38.))
    glance=lerpf(glance,_lead,1.-exp(-dt*11.))
    voice=lerpf(voice,_speech() if speaking else .0,1.-exp(-dt*25.))
    listening=lerpf(listening,1. if speaking or answer>.0 else .0,1.-exp(-dt*3.8))
    reply=_beat(_answer,.10,.39,.2) if not driver.quiet else .0
    # A softer response to a love story, a wry tilt for a crime film.
    var warmth:=.23 if driver.genre==0 else (.32 if driver.genre==2 else .11)
    var tilt:=-.065 if driver.genre==1 else .043
    _reaction=Vector2(warmth,tilt)*_beat(_answer-.24,.42,1.64,.81)

func driver(actor: Human,steer: float) -> void:
    actor.look_yaw=.0
    actor.look_pitch=.0
    actor.smile=.105+.205*glance+.19*voice+.20*reply+_reaction.x
    actor.speak=voice*(.82+.13*sin(_time*6.37))
    actor.lean=clampf(-steer*.14,-.066,.066)

static func _basis(h: Human) -> Basis:
    return (h.matrices[5].basis*h.model.inverse[5].basis).orthonormalized()

# The sit takes share the body pose but include quite different sustained
# head turns. Keep their small nods and roll relative to the chosen gaze.
static func _aim(h: Human,orientation: Basis,weight: float) -> Basis:
    var delta:=(orientation*_basis(h).transposed()).get_rotation_quaternion()
    var neck:=Basis(Quaternion.IDENTITY.slerp(delta,weight*.36))
    var pivot:=h.matrices[4].origin
    h.matrices[4].basis=neck*h.matrices[4].basis
    h.matrices[5].origin=pivot+neck*(h.matrices[5].origin-pivot)
    h.matrices[5].basis=Basis(Quaternion.IDENTITY.slerp(delta,weight))*h.matrices[5].basis
    var result:=_basis(h)
    var q:=result.get_rotation_quaternion()
    h.parts.face.set_instance_shader_parameter("head_frame",Vector4(q.x,q.y,q.z,q.w))
    return result

static func _eyes(h: Human,frame: Basis,point: Vector3,mix: float) -> void:
    var ray:=frame.transposed()*(point-h.matrices[5]*h.model.eye_center)
    var eyes:=Vector2(atan2(ray.x,ray.z),-atan2(ray.y,Vector2(ray.x,ray.z).length()))
    eyes=h._eyes.lerp(eyes.limit_length(.36)+h._eyes*.17,mix)
    var face: MeshInstance3D=h.parts.face
    var expression: Vector4=face.get_instance_shader_parameter("expression")
    expression.x=eyes.x
    expression.y=eyes.y
    face.set_instance_shader_parameter("expression",expression)
    face.set_instance_shader_parameter("vergence",mix*atan2(.5*h.model.eye_span,ray.length()))

func road(h: Human,steer: float) -> void:
    var idle:=_basis(h)
    var follow:=steer*.85
    var road_yaw:=follow-.028+.021*sin(_time*1.7)
    var yaw:=lerpf(road_yaw,-.838,glance)+.13*(atan2(idle.z.x,idle.z.z)+.41)
    var nod:=.076*_beat(_nod,.17,.19,.3)
    var pitch:=lerpf(.032,-.202,glance)-.29*(idle.z.y+.144)+nod
    var roll:=atan2(idle.x.y,idle.y.y)*.28+_reaction.y
    var head:=_aim(h,Basis.from_euler(Vector3(pitch,yaw,roll)),1.)
    var street:=Vector3(sin(follow)*12.,.67,cos(follow)*12.)
    var eye:=h.position+h.matrices[5]*h.model.eye_center
    var look:=eye.direction_to(street).slerp(eye.direction_to(_image),_lead)
    var focus:=eye+look*lerpf(12.,eye.distance_to(_image),_lead)
    _eyes(h,head,focus-h.position,.89+.11*_lead)

func passenger(h: Human,body: Transform3D,weight: float) -> void:
    var basis:=_basis(h)
    var yaw:=.073+listening*.47+.05*sin(_time*.93)
    var pitch:=.023-.094*listening+.1*_beat(_answer,.14,.15,.23)-.27*basis.z.y
    var roll:=atan2(basis.x.y,basis.y.y)*.48
    var head:=_aim(h,Basis.from_euler(Vector3(pitch,yaw,roll)),weight)
    var target:=Mirror.HERE.lerp(Mirror.DRIVER,.65)
    _eyes(h,head,h.to_local(body*target),weight*listening)
