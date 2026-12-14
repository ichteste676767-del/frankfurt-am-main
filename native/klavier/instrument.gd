extends Node3D
## Built by tools/native/klavier_bau.py in metres. Only two surfaces, including
## contact underneath the instrument. No per-note render or physics objects.
const FILE := "res://content/klavier/"
const Packed = preload("res://packed.gd")
const VARNISH = preload("res://klavier/lack.gdshader")
const SHADOW = preload("res://klavier/schatten.gdshader")
var material := ShaderMaterial.new()
var body := StaticBody3D.new()
var depth := PackedFloat32Array()
var pedal := .0
var _day := -1.
var _fade := 1.
var _pads := PackedVector4Array()
var _playing:=false
var _guide := -1

static func black(n: int) -> bool:
    return n%12 in [1,3,6,8,10]

static func at(n: int) -> float:
    var steps: int = int(n/12.)*7 + [0,1,1,2,2,3,4,4,5,5,6,6][n%12]
    var extra := .0
    match n%12:
        1: extra=.0024
        3: extra=-.0024
        6: extra=.0026
        10: extra=-.0026
    return (38.-float(steps)-(.0 if black(n) else .5))*.0235+extra

func _case() -> ArrayMesh:
    var source := FileAccess.open(FILE+"korpus.bin",FileAccess.READ)
    var length := source.get_32()
    var raw := source.get_buffer(source.get_length()-4).decompress(length,FileAccess.COMPRESSION_ZSTD)
    assert(raw.size()==length)
    var count := raw.decode_u32(0)
    var mesh_data := []
    mesh_data.resize(Mesh.ARRAY_MAX)
    mesh_data[Mesh.ARRAY_VERTEX] = raw.slice(8,8+count*12).to_vector3_array()
    mesh_data[Mesh.ARRAY_NORMAL] = raw.slice(8+count*12,8+count*24).to_vector3_array()
    mesh_data[Mesh.ARRAY_TEX_UV] = raw.slice(8+count*24,8+count*32).to_vector2_array()
    mesh_data[Mesh.ARRAY_INDEX] = raw.slice(8+count*32).to_int32_array()
    assert(mesh_data[Mesh.ARRAY_INDEX].size()==raw.decode_u32(4))
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh_data)
    return mesh

func _shape(points: Array, low: float, high: float, lid:=false) -> void:
    var hull := ConvexPolygonShape3D.new()
    var cloud := PackedVector3Array()
    for xz in points:
        cloud.append(Vector3(xz.x,low,xz.y))
        cloud.append(Vector3(xz.x,high + (.64*(.759-xz.x) if lid else .0),xz.y))
    hull.points=cloud
    hull.margin=.004
    var obj:=CollisionShape3D.new()
    obj.shape=hull
    body.add_child(obj)

func build() -> void:
    depth.resize(88)
    var shell:=MeshInstance3D.new()
    shell.name="Konzertflügel"
    shell.mesh=_case()
    shell.layers=1<<15
    material.shader=VARNISH
    material.set_shader_parameter("harp",Packed.texture(FILE+"guss.webp"))
    material.set_shader_parameter("key_depth",depth)
    shell.material_override=material
    add_child(shell)
    var foot:=MeshInstance3D.new()
    foot.name="Bodenkontakt"
    var plane:=PlaneMesh.new()
    plane.size=Vector2(3.4,4.91)
    plane.center_offset=Vector3(0.,.0028,.99)
    foot.mesh=plane
    foot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var fade:=ShaderMaterial.new()
    fade.shader=SHADOW
    foot.material_override=fade
    add_child(foot)
    body.collision_layer=1
    body.collision_mask=0
    add_child(body)
    _shape([Vector2(-.342,-.777),Vector2(.342,-.777),Vector2(.342,-.437),Vector2(-.342,-.437)],.0,.496)
    _shape([Vector2(-.76,-.105),Vector2(.76,-.105),Vector2(-.76,.55),Vector2(.76,.55)],.0,.978)
    _shape([Vector2(-.76,.55),Vector2(.76,.55),Vector2(.76,1.3),Vector2(-.49,1.29),
        Vector2(-.68,1.032),Vector2(-.76,.82)],.0,1.012,true)
    _shape([Vector2(-.5,1.26),Vector2(.76,1.26),Vector2(.76,2.14),Vector2(.68,2.42),
        Vector2(.51,2.597),Vector2(.29,2.648),Vector2(.023,2.546),Vector2(-.17,2.323),
        Vector2(-.24,1.818)],.0,1.012,true)

func lighting(day: float, lit: bool,dt:=1.) -> void:
    var fade:=move_toward(_fade,1. if lit else .0,dt*3.86)
    if absf(day-_day)<.008 and _fade==fade: return
    _day=day
    _fade=fade
    material.set_shader_parameter("daylight",day)
    material.set_shader_parameter("lamps",_fade)

func fingers(actor,offset:=Vector3.ZERO) -> void:
    var at_keys: bool=actor!=null and actor.blend>.78
    if at_keys!=_playing:
        material.set_shader_parameter("playing",at_keys)
        _playing=at_keys
    if not at_keys: return
    _pads.resize(10)
    for i in 10:
        var p: Vector3=(actor.left.tips[i] if i<5 else actor.right.tips[i-5])+offset
        _pads[i]=Vector4(p.x,p.y,p.z,.0)
    material.set_shader_parameter("pads",_pads)
    material.set_shader_parameter("left_wrist",actor.left.wrist)
    material.set_shader_parameter("right_wrist",actor.right.wrist)

func action(dt: float, held: Dictionary, sustain: bool, guide: int) -> void:
    var dirty:=false
    for i in 88:
        var target:=1. if held.has(i+21) else .0
        if depth[i]!=target:
            depth[i]=move_toward(depth[i],target,dt*(42. if target>0. else 21.))
            dirty=true
    if dirty: material.set_shader_parameter("key_depth",depth)
    var dest:=1. if sustain else .0
    if pedal!=dest:
        pedal=move_toward(pedal,dest,dt*11.)
        material.set_shader_parameter("sustain",pedal)
    if _guide!=guide:
        _guide=guide
        material.set_shader_parameter("guide",float(guide))
