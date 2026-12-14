extends Node3D
## Street-level west lobby. Its local origin is the centre of the round tower.
## The terminal, leaves and moving cabin at z=7.9 belong to the lift.
const Cut = preload("res://pforte/schnitt.gd")
const Props = preload("res://world/props.gd")
const Pack = preload("res://packed.gd")
const SURFACE = preload("res://pforte/pforte.gdshader")
const GLASS = preload("res://pforte/glas.gdshader")
const DIR := "res://content/pforte/"
const STREET := 15.703
const MAX_DETAIL := 102.
const PREPARE := 166.
const DROP := 270.
const FINE := preload("res://fx/mirror.gd").FINE_DETAIL

var game
var hall: Node3D
var lit := ShaderMaterial.new()
var clear := ShaderMaterial.new()
var _leaves: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _last_minutes := -1.
var _motor: AudioStreamPlayer3D
var _sound: Array[AudioStreamWAV] = []
var _sky := -1.
var _time := 0.
var _open := 0.
var _welcome := .0
var _lamps: Array[OmniLight3D] = []
var _delay := 0.
var _awake := false
var _far: MeshInstance3D
var _pending := -1
var _prepared: Array = []

static func frame() -> Transform3D:
    return Transform3D(Basis(Vector3.UP,Cut.YAW),Cut.ORIGIN)

func setup(app) -> void:
    game = app
    name = "Pforte"
    global_transform = frame()
    if game.city.sectors.has("hochhaus"):
        _retain_canopy(game.city.sectors.hochhaus)
    # Cover the incision even on an unloaded street. One shadowless distant
    # pane, swapped for the lit vestibule long before the player reaches it.
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color.html("273432")
    mat.metallic = .41
    mat.roughness = .49
    _far = Props.box_mesh(self,Vector3(0.,1.89,15.383),Vector3(8.99,3.8,.28),mat)
    _far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _far.visibility_range_end = 802.
    if game.player:
        tick(.0)

func _retain_canopy(tower: Node3D) -> void:
    var old := tower.get_node_or_null("Bankeingänge/Portale") as MeshInstance3D
    if not old:
        return
    var source: ArrayMesh = old.mesh as ArrayMesh
    var arrays := source.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var f: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var keep := 0
    var basis := global_transform.affine_inverse() * old.global_transform
    for i in range(0,f.size(),3):
        var mid := basis * ((v[f[i]] + v[f[i+1]] + v[f[i+2]])/3.)
        if absf(mid.x)<1.49 and mid.y<3.13 and mid.z>16.09 and mid.z<16.39:
            continue
        if keep != i:
            f[keep] = f[i]
            f[keep+1] = f[i+1]
            f[keep+2] = f[i+2]
        keep += 3
    if keep == f.size():
        return
    f.resize(keep)
    arrays[Mesh.ARRAY_INDEX] = f
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(0))
    old.mesh = mesh

func _material(row: Dictionary) -> Material:
    return clear if str(row.key).ends_with("Glas") else lit

# Decode only the three local bitmaps and compressed visibility field on
# the approach. No renderer handles or scene nodes cross this worker.
static func _prepare(out: Array) -> void:
    for label in ["korn","druck","licht"]:
        var image := Pack.image(DIR+label+".png")
        Pack.prepare(image)
        out.append(image)
    var raw := FileAccess.get_file_as_bytes(DIR+"raum.ao").decompress(192*96*192,FileAccess.COMPRESSION_ZSTD)
    assert(raw.size()==192*96*192)
    var planes: Array[Image] = []
    for z in 192:
        var bytes := raw.slice(z*18432,(z+1)*18432)
        planes.append(Image.create_from_data(192,96,false,Image.FORMAT_R8,bytes))
    out.append(planes)

static func _volume(planes: Array[Image]) -> ImageTexture3D:
    var volume := ImageTexture3D.new()
    if volume.create(Image.FORMAT_R8,192,96,192,false,planes)!=OK:
        push_error("Schatten der Pforte fehlen.")
    return volume

