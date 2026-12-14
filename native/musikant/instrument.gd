extends Node3D
## One static batch and a shared mesh per type of articulated part.
const ROOT := "res://content/musikant/"
const Packed = preload("res://packed.gd")
const FINISH = preload("res://musikant/politur.gdshader")
const PIECES := [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,
        Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]
var finish: ShaderMaterial
var lamp: OmniLight3D
var stocks: Array[MeshInstance3D]=[]
var cuffs: Array[MeshInstance3D]=[]
var keys: Array[MeshInstance3D]=[]
var cap: MeshInstance3D
var chain: MeshInstance3D
var ringing:=PackedFloat32Array()
var taps:=PackedFloat32Array()
var _last_weather:=Vector2(-1.,-1.)

static func layout(parent: Node3D) -> void:
    # Persistent, close-fitting footprints. This also keeps custom fast
    # travel from landing inside props before the district wakes.
    var props:=preload("res://world/props.gd")
    var body:=props.wall(parent)
    props.box(body,Vector3(.0,.51,.533),Vector3(1.13,1.02,.424))
    props.box(body,Vector3(-.867,.56,.206),Vector3(.51,1.12,.51))
    props.box(body,Vector3(.886,.33,.41),Vector3(.51,.66,.39))
    var shape:=CapsuleShape3D.new()
    shape.height=1.6
    shape.radius=.249
    props.shape(body,shape,Vector3(.0,.807,.0))

static func data() -> Dictionary:
    var file:=FileAccess.get_file_as_bytes(ROOT+"wagen.form")
    var raw:=file.slice(4).decompress(file.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
    var at:=4+raw.decode_u32(0)
    var head: Dictionary=JSON.parse_string(raw.slice(4,at).get_string_from_utf8())
    var parts:={}
    for part in head:
        var count:=int(head[part][0])
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        for k in PIECES:
            var bytes:=4*int(head[part][1])
            match k:
                Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL:
                    bytes=count*12
                    arrays[k]=raw.slice(at,at+bytes).to_vector3_array()
                Mesh.ARRAY_COLOR:
                    bytes=count*16
                    arrays[k]=raw.slice(at,at+bytes).to_color_array()
                Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2:
                    bytes=count*8
                    arrays[k]=raw.slice(at,at+bytes).to_vector2_array()
                Mesh.ARRAY_INDEX:
                    arrays[k]=raw.slice(at,at+bytes).to_int32_array()
            at+=bytes
        parts[part]=arrays
    assert(at==raw.size())
    var atlas:=Packed.image(ROOT+"druck.webp")
    Packed.prepare(atlas)
    return {"parts":parts,"atlas":atlas}

func _part(mesh: Mesh) -> MeshInstance3D:
    var item:=MeshInstance3D.new()
    item.mesh=mesh
    item.material_override=finish
    add_child(item)
    return item

func setup(decoded: Dictionary) -> void:
    finish=ShaderMaterial.new()
    finish.shader=FINISH
    finish.set_shader_parameter("druck",ImageTexture.create_from_image(decoded.atlas))
    finish.set_shader_parameter("patina",Packed.texture("res://content/platz/patina.webp"))
    var meshes:={}
    for key in decoded.parts:
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,decoded.parts[key])
        meshes[key]=mesh
    _part(meshes.stand)
    cap=_part(meshes.muetze)
    chain=_part(meshes.kette)
    for i in 2:
        stocks.append(_part(meshes.stock))
        cuffs.append(_part(meshes.bund))
    for i in 4:
        var key:=_part(meshes.hebel)
        key.position=Vector3(.891+(i-1.5)*.123,.605,.341)
        keys.append(key)
    ringing.resize(16)
    taps.resize(4)
    taps.fill(8.)
    lamp=OmniLight3D.new()
    add_child(lamp)
    lamp.position=Vector3(-.198,1.414,.857)
    lamp.light_color=Color("ffcd92")
    lamp.light_specular=.46
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.omni_range=2.19
    lamp.omni_attenuation=1.47
    lamp.distance_fade_enabled=true
    lamp.distance_fade_begin=12.
    lamp.distance_fade_length=6.

func flash(note: int, force: float=1.) -> void:
    ringing[note]=force
    if note>=10:
        taps[note-10]=.0

func update(dt: float,beat: float,night: float,rain: float) -> void:
    var pulse:=exp(-fposmod(beat,1.)*7.)
    if _last_weather.distance_squared_to(Vector2(night,rain))>.00001:
        _last_weather=Vector2(night,rain)
        finish.set_shader_parameter("lamps",night)
        finish.set_shader_parameter("wet",rain)
        lamp.light_energy=.165+.97*night
    finish.set_shader_parameter("puls",pulse)
    for i in 4:
        var a:=4*i
        finish.set_shader_parameter([&"low",&"middle",&"high",&"top"][i],
                Vector4(ringing[a],ringing[a+1],ringing[a+2],ringing[a+3]))
        var age:=taps[i]
        # At time zero the felt is touching the front of the rim. A rubber
        # stop absorbs the return, with a much smaller secondary bounce.
        keys[i].rotation.x=-.76*(1.-exp(-age*21.)*cos(age*36.))
        taps[i]+=dt
    var decay:=exp(-dt*11.7)
    for i in 14:
        ringing[i]*=decay
