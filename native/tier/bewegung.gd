extends RefCounted
## Analytic feline gait in metres, right-handed with nose on +Z.
## Every entry is the *skin* transform of a bind-space point. This keeps
## the sliding scapula independent of the rib cage and lets a paw stay
## planted while the two segments above it solve against a moving shoulder.

const HIP := Vector3(0.,.234,-.141)
const CHEST := Vector3(0.,.225,.128)
const NECK := Vector3(0.,.258,.166)
const HEAD := Vector3(0.,.295,.221)
const TAIL := Vector3(0.,.253,-.189)
const TAG := Vector3(0.,.219,.212)
const FORE := [Vector3(.040,.225,.128), Vector3(.040,.145,.083),
    Vector3(.040,.044,.121), Vector3(.040,.016,.129)]
const HIND := [Vector3(.041,.234,-.141), Vector3(.041,.148,-.088),
    Vector3(.041,.077,-.172), Vector3(.041,.016,-.142)]
const COUNT := 43
const NONE := Vector3.INF

var pose: Array[Transform3D] = []
var feet := PackedVector3Array()
var expression := Vector4(0.,0.,0.,.51)
var head := HEAD
var rump := HIP
var chest := CHEST
var sit := 0.
var _ground := PackedVector3Array()
var _planted := [false,false,false,false]
var _first := true
var _t := 0.
var _cycle := .075
var _stride := .35
var _duty := .62
var _walk := 0.
var _pivot := 0.
var _trot := 0.
var _run := 0.
var _sniff := 0.
var _fear := 0.
var _alert := 0.
var _pet := 0.
var _happy := 0.
var _stroke := .0
var _gaze := Vector2.ZERO
var _turn := .0
var _forward := Vector3.BACK
var _origin := NONE
var _pennant := PackedVector2Array()
var _lean := .0
var _bound := .0
var _swing := .0
var _breath := .0
var _speed := .0
var _moving := false
var _park_time := 1.
var _park_from := PackedVector3Array()
var _prick := 1.
var _seated := .0
var _wash := .0
var _wipe := .0
var _lick := .0

func _init() -> void:
    pose.resize(COUNT)
    feet.resize(4)
    _ground.resize(4)
    _pennant.resize(17)
    for i in COUNT:
        pose[i] = Transform3D.IDENTITY

static func _at(pivot: Vector3, target: Vector3, axes: Basis) -> Transform3D:
    return Transform3D(axes,target-axes*pivot)

static func _align(pivot: Vector3, end: Vector3, p: Vector3, q: Vector3) -> Transform3D:
    return _at(pivot,p,Basis(Quaternion((end-pivot).normalized(),(q-p).normalized())))

static func _pulse(t: float, start: float, peak: float, finish: float) -> float:
    return smoothstep(start,peak,t)*(1.-smoothstep(peak,finish,t))

func _ease(dt: float, response: float) -> float:
    return 1. if _first else 1.-exp(-response*dt)