func _load_hall() -> void:
    if _prepared.is_empty():
        _prepare(_prepared)
    var grain := ImageTexture.create_from_image(_prepared[0])
    lit.shader = SURFACE
    lit.set_shader_parameter("korn",grain)
    lit.set_shader_parameter("druck",ImageTexture.create_from_image(_prepared[1]))
    lit.set_shader_parameter("visibility",_volume(_prepared[3]))
    lit.set_shader_parameter("floor_lights",ImageTexture.create_from_image(_prepared[2]))
    _prepared.clear()
    clear.shader = GLASS
    clear.set_shader_parameter("korn",grain)
    hall = Props.build(self,DIR+"foyer.area",_material,false)
    for key in ["Uhrwerk","Ausbau","Stunde","Minute","Sekunde"]:
        hall.get_node(key).layers = FINE
    var body := Props.wall(hall)
    for box in hall.get_meta("details").boxes:
        Props.box(body,Vector3(box[0],box[1],box[2]),Vector3(box[3],box[4],box[5]),box[6])
    for key in ["Links","LinksGlas","Rechts","RechtsGlas"]:
        _leaves.append(hall.get_node(key))
    # A thin solid travels with each glass leaf, including its lateral
    # parking pocket. The player sensor gives the chase camera room first.
    for i in [0,2]:
        var pane := Props.wall(_leaves[i])
        pane.name = "Scheibe"
        Props.box(pane,Vector3(-.654 if i==0 else .654,1.42,STREET),Vector3(1.307,2.838,.069))
    for key in ["Stunde","Minute","Sekunde"]:
        var hand := hall.get_node(key) as Node3D
        _hands.append(hand)
        hand.position = Vector3(3.987 - _hands.size()*.011,2.615,11.694)
    _soundtrack()
    _lamp(Vector3(0.,2.85,11.67),.745,5.25,"ffe0be")
    _lamp(Vector3(-2.39,2.77,11.504),.416,3.93,"ffdfbc")
    _lamp(Vector3(2.42,2.69,11.81),.409,3.682,"ffe9c3")
    _lamp(Vector3(0.,2.59,8.732),.425,3.367,"ffe2bb")
    _lamp(Vector3(0.,2.792,16.844),.623,4.523,"ffe2bf")

func _lamp(at: Vector3,energy: float,radius: float,tint: String) -> void:
    var lamp := OmniLight3D.new()
    lamp.position = at
    lamp.light_color = Color.html(tint)
    lamp.light_energy = energy*(.72 if at.z<15. else 1.)
    lamp.omni_range = radius
    lamp.omni_attenuation = 1.59
    lamp.light_size = .163
    lamp.light_volumetric_fog_energy = .12
    lamp.light_bake_mode = Light3D.BAKE_DISABLED
    lamp.distance_fade_enabled = true
    lamp.distance_fade_begin = 26.
    lamp.distance_fade_length = 9.
    _lamps.append(lamp)
    lamp.set_meta("nominal",energy)
    hall.add_child(lamp)
    lamp.light_specular = .008 if at.z<9. or at.z>15. else .055

func _soundtrack() -> void:
    if not "klang" in game or not game.klang.mix or game.klang.mix.body==&"":
        return
    for part in ["auf","zu"]:
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.mix_rate = 24000
        clip.data = FileAccess.get_file_as_bytes(DIR+part+".pcm")
        _sound.append(clip)
    _motor = AudioStreamPlayer3D.new()
    _motor.bus = game.klang.mix.body
    _motor.position = Vector3(0.,2.36,STREET)
    _motor.unit_size = 1.65
    _motor.max_distance = 13.
    _motor.panning_strength = .736
    _motor.volume_db = -12.8
    hall.add_child(_motor)

