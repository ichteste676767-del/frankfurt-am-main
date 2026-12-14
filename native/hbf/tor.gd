extends Node3D
## Street and concourse share the same three automatic doors. Coordinates
## here and in request() are in metres relative to the centre entrance.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DIR := "res://content/hbf/schnitt/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
const CLEAR_HEIGHT := 2.73
var _frame := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _camera: Camera3D
var _bays := PackedFloat32Array()
var _leaves: Array[StaticBody3D] = []
var _track := .0
var _width := .0
var _throw := .0
var _phase := Vector3.ZERO
var _delay := Vector3.ZERO
var _travel := Vector3.ZERO
var _previous := Vector3.INF
var _weather := Vector2.INF
var _rollers: Array[AudioStreamPlayer3D] = []
var _direction := Vector3i.ZERO

func setup(game) -> void:
    if not _leaves.is_empty():
        return
    var file := Pack.new(DIR+"tor.pack")
    _bays = PackedFloat32Array(file.header.bays)
    _track = file.header.track
    _width = file.header.leaf
    _throw = file.header.travel
    _frame.shader = preload("res://hbf/tor.gdshader")
    _glass.shader = preload("res://hbf/tor_glas.gdshader")
    for material in [_frame,_glass]:
        material.set_shader_parameter("patina",Pack.texture("res://content/vorplatz/patina.png"))
        material.set_shader_parameter("print_mask",Pack.texture(DIR+"gravur.png"))
    if game and "camera" in game:
        _camera = game.camera
    if FileAccess.file_exists(DIR+"reflex.webp"):
        _glass.set_shader_parameter("forecourt",Pack.texture(DIR+"reflex.webp"))
    if game and "klang" in game and game.klang and game.klang.mix and game.klang.mix.body:
        _sound(game.klang.mix.body)
    for row in file.header.surfaces:
        var item := MeshInstance3D.new()
        item.name = row.id
        item.mesh = Props.mesh(file,LAYOUT)
        item.material_override = _glass if row.glass else _frame
        item.visibility_range_end = row.end
        item.visibility_range_end_margin = minf(16.,row.end*.09)
        if row.glass or row.id == "Beschlaege":
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # The renderer otherwise culls the moving pane at its rest position.
        var bounds := item.mesh.get_aabb()
        bounds.position.z -= _throw
        bounds.size.z += 2.*_throw
        item.custom_aabb = bounds
        add_child(item)
    assert(file.done())
    _barrier(file.header.jamb)

func _sound(bus: StringName) -> void:
    var clip := AudioStreamWAV.new()
    clip.format = AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate = 24000
    clip.data = FileAccess.get_file_as_bytes(DIR+"rollen.pcm")
    for z in _bays:
        var source := AudioStreamPlayer3D.new()
        source.stream = clip
        source.bus = bus
        source.position = Vector3(_track,2.85,z)
        source.max_distance = 13.5
        source.unit_size = 3.2
        source.volume_db = -15.5
        source.max_db = -13.
        add_child(source)
        _rollers.append(source)

func _barrier(jamb: float) -> void:
    var wall := Props.wall(self)
    wall.name = "Laibungen"
    var start := -17.
    for i in 4:
        var stop := _bays[i]-jamb if i<3 else 17.
        Props.box(wall,Vector3(.191,CLEAR_HEIGHT*.5,(stop+start)*.5),Vector3(.484,CLEAR_HEIGHT,stop-start))
        if i==3:
            break
        start = _bays[i]+jamb
        for side in [-1,1]:
            var leaf := Props.wall(self)
            leaf.name = "Fluegel_%d_%s" % [i,"L" if side==1 else "R"]
            leaf.position = Vector3(_track,CLEAR_HEIGHT*.5,_bays[i]+side*_width*.5)
            Props.box(leaf,Vector3.ZERO,Vector3(.127,CLEAR_HEIGHT,_width))
            _leaves.append(leaf)
    Props.box(wall,Vector3(.19,(11.75+CLEAR_HEIGHT)*.5,.0),Vector3(.494,11.75-CLEAR_HEIGHT,34.))
    # The dressed masonry projects beyond the original survey footprint.
    # Follow the central plinths and the stepped returns out to each wing.
    for sign_ in [-1,1]:
        Props.box(wall,Vector3(.803,.551,sign_*4.535),Vector3(1.035,1.102,2.638))
        Props.box(wall,Vector3(.711,6.426,sign_*4.535),Vector3(.86,10.648,2.424))
        for step in [[12.398,12.638,1.257],[12.638,13.775,2.251],
                     [13.775,14.18,3.376],[14.18,15.31,3.599],[15.31,17.,4.375]]:
            var start_z: float = step[0]
            var stop_z: float = step[1]
            var depth: float = step[2]-.27
            Props.box(wall,Vector3(.27+depth*.5,5.875,sign_*(start_z+stop_z)*.5),Vector3(depth,11.75,stop_z-start_z))