func advance(dt: float, speed: float, mood: String, focus: Vector3, world: Transform3D) -> void:
    dt = clampf(dt,0.,.12)
    speed = clampf(speed,.0,5.)
    if not _first and dt<=.0:
        return
    _first = _first or _origin.distance_squared_to(world.origin)>.84
    _origin = world.origin
    var forward := world.basis.z.normalized()
    var spin := _forward.signed_angle_to(forward,Vector3.UP)/maxf(dt,.001)
    _turn = .0 if _first else lerpf(_turn,clampf(spin,-4.,4.),_ease(dt,8.))
    _forward = forward
    _t += dt
    _speed = lerpf(_speed,speed,_ease(dt,15.))
    var rest := 1.-smoothstep(.03,.27,speed)
    var soft := _ease(dt,6.)
    sit = lerpf(sit,rest if mood=="sit" else .0,_ease(dt,5. if speed<.1 else 12.))
    # During a quiet stop lick the inside of one paw, then pass it
    # over the cheek. New attention or movement interrupts this action.
    if mood=="sit" and rest>.95 and not focus.is_finite():
        _seated += dt
        var cycle := fposmod(_seated,10.43)
        _wash = smoothstep(1.48,1.98,cycle)*(1.-smoothstep(3.03,3.54,cycle))
        _wipe = _pulse(cycle,2.4,2.71,3.22)
        _lick = _pulse(cycle,1.91,2.066,2.22)+_pulse(cycle,2.19,2.31,2.48)
    else:
        _seated = .0
        _wash *= 1.-_ease(dt,15.)
        _wipe *= 1.-_ease(dt,15.)
        _lick *= 1.-_ease(dt,15.)
    _sniff = lerpf(_sniff,rest if mood=="sniff" else .0,soft)
    _fear = lerpf(_fear,1. if mood=="scared" else .0,_ease(dt,10.))
    if mood=="alert" and _alert<.12:
        _prick = .0
    _prick += dt
    _alert = lerpf(_alert,1. if mood=="alert" else .0,_ease(dt,11.))
    _happy = lerpf(_happy,1. if mood in ["happy","pet"] else .0,soft)
    if mood=="pet" and _pet<.025:
        _stroke = .0
    _stroke += dt
    _pet = lerpf(_pet,rest if mood=="pet" else .0,_ease(dt,7.))
    _walk = lerpf(_walk,smoothstep(.02,.23,speed),_ease(dt,14.))
    _pivot = smoothstep(.26,1.08,absf(_turn))*(1.-_walk)*(1.-sit)
    # Land the raised toes first on a stop, then gather the opposite
    # pair. Letting all four interpolate to neutral looks like skating.
    var stepping := speed>.108 or _pivot>.37
    if _first or stepping:
        _park_time = 1.
    elif _moving:
        _park_from = feet.duplicate()
        _park_time = .0
    else:
        _park_time += dt
    _moving = stepping
    _trot = smoothstep(.83,1.42,_speed)
    _run = smoothstep(2.06,2.95,_speed)
    _stride = .313+.13*minf(1.,_speed)+.158*_trot+(.24+.094*maxf(.0,_speed-2.))*_run
    _duty = .622-.169*_trot-.157*_run
    _cycle = fposmod(_cycle+dt*(speed/_stride+_pivot*(.87+.34*absf(_turn))),1.)
    _swing = sin(TAU*(_cycle-.08))*_walk
    _bound = cos(TAU*(_cycle-.05))*_run
    _breath = sin(_t*3.65+.37*sin(_t*1.52))
    _lean = _pet*sin(_stroke*4.3-.76)
    _body(dt,focus,world)
    for i in 4:
        _leg(i,world)
    _tail(dt)
    _first = false