func _slide(local: Vector3,dt: float) -> void:
    var gap := absf(local.z-STREET)
    if absf(local.x)<2.435 and local.z>11.18 and local.z<18.84 and local.y<2.8 and local.y>-.6:
        _delay = 1.08
    else:
        _delay = maxf(0.,_delay-dt)
    var value := move_toward(_open,1. if _delay>0. else 0.,dt*(1.986 if _delay>0. else 1.36))
    # A sprint, high-speed camera cut or fast travel must not leave the
    # arriving resident inside a shut pair of glass leaves.
    if gap<1.88 and absf(local.x)<1.92 and _delay>0.:
        value = maxf(value,1.-smoothstep(.74,1.88,gap))
    if is_equal_approx(value,_open):
        return
    if not _motor and _open<=.0:
        _soundtrack()
    if _motor and dt>0. and local.distance_squared_to(_motor.position)<121.:
        if _open<=.0 or (_open>=1. and value<_open):
            _motor.stream = _sound[0 if _open<=.0 else 1]
            _motor.play()
    _open = value
    lit.set_shader_parameter("opening",_open)
    var along := smoothstep(.0,1.,_open)*1.327
    for i in _leaves.size():
        _leaves[i].position.x = along * (-1. if i<2 else 1.)

func tick(dt: float) -> void:
    var player: Vector3 = game.player.global_position
    var distance := player.distance_squared_to(Cut.ORIGIN)
    if distance > MAX_DETAIL*MAX_DETAIL and game.camera:
        distance = minf(distance,game.camera.global_position.distance_squared_to(Cut.ORIGIN))
    if _pending>=0:
        if distance>34.*34. and not WorkerThreadPool.is_task_completed(_pending):
            return
        _finish_job()
    if distance > (MAX_DETAIL+9.)*(MAX_DETAIL+9.):
        if _awake:
            hall.visible = false
            _delay = 0.
            _slide(Vector3(0.,0.,99.),1.)
            _far.visible = true
            _awake = false
        if distance>DROP*DROP:
            if hall:
                _release_hall()
            elif not _prepared.is_empty():
                _prepared.clear()
        elif distance<PREPARE*PREPARE and not hall and _prepared.is_empty():
            _pending = WorkerThreadPool.add_task(_prepare.bind(_prepared),false,"Main Tower · Pforte")
        return
    if not _awake:
        if distance > MAX_DETAIL*MAX_DETAIL:
            return
        if not hall:
            _load_hall()
        hall.visible = true
        _far.visible = false
        _awake = true
    var sky: float = game.city.weather.daylight
    if absf(_sky-sky)>.002:
        _sky = sky
        lit.set_shader_parameter("daylight",sky)
        clear.set_shader_parameter("daylight",sky)
    var local := to_local(player)
    if local.z< -28. or local.z>47. or absf(local.x)>37. or local.y>33.:
        if _open>0.:
            _slide(local,dt)
        return
    var h: float = game.city.weather.hours
    var m := floorf(h*3600.) / 60.
    if not is_equal_approx(m,_last_minutes):
        _last_minutes = m
        var unit := Basis(Vector3.UP,-PI/2.)
        for k in _hands.size():
            var divisor: float = [720.,60.,1.][k]
            _hands[k].basis = unit * Basis(Vector3.BACK,-TAU*fposmod(m,divisor)/divisor)
    # Occupancy brings the low-level welcome lighting up gradually. The
    # entrance and floor map remain visible from a dark street throughout.
    var inside := absf(local.x)<4.39 and local.z>5. and local.z<18.2 and absf(local.y)<3.
    var welcome := move_toward(_welcome,1. if inside else .0,dt*(1.09 if inside else .31))
    if not is_equal_approx(welcome,_welcome):
        _welcome = welcome
        var fade := smoothstep(.0,1.,welcome)
        lit.set_shader_parameter("welcome",fade)
        for lamp in _lamps:
            if lamp.position.z<15.:
                lamp.light_energy = float(lamp.get_meta("nominal"))*lerpf(.72,1.,fade)
    _time += dt
    lit.set_shader_parameter("seconds",_time)
    _slide(local,dt)

func _release_hall() -> void:
    hall.queue_free()
    hall = null
    _hands.clear()
    _lamps.clear()
    _welcome = .0
    _leaves.clear()
    _sound.clear()
    _motor = null
    lit = ShaderMaterial.new()
    clear = ShaderMaterial.new()
    _sky = -1.
    _last_minutes = -1.
    _open = 0.
    _delay = 0.

func _finish_job() -> void:
    WorkerThreadPool.wait_for_task_completion(_pending)
    _pending = -1

func _exit_tree() -> void:
    if _pending>=0:
        _finish_job()
    _prepared.clear()