# Passengers approaching from either side can share the door sensor.
func request(local_position: Vector3) -> void:
    if absf(local_position.x-_track)>3.54 or absf(local_position.y)>2.47:
        return
    for i in 3:
        if absf(local_position.z-_bays[i])<2.21:
            _delay[i] = .94

# Linear travel between two short ramps avoids the high peak speed and
# long tail of a full ease. Reversals always use the current phase.
static func _distance(t: float) -> float:
    const RAMP := .19
    var q := minf(t,1.-t)
    var d := (q*q/(2.*RAMP) if q<RAMP else q-.5*RAMP)/(1.-RAMP)
    return d if t<.5 else 1.-d

func _camera_at_door(player: Vector3) -> float:
    if not _camera or absf(player.x)>6.3:
        return INF
    var eye := to_local(_camera.global_position)
    var target := player + Vector3.UP*1.6
    var delta := eye.x-target.x
    var weight := clampf((_track-target.x)/delta,.0,1.) if absf(delta)>.001 else 1.
    var p := target.lerp(eye,weight)
    return p.z if absf(p.x-_track)<.38 and p.y<CLEAR_HEIGHT+.23 else INF

func tick(dt: float, local_player: Vector3, daylight: float, rain: float) -> void:
    var weather := Vector2(daylight,rain)
    if _weather.distance_squared_to(weather)>.000001:
        _weather = weather
        _frame.set_shader_parameter("climate",weather)
        _glass.set_shader_parameter("climate",weather)
    var x := absf(local_player.x-_track)
    var jump := _previous.distance_squared_to(local_player)>4.
    var approaching := .0 if jump or dt<=.0 else (absf(_previous.x-_track)-x)/dt
    _previous = local_player
    # Look further down the approach for a runner. A player strolling
    # parallel to the façade doesn't set all three sensors off.
    var fast := smoothstep(2.18,5.63,approaching)
    var radius := 3.14+2.58*fast
    var camera_z := _camera_at_door(local_player) if not _travel.is_zero_approx() else INF
    var old := _travel
    for i in 3:
        var z := absf(local_player.z-_bays[i])
        if absf(local_player.y)<2.57 and x<radius and z<2.18+.82*(1.-smoothstep(.0,1.68,x)):
            _delay[i] = .98
        elif _phase[i]>.0 and absf(camera_z-_bays[i])<1.89:
            # Release only when the entire shoulder boom has passed, even
            # when the player stops just inside and looks back at the plaza.
            _delay[i] = maxf(_delay[i],.41)
        else:
            _delay[i] = maxf(.0,_delay[i]-dt)
        var opening := _delay[i]>.0
        var speed := (1.07+.24*fast) if opening else .79
        var next := move_toward(_phase[i],1. if opening else .0,dt*speed)
        if opening and z<1.93:
            # A map arrival directly on the threshold cannot spawn inside
            # a collider. Normal approaches reach full travel well before it.
            if jump and x<1.77:
                next = 1.
            else:
                next = maxf(next,1.-smoothstep(.56,1.37,x))
        if next == _phase[i]:
            _direction[i] = 0
            continue
        if not _rollers.is_empty():
            var direction := 1 if opening else -1
            # Start on the matching part of the one-shot on a reversal.
            # Skip arrivals directly on the threshold and silent resets.
            _rollers[i].pitch_scale = speed
            if dt>.0 and not jump and _direction[i]!=direction:
                _rollers[i].play(_phase[i] if opening else 1.-_phase[i])
            _direction[i] = direction
        _phase[i] = next
        _travel[i] = _distance(next)*_throw
        var edge := _width*.5+_travel[i]
        _leaves[2*i].position.z = _bays[i]-edge
        _leaves[2*i+1].position.z = _bays[i]+edge
    if _travel != old:
        _frame.set_shader_parameter("travel",_travel)
        _glass.set_shader_parameter("travel",_travel)
