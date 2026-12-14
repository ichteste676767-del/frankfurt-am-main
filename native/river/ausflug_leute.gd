extends Node3D
## Six individual passengers and crew. No per-frame work from across town.
const Human=preload("res://humans/human.gd")
const Phone=preload("res://street/leben_handy.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
const Line=preload("res://river/ausflug.gd")
const WHEEL:=Vector3(.0,Line.FLOOR+1.067,-4.954)
const SEATS:=[
    ["brille",1.074,-3.223,.0],
    ["oma",-1.063,-3.223,.0],
    ["tuch",-1.511,2.735,PI*.5],
]
const HELM:=0
const HOST:=1
const VISITOR:=2
const FIRST:=3

class Skipper extends Human:
    var arms: Array=[]
    var turn:=.0
    func adjust_pose(_pose: Array[Transform3D]) -> void:
        if arms.is_empty():
            for side: String in ["Left","Right"]:
                var fingers: Array[int]=[]
                for j in model.bones.size():
                    if model.bones[j].begins_with(side+"Finger"):
                        fingers.append(j)
                arms.append([slots[side+"Arm"],slots[side+"ForeArm"],slots[side+"Hand"],fingers])
        # Solve against the spokes around the actual steering shaft, keeping
        # the wrist just aft so that the knuckles fall across the rim.
        for j in 2:
            var x:=1. if j==0 else -1.
            var grip:=WHEEL+Basis(Vector3.BACK,turn)*Vector3(.214*x,.086,-.073)
            _chain(arms[j],grip-position,Vector3(.324*x,-.817,-.071))

var people: Array[Human]=[]
var wheel: MeshInstance3D
var phone: Phone
var _cap: Node3D
var _hat: Transform3D
var _clock:=.0
var _photo:=.0
var _interval:=.0
var _wave:=.0
var _wave_at:=-20.
var _line: Line
var _shade: Shoes.Contact
var _lamps: Array[OmniLight3D]=[]
var _present:=false
var _host_line:=.0
var _guest_line:=.0

func _actor(h: Human,id: String,at: Vector3,yaw: float,clip: String) -> void:
    add_child(h)
    h.name=id.capitalize()
    h.position=at
    h.rotation.y=yaw
    var phase:=fposmod((people.size()+3)*.6147,1.)
    h.setup(id,2,phase)
    h.blend_arms()
    Shoes.prepare(h)
    h.play(clip,.0,.77+.28*phase,true)
    h.seek(phase*h.duration())
    h.advance(.001)
    people.append(h)

func setup(line: Line) -> void:
    _line=line
    wheel=line.ship.get_node("Rad")
    wheel.position=WHEEL
    _shade=Shoes.Contact.new()
    add_child(_shade)
    for z: float in [-2.87,2.63]:
        var lamp:=OmniLight3D.new()
        lamp.light_bake_mode=Light3D.BAKE_DISABLED
        lamp.light_color=Color("ffdbab")
        lamp.light_energy=.0
        lamp.light_specular=.28
        lamp.omni_range=4.3
        lamp.position=Vector3(.0,Line.FLOOR+1.73,z)
        lamp.visible=false
        add_child(lamp)
        _lamps.append(lamp)

func _create() -> void:
    var pilot:=Skipper.new()
    _actor(pilot,"rentner",Vector3(.0,Line.FLOOR+.116,-5.431),.0,"stand")
    pilot.variation(Vector3(.57,.74,.92),Vector3(.45,.65,.79))
    _cap=_line._model("kapitaen",pilot)
    var head:=pilot.joint_local("Head")
    _hat=head.affine_inverse()*Transform3D(Basis.IDENTITY,Vector3(head.origin.x,pilot.height-.036,head.origin.z-.008))
    _actor(Human.new(),"buero",Vector3(-1.38,Line.FLOOR+.003,-1.839),.56,"idle")
    people[HOST].variation(Vector3(.576,.888,1.),Vector3(.81,.928,1.))
    _actor(Human.new(),"tourist",Vector3(1.335,Line.FLOOR+.003,-1.92),.671,"stand")
    phone=Phone.new()
    people[VISITOR].add_child(phone)
    for seat in SEATS:
        _actor(Human.new(),seat[0],Vector3.ZERO,seat[3],"sit")
        var guest:=people[-1]
        var floor_y:=Line.floor_height(seat[2])
        var centre:=Vector3(seat[1],floor_y+.57,seat[2])+guest.basis.z*.046
        guest.position=centre-guest.basis*guest.matrices[0].origin
        Shoes.ground(guest,floor_y-guest.position.y)

func greet() -> void:
    _wave=_clock
    _wave_at=_clock

func speak(seconds: float,across:=false) -> void:
    if across:
        _guest_line=seconds
    else:
        _host_line=seconds

func _host(h: Human,visitor: Vector3,near: bool,active: bool) -> void:
    var walkup:=not _line.underway and near
    if walkup and _clock-_wave_at>23.:
        greet()
    var greeting:=_clock-_wave<h.duration("wave")-.198 and _wave_at>=.0
    var narrate:=active and _line.underway and (_line.station<17. or _line.remaining()<19. or _line.brake)
    var telling:=narrate and sin(_clock*.73)>-.28
    h.play("wave" if greeting else ("talk2" if telling else ("listen" if walkup else "idle")),.28,.97)
    h.smile=.68 if greeting or telling else .33
    h.speak=.49 if telling or active and _host_line>.0 else .0
    h.attention=visitor if walkup or telling or greeting else Vector3.INF

func _pictures(h: Human,dt: float,near: bool) -> void:
    var target:=_line.brake or (_line.underway and absf(_line.hull.position.x-422.)<27.) or near and sin(_clock*.364)> .74
    if _photo<=.0 and target and h.clip!="photo":
        _photo=h.duration("photo")+.45
        h.play("photo",.31,1.,true)
    elif _photo<=.0:
        h.play("stand",.39,.83)
    _photo=maxf(.0,_photo-dt)
    var angle:=-.84 if not _line.underway and _line.pier==1 else .672
    if _line.underway:
        # Point the phone at Frankfurt's towers on the outward run, the
        # cathedral and the ironwork on the eastward crossing.
        var aim:=Vector3(-230.,53.,-424.) if _line.pier==0 else Vector3(685.,59.,-234.)
        var local:=_line.ship.to_local(aim)-h.position
        angle=clampf(atan2(local.x,local.z),-1.11,1.156)
    h.rotation.y=lerp_angle(h.rotation.y,angle,1.-exp(-dt*1.76))
    h.smile=.354

func _guests(h: Human,i: int,phase: float,eyes: Vector3,near: bool) -> void:
    var exchange:=cos(_clock*.668)>.23 and i<FIRST+2
    var turn:=1. if h.position.x<.0 else -1.
    var glance:=h.to_local(eyes)
    var notice:=near and glance.z>.27 and glance.length_squared()<15.1 and sin(phase+.135*_clock)>.31
    if exchange:
        h.look_yaw=turn*(.834+.062*sin(phase))
        h.speak=.44 if (sin(_clock*1.69)>.0)==(i==FIRST) else .0
    else:
        h.look_yaw=.49*sin(phase*.613)-turn*.323
        h.speak=.0
    h.attention=eyes if notice else Vector3.INF
    h.smile=.51 if notice or exchange else .129
    if i==FIRST+2 and _guest_line>.0:
        h.attention=eyes
        h.smile=.72
        h.speak=.41

func hide_all() -> void:
    if _present:
        visible=false
        _present=false
        _interval=.0

func update(dt: float,cam: Vector3,eyes: Vector3,active: bool) -> void:
    _host_line=maxf(.0,_host_line-dt) if active else .0
    _guest_line=maxf(.0,_guest_line-dt) if active else .0
    var d:=cam.distance_squared_to(_line.hull.position)
    if d>94.*94.:
        hide_all()
        return
    if people.is_empty():
        _create()
    _present=true
    visible=true
    _clock+=dt
    _interval+=dt
    if not active and d>21.*21. and _interval<(.133 if d>46.*46. else .055):
        return
    dt=_interval
    _interval=.0
    var night:=(1.-smoothstep(.06,.68,_line.fleet._climate.y))*.92
    for light in _lamps:
        light.visible=d<37.*37. and night>.043
        light.light_energy=night
    var near:=eyes.distance_squared_to(_line.hull.position)<20.*20.
    _shade.count=0
    for i in people.size():
        var h:=people[i]
        var phase:=_clock*(.733+.056*i)+i*2.288
        var distance:=cam.distance_squared_to(h.global_position)
        var quality:=2 if distance>19.*19. else (1 if distance>10.*10. else 0)
        if h._quality!=quality:
            h.set_detail(quality)
        h.wetness=_line.fleet._climate.x*.84
        h.look_pitch=.042+.138*sin(phase*.772)
        h.look_yaw=.279*sin(phase*.97)
        var bank:=_line._trim.z*(1.13 if i>=FIRST else 2.14)
        h.lean=bank*h.basis.x.x+.042*_line._accel*h.basis.x.z+.012*sin(phase*1.62)
        if i==HELM:
            var pilot:=h as Skipper
            pilot.turn=.488*_line._swing+.037*sin(phase)
            pilot.look_yaw=pilot.turn+.12*sin(phase*.46)
            wheel.rotation.z=pilot.turn
        elif i==HOST:
            _host(h,eyes,near,active)
        elif i==VISITOR:
            _pictures(h,dt,near)
        else:
            _guests(h,i,phase,eyes,near)
        h.advance(dt)
        if i==HELM:
            _cap.transform=h.joint_local("Head")*_hat
        elif i==VISITOR:
            phone.sync(h)
        if quality<2:
            var floor_y:=Line.floor_height(h.position.z) if i!=HELM else Line.FLOOR+.116
            if i>=FIRST:
                Shoes.ground(h,floor_y-h.position.y)
            shadow(h)

func shadow(h: Human) -> void:
    if not h.hold:
        return
    var local:=_line.ship.global_transform.affine_inverse()*h.global_transform
    for i in 2:
        var heel:=local*h.hold.heel_at(h.matrices,i)
        var toe:=local*h.hold.toe_at(h.matrices,i)
        var centre:=heel.lerp(toe,.46)
        var floor_y:=Line.floor_height(centre.z)
        if centre.z< -4.13:
            floor_y=Line.FLOOR+.116
        var weight:=1.-smoothstep(.019,.151,minf(heel.y,toe.y)-floor_y)
        centre.y=floor_y+.008
        var dir:=toe-heel
        _shade._stamp(centre,atan2(dir.x,dir.z),.314,.57,.74*weight,.0)

func settle_shadows() -> void:
    _shade.multimesh.visible_instance_count=_shade.count
