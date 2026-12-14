extends RefCounted
## Outside the train the baked crowd covers all twelve travellers with three
## surfaces. In the nearby carriage use the same actors, seats and clothing,
## but keep their face rigs, hands, gaze and individual motion capture.
const Human = preload("res://humans/human.gd")
const Model = preload("res://humans/model.gd")
const Shoes = preload("res://world/tram_schuhe.gd")
# id, side, row, facing. Coordinates match tram-kasten.mjs.
const CHAIRS := [
    [["brille",-1,-3.345,-1],["tuch",-1,.808,1],["student",1,-.897,1]],
    [["tourist",-1,-2.746,1],["studentin",-1,1.774,1],["gruen",1,-3.65,1],["rentner",1,3.657,-1]],
    [["buero",-1,-4.249,1],["oma",1,-.044,1],["jogger",1,1.771,-1]]
]
var _cars: Array = [null,null,null]
var _riders: Array = [[],[],[]]
var _contact: Array = [null,null,null]
var _ready := false
var _load: Array = [.0,.0,.0]
var _timer := .0
var _aboard := -1
var _guest: Human
var _floor := Shoes.AISLE

func board(cars: Array,index: int) -> void:
    _aboard = index
    _guest = null
    _timer = .0
    # The first frame of a direct map trip is already inside the car.
    # Install its live occupants before that frame, including after warps.
    if _aboard>=0 and Model.cast.has("tourist"):
        for i in cars.size():
            _switch(i,cars[i],i==_aboard)

func _actor(group: Node3D,id: String,clip: String,index: int,phase: float) -> Human:
    var h := Human.new()
    h.name = id.capitalize()
    group.add_child(h)
    h.setup(id,0,phase)
    Shoes.prepare(h)
    h.play(clip,.0,.74+.22*phase,true)
    h.seek(h.duration()*phase)
    h.advance(.001)
    # These actors never sprint, fall or jump. Tight boxes avoid submitting
    # a full body behind the camera when looking through the opposite door.
    for part in h.parts.values():
        part.custom_aabb = AABB(Vector3(-.44,-.096,-.38),Vector3(.88,1.66,1.24)) if clip=="sit" else AABB(Vector3(-.47,-.08,-.42),Vector3(.94,2.1,.94))
    _riders[index].append(h)
    return h

func _make(index: int,car: Node3D) -> void:
    var group := Node3D.new()
    group.name = "Fahrgäste"
    car.add_child(group)
    _cars[index] = group
    _contact[index] = Shoes.Contact.new()
    group.add_child(_contact[index])
    for row in CHAIRS[index]:
        var phase := fposmod((index*4+_riders[index].size()+3)*.61803,1.)
        var h := _actor(group,row[0],"sit",index,phase)
        h.rotation.y = PI if row[3]<0 else .0
        # The cushions are 1.067 m above the rail. The footwell is on the
        # bogie cover, NOT the central low floor. Use pelvis-space registration
        # to keep the back and the thighs on the seat for each individual rig.
        var pelvis := Vector3(.819*row[1],1.192,row[2]+.051*row[3])
        h.position = pelvis-h.basis*h.matrices[0].origin
        Shoes.ground(h,Shoes.DECK-h.position.y)
    if index!=0:
        var middle := index==1
        var standing := _actor(group,"pulli" if middle else "leder","arms_crossed" if middle else "stand",index,.36)
        standing.position = Vector3(.073,.377,2.16 if middle else -3.865)
        standing.rotation.y = -.56 if middle else PI+.31
    # The body shells cast daylight shadows. Only the near people and the
    # local player need supplementary interior light from the ceiling strips.
    for side: float in [-1.,1.]:
        var light := OmniLight3D.new()
        light.light_bake_mode = Light3D.BAKE_DISABLED
        light.light_color = Color("fff0da")
        light.light_energy = .83
        light.light_specular = .43
        light.light_cull_mask = (1<<15) | (1<<10) | (1<<11)
        light.light_volumetric_fog_energy = .0
        light.omni_range = 4.65
        light.omni_attenuation = 1.23
        light.position = Vector3(.12*side,2.413,1.865*side)
        group.add_child(light)

func _switch(i: int,car: Node3D,on: bool) -> void:
    var group: Node3D = _cars[i]
    if not group:
        if not on:
            return
        _make(i,car)
        group = _cars[i]
    elif group.visible==on:
        return
    group.visible = on
    # The driver's baked performance is confined to the front console.
    if i==0:
        car.get_node("people").set_instance_shader_parameter("driver_only",on)
    else:
        car.get_node("people").visible = not on