func _body(dt: float, focus: Vector3, world: Transform3D) -> void:
    var heave := -sin(2.*TAU*(_cycle-.012))*_walk*(.0038+.005*_trot)*(1.-_run)
    # Two flight intervals, one gathered under the body, one extended.
    heave += .013*_run*cos(TAU*2.*(_cycle-.456))
    var bend := _turn*.042
    var low := .051*_fear+.014*_run
    var scent := fposmod(_t,1.63)
    var sample := _pulse(scent,.0,.144,.358)+.82*_pulse(scent,.368,.495,.712)
    var crouch := (.10+.006*sample)*_sniff
    var sway := _swing*.008*(1.-.73*_trot)
    var arch := .008*_pet*(1.+cos(4.3*_stroke))
    rump = HIP+Vector3(sway-.004*_turn,heave-low-.146*sit+.018*_bound,-.014*sit+.022*_bound)
    chest = CHEST+Vector3(-sway+.015*_lean-.011*_wash,heave-low-crouch+.017*sit-.017*_bound
        +.002*_breath+arch,.022*_sniff-.075*sit-.017*_bound)
    var pitch := -atan2(chest.y-rump.y,chest.z-rump.z)-.033
    var hip_rot := Basis.from_euler(Vector3(pitch*.72-.11*_bound,-bend-.042*_swing,-sway*4.))
    var shoulder := Basis.from_euler(Vector3(pitch*.66+.085*_bound,bend+.052*_swing,sway*5.))
    pose[0] = _at(HIP,rump,hip_rot)
    var waist := Vector3(0.,.224,-.032)
    var ridge := rump.lerp(chest,.405)+Vector3(-.004*_turn,-.006+.015*_bound+.009*_fear+arch,.0)
    var back := Basis(Vector3.RIGHT,pitch).scaled_local(Vector3(1.+.013*_breath,1.+.009*_breath,1.))
    pose[1] = _at(waist,ridge,back)
    pose[2] = _at(CHEST,chest,shoulder)
    # A cat keeps its eyes remarkably level even as the blades alternate.
    var nose_y := .023*_alert-.111*_sniff+.023*_pet+.006*_happy-.029*_fear
    head = chest+(HEAD-CHEST)+Vector3(.004*_turn+.57*sway+.013*_lean,nose_y
        -(.66-.51*_run)*heave+.026*sit+.011*_bound+.003*sin(4.3*_stroke)*_pet,
        -.027*sit+.006*_walk+.012*_sniff-.011*_pet)
    head += Vector3(.012*_wash,-.035*_wash-.006*_lick,.015*_wash)
    var free := not focus.is_finite()
    var target := Vector2(.17*sin(1.47*_t)+.19*sin(.67*_t)-.071*_turn,
        -.084+.075*sin(_t*1.84)-.072*_walk+.176*_alert)
    if free:
        var scan := fposmod(_t,8.35)
        var glance := _pulse(scan,1.37,1.58,2.38)-.87*_pulse(scan,5.25,5.49,6.51)
        target += Vector2(.42,.112)*glance*(1.-_walk)
    if not free:
        var d := world.affine_inverse()*focus-head
        if d.length_squared()>.0004:
            target = Vector2(atan2(d.x,d.z),atan2(d.y,Vector2(d.x,d.z).length()))
            if absf(target.x)>2.58 and absf(_gaze.x)>.15:
                target.x = absf(target.x)*signf(_gaze.x)
            target.x = clampf(target.x,-1.05,1.05)
            target.y = clampf(target.y,-.64,.76)
    target *= 1.-.41*_walk-.21*_run
    target = target.lerp(Vector2(.24*sin(5.1*_t),-.647-.113*sample+.021*sin(_t*18.6)),_sniff)
    target += Vector2(.2*_lean,_pet*(.099+.072*cos(_stroke*4.3))+.066*_happy)
    target = target.lerp(Vector2(.24+.09*_wipe,-.68-.164*_lick+.217*_wipe),_wash)
    var change := target-_gaze
    _gaze = _gaze.lerp(target,_ease(dt,9.+5.*_alert))
    head.x += .026*sin(_gaze.x)
    head.z -= .023*(1.-cos(_gaze.x))+.018*maxf(_gaze.y,.0)
    var roll := .04*sin(_t*1.924)+.137*_alert*sin(1.52*_t)+.245*_lean-.246*_wipe
    var skull := Basis.from_euler(Vector3(-_gaze.y,_gaze.x,roll))
    var neck := chest.lerp(head,.46)+Vector3(.0,.001,-.005)
    var neck_rot := Basis.from_euler(Vector3(-_gaze.y*.38+pitch*.45,_gaze.x*.47,roll*.43))
    pose[3] = _at(NECK,neck,neck_rot)
    pose[4] = _at(HEAD,head,skull)
    var anchor := pose[3]*TAG
    var bob := Basis.from_euler(Vector3(.147*_swing+.28*_run*_bound,.173*sin(_t*3.9),.164*_swing+.17*_lean))
    pose[7] = _at(TAG,anchor,Basis(Vector3.UP,_gaze.x*.43)*bob)
    for j in 2:
        var side := float(j*2-1)
        var at := HEAD+Vector3(.036*side,.026,.004)
        var tick := fposmod(_t+1.62*side,3.8+.41*side)
        var twitch := _pulse(tick,.12,.19,.38)+.58*_pulse(tick,.38,.395,.5)
        var listen := (.22+.19*sin(2.31*_t+side*2.7))*(1.-_alert)
        listen -= .37*_pulse(_prick,.0,.102+.061*j,.39+.061*j)
        var ear := Basis.from_euler(Vector3(-.98*_fear-.37*twitch+.106*_alert-.22*_pet-(.52*_wipe if j==1 else .0),
            side*(listen+.61*_fear+.56*twitch)-.15*_gaze.x,-side*(.56*_fear+.15*_pet+.125*twitch)))
        pose[5+j] = pose[4]*_at(at,at,ear)
        # Exploration pushes the whiskers forward, alarm sweeps them
        # backwards against the cheek. The roots stay in their follicles.
        var root := HEAD+Vector3(side*.018,-.019,.063)
        var whisk := .14*_alert+.31*_sniff-.55*_fear-.18*_pet+.043*_breath
        whisk += .058*sin(_t*19.)*_sniff+.052*_lean*side
        var fan := Basis.from_euler(Vector3(.0,-side*whisk,side*(.14*_pet-.12*_sniff)))
        pose[41+j] = pose[4]*_at(root,root,fan)
    var blink := _pulse(fposmod(_t,4.92),2.93,3.005,3.19)
    blink = maxf(blink,.81*_pulse(fposmod(_t,7.61),5.41,5.47,5.64))
    var slow := fposmod(_stroke,2.04)
    var bliss := .22+.78*smoothstep(.06,.48,slow)*(1.-smoothstep(1.21,1.95,slow))
    blink = maxf(blink,maxf(_pet*bliss,.076*(1.-_alert)+.06*_walk+.141*_sniff))
    blink = maxf(blink,.48*_wash+.51*_wipe)
    var dart := sin(_t*3.15)+.37*sin(_t*8.15)
    expression = Vector4(blink,clampf(change.x*.14+.032*dart,-.15,.15),
        clampf(change.y*.14,-.12,.12),.415+.089*_alert+.21*_fear-.08*_pet+.019*dart)

func _leg(i: int, world: Transform3D) -> void:
    var front := i<2
    var side := float((i%2)*2-1)
    var joint: Array = FORE if front else HIND
    var mirror := Vector3(side,1.,1.)
    var top: Vector3 = joint[0]*mirror
    var hinge: Vector3 = joint[1]*mirror
    var low: Vector3 = joint[2]*mirror
    var toe: Vector3 = joint[3]*mirror
    # Lateral sequence walk becomes a diagonal trot, followed by two
    # fore and two hind beats with a suspension between them at speed.
    var beat := (i%2)*.5+(.215+.285*_trot if front else .0)
    var gallop := (.49 if front else .0)+.105*(i%2)
    var phase := fposmod(_cycle-lerpf(beat,gallop,_run),1.)
    var swing := clampf((phase-_duty)/(1.-_duty),.0,1.)
    var flight := sin(PI*swing)
    var travel := _stride*(_duty*.5-phase+smoothstep(.0,1.,swing))
    var lift := (.045+.013*_trot+.026*_run)*flight*flight
    var foot := toe
    foot.x += side*(.005*_fear+.004*flight*_walk+.009*sit*(.0 if front else 1.))
    foot.z += sit*(-.05 if front else .05)+_sniff*(.042 if front else .0)
    # Land on the curved path at the *middle* of support. Calculating
    # only a forward stroke forces the locked foot sideways on bends.
    var distance := _walk*travel
    var duration := travel/maxf(.16,_speed)*_walk
    duration += _pivot*travel/(_stride*(.87+.34*absf(_turn)))
    var twist := clampf(duration*_turn,-.59,.59)
    foot.z += side*.007*(1.-_walk)
    foot = foot.rotated(Vector3.UP,twist)
    var arc := 1.-twist*twist/24.
    foot += Vector3(sin(.5*twist),.0,cos(.5*twist))*distance*arc
    foot.y += lift*(_walk+.55*_pivot)
    # Keep support in world coordinates through turns. Reacquire instead
    # of pulling a leg across the body after a warp or an abrupt stop.
    if _park_time<.34:
        var was := _park_from[i]
        var late := .0 if was.y>.02 else (.071 if i in [0,3] else .122)
        var alpha := smoothstep(late,late+.193,_park_time)
        var target_foot := foot
        foot = was.lerp(target_foot,alpha)
        var reach := was.distance_to(target_foot)
        foot.y += minf(.023,reach*.32)*sin(alpha*PI)
    if front and _pet>.001:
        # A soft alternating press while leaning in for a stroke.
        var knead := _pet*_pulse(fposmod(_stroke+.67*i,1.34),.115,.39,.69)
        foot.y += .011*knead
        foot.z += .009*knead
    var wash := _wash if i==1 else .0
    if wash>.001:
        var raised := Vector3(.027+.027*_wipe,.218+.084*_wipe,.183-.008*_wipe)
        foot = foot.lerp(raised,wash)
        foot.z += .048*sin(wash*PI)
    var plant := phase<_duty and _walk+_pivot>.83 and sit<.1 and _park_time>.34
    if plant:
        if _planted[i] and not _first:
            var lock := world.affine_inverse()*_ground[i]
            var delta := lock-foot
            delta.y = .0
            foot += delta.limit_length(.036)*(1.-smoothstep(.04,.087,delta.length()))
        else:
            _ground[i] = world*foot
    _planted[i] = plant
    feet[i] = foot
    var attach: Vector3 = pose[2 if front else 0]*top
    attach.z += _walk*travel*(.225 if front else .104)
    attach.y += _walk*((.008 if front else .005)*flight-.005*absf(travel)/.13)
    # Wrist and hock fold backwards before the returning paw clears the
    # opposite limb. The two long bones retain their individual lengths.
    var curl := _walk*flight*(1.-swing)*1.71
    var angle := (.28+.94*curl if front else .46+.61*curl)
    angle += (.49*_sniff if front else .92*sit+.29*_fear)
    angle = lerpf(angle,2.71,wash)
    var stride := low.distance_to(toe)
    var ankle := foot+Vector3(.0,cos(angle),-sin(angle))*stride
    var upper := top.distance_to(hinge)
    var lower := hinge.distance_to(low)
    var ray := ankle-attach
    if ray.length()>upper+lower-.002:
        attach += ray.normalized()*(ray.length()-upper-lower+.002)
        ray = ankle-attach
    var length := maxf(.003,ray.length())
    var along := (upper*upper-lower*lower+length*length)/(2.*length)
    var depth := sqrt(maxf(.0,upper*upper-along*along))
    var pole := Vector3(.0,ray.z,-ray.y).normalized() * (-1. if front else 1.)
    var joint_at := attach+ray.normalized()*along+pole*depth
    var k := 8+4*i
    pose[k] = _align(top,hinge,attach,joint_at)
    pose[k+1] = _align(hinge,low,joint_at,ankle)
    pose[k+2] = _align(low,toe,ankle,foot)
    var tilt := _walk*flight*flight*(.73*(1.-swing)-.29*swing)
    tilt = lerpf(tilt,-1.37-.23*_wipe,wash)
    pose[k+3] = _at(toe,foot,Basis.from_euler(Vector3(tilt,twist+side*.038-.17*wash,.11*wash)))