func update(cars: Array,cam: Vector3,player: Vector3,speed: float,accel: float,dt: float,clock: float,doors: float,roll: float) -> void:
    if not _ready:
        if not Model.cast.has("tourist"):
            return
        _ready = true
        if _aboard>=0 and not _cars[_aboard]:
            board(cars,_aboard)
    _timer -= dt
    if _timer<=.0 and _aboard<0:
        _timer = .076
        var best := INF
        var chosen := -1
        for i in cars.size():
            var p: Vector3 = cars[i].to_local(cam).abs()
            var d := p.x*p.x+pow(maxf(.0,p.z-3.63),2.)
            # Keep the active car while passing the joint between sections.
            if _cars[i] and _cars[i].visible:
                d -= 2.
            if d<best:
                chosen = i
                best = d
        for i in cars.size():
            _switch(i,cars[i],i==chosen and best<67.)
    for i in cars.size():
        if not _cars[i] or not _cars[i].visible:
            continue
        var shadows: Shoes.Contact = _contact[i]
        shadows.count = 0
        _load[i] = lerpf(_load[i],accel,1.-exp(-dt*5.36))
        for k in _riders[i].size():
            var h: Human = _riders[i][k]
            var phase: float = clock*(.524+.031*k)+k*2.74+i
            var stands := h.clip!="sit"
            _look(h,player,phase,k,doors)
            # The rear section faces backwards. Resolve the vehicle load
            # along each passenger's shoulders and along the gaze, so two
            # people facing one another both react in the same direction.
            var load: float = _load[i]*(-1. if i==2 else 1.)*(.053 if stands else .021)
            var bank := roll*(-1. if i==2 else 1.)*(2.71 if stands else 1.16)
            h.lean = sin(phase*2.2)*.012+load*h.basis.x.z+bank*h.basis.x.x
            h.lean += sin(clock*6.14+k)*speed*.00062
            h.advance(dt)
            _pitch(h,-load*h.basis.z.z-bank*h.basis.z.x)
            Shoes.ground(h,(Shoes.AISLE if stands else Shoes.DECK)-h.position.y)
            Shoes.shadow(shadows,h,Shoes.AISLE if stands else Shoes.DECK)
        if dt<=.0 and i==_aboard and is_instance_valid(_guest):
            Shoes.shadow(shadows,_guest,_floor)
        shadows.multimesh.visible_instance_count=shadows.count

func _look(h: Human,player: Vector3,phase: float,index: int,doors: float) -> void:
    var window := signf(h.position.x)*signf(h.basis.z.z)
    var passing := smoothstep(-.23,.57,sin(phase+.79))
    var stop := doors*smoothstep(-.36,.41,cos(phase*1.67))
    var pause := smoothstep(.49,.8,cos(phase*.71+2.36))
    h.look_yaw = window*(.58*passing-.21)+.126*sin(phase*1.48)
    h.look_pitch = -.11+.126*sin(phase*.82+2.42)-.32*pause
    # One person checks the overhead repeater as the door opens. Someone
    # across the aisle glances at the new arrival, then looks away again.
    if index%2==0:
        h.look_pitch = lerpf(h.look_pitch,.207,stop)
        h.look_yaw = lerpf(h.look_yaw,-.37*window,stop)
    var eyes := player+Vector3.UP*1.538
    if _aboard>=0 and is_instance_valid(_guest):
        eyes = _guest.eyes_world()
    var gaze := h.to_local(eyes)
    var near := gaze.z>.22 and gaze.length_squared()<14.44
    var notices := near and (cos(phase*1.193)>.894 or (index%2==1 and stop>.62))
    h.attention = eyes if notices else Vector3.INF
    h.smile = .21 if notices else .0

func _pitch(h: Human,angle: float) -> void:
    if absf(angle)<.001:
        return
    var tilt := Basis(Vector3.RIGHT,angle)
    var hip := h.matrices[0].origin
    var around := Transform3D(tilt,hip-tilt*hip)
    var first: int = h.slots.LeftUpLeg
    var last: int = h.slots.RightToeBase
    for j in range(1,h.matrices.size()):
        if j>=first and j<=last: continue
        h.matrices[j] = around*h.matrices[j]
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])

func contact(actor: Human,floor_y: float) -> void:
    if _aboard<0 or not _contact[_aboard]:
        return
    _guest = actor
    _floor = floor_y
    var shadows: Shoes.Contact = _contact[_aboard]
    Shoes.shadow(shadows,actor,floor_y)
    shadows.multimesh.visible_instance_count=shadows.count