func _tail(dt: float) -> void:
    var end := pose[0]*TAIL
    var high := clampf(.43+.12*_alert+.61*_happy-.26*_walk-.14*_run-.67*_fear,.0,1.)
    for j in 17:
        var f := float(j)/16.
        var whip := sin(_t*3.14-f*4.3)+.48*sin(_t*5.52-f*5.7)
        var wag := sin(_t*1.73-f*3.15)
        var up := lerpf(-.72+.75*smoothstep(.35,1.,f),1.51+.49*sin(f*PI),high)
        up += .53*sin(3.3*f+1.4*_t)*f-.74*_happy*smoothstep(.67,1.,f)
        up = lerpf(up,-.18+.15*_bound+.41*f*f,_run)
        var across := (wag*.78+whip*.26*f+.12)*f-_turn*.21*(.45+f)
        var flick := _pulse(fposmod(_t,4.7),.67,.837,1.18)
        across += .41*_happy*f+.49*flick*smoothstep(.57,1.,f)
        up = lerpf(up,-1.23+1.222*smoothstep(.17,.57,f)+.058*whip*f,sit)
        across = lerpf(across,.72+2.45*smoothstep(.05,.71,f)+.192*whip*f,sit)
        var target := Vector2(across,up)
        var follow := _pennant[j].lerp(target,_ease(dt,18.-9.2*f))
        _pennant[j] = follow
        follow.y = maxf(follow.y,clampf((.023-end.y)*27.,-1.42,.65))
        var orient := Basis(Vector3.UP,-follow.x)*Basis(Vector3.RIGHT,follow.y)
        var rest := TAIL+Vector3.FORWARD*(.022*j)
        pose[24+j] = _at(rest,end,orient)
        end -= orient.z*.022

