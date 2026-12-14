extends Node3D
## Falllaub und Fundstücke. Je aktive Zelle ein MultiMesh mit zwei
## Oberflächen. Der zweite Durchgang zeichnet nur die Kontaktflächen.
const Packed = preload("res://packed.gd")
const FINISH = preload("res://world/spuren.gdshader")
const DIR := "res://content/spuren/"
const SHADE := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool printed = false;
varying float strength;

void vertex(){
    vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    float fade = 1.-smoothstep(printed ? 16. : 11.,printed ? 21. : 20.,distance(CAMERA_POSITION_WORLD,p));
    if(!printed){
        VERTEX.xz *= fade;
    }
    strength = COLOR.a * fade;
}
void fragment(){
    vec2 p = 2.*UV-1.;
    float r = dot(p,p);
    float occlusion = .71*exp(-4.3*r) + .29*(1.-smoothstep(.05,.818,r));
    ALBEDO = vec3(.012,.009,.006);
    ALPHA = strength*occlusion;
}
"""
var statistics: Dictionary
var _leaves: ShaderMaterial
var _paper: ShaderMaterial
var _wet := -1.
var _weather := Vector3.INF

func _material(art: Texture2D, curves: Texture2D, printed: bool) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = FINISH
    mat.set_shader_parameter("printed",printed)
    mat.set_shader_parameter("atlas",art)
    mat.set_shader_parameter("outlines",curves)
    return mat

func _mesh(data: Packed, solid: ShaderMaterial, shade: ShaderMaterial, printed: bool) -> ArrayMesh:
    var mesh := ArrayMesh.new()
    for i in 2:
        var a := []
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX] = data.next()
        a[Mesh.ARRAY_NORMAL] = data.next()
        a[Mesh.ARRAY_TEX_UV] = data.next()
        a[Mesh.ARRAY_COLOR] = data.next()
        a[Mesh.ARRAY_INDEX] = data.next()
        var flags := 0
        if printed and i == 0:
            a[Mesh.ARRAY_CUSTOM0] = data.next()
            flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
        mesh.surface_set_material(i,solid if i == 0 else shade)
    return mesh

func _add(item: GeometryInstance3D, x: float, z: float, bounds: Array) -> void:
    item.position = Vector3(x,0.,z)
    item.layers = preload("res://fx/mirror.gd").FINE_DETAIL
    # Der Sichtbereich bezieht sich auf die Zellmitte. Der entfernteste
    # Zellrand ist schon vollständig ausgeblendet, bevor Godot abschaltet.
    item.custom_aabb = AABB(Vector3(bounds[0],-.03,bounds[1]),Vector3(bounds[2],.22,bounds[3]))
    item.visibility_range_end = 24.+Vector2(bounds[2],bounds[3]).length()*.5
    item.visibility_range_end_margin = 2.
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(item)

func setup() -> void:
    if _leaves:
        return
    var data := Packed.new(DIR+"spuren.pack")
    statistics = data.header
    var points: PackedFloat32Array = data.next()
    var image := Image.create_from_data(int(statistics.columns),16,false,Image.FORMAT_RGBAF,points.to_byte_array())
    var curves := ImageTexture.create_from_image(image)
    var atlas: Texture2D
    var district := get_parent()
    if district and "sectors" in district and district.sectors.has("baum"):
        var tree: Node = district.sectors.baum
        if tree.has_method("_texture"):
            atlas = tree.call("_texture","hero_leaves.jpg")
    if not atlas:
        atlas = Packed.texture("res://content/baum/hero_leaves.jpg")
    _leaves = _material(atlas,curves,false)
    _paper = _material(Packed.texture(DIR+"druck.png"),curves,true)
    var contact := ShaderMaterial.new()
    var shader := Shader.new()
    shader.code = SHADE
    contact.shader = shader
    var folded := ShaderMaterial.new()
    folded.shader = shader
    folded.set_shader_parameter("printed",true)
    var blade := _mesh(data,_leaves,contact,false)
    for row in statistics.rows:
        if row[2] > 0:
            var batch := MultiMesh.new()
            batch.transform_format = MultiMesh.TRANSFORM_3D
            batch.use_custom_data = true
            batch.mesh = blade
            batch.instance_count = int(row[2])
            batch.buffer = data.next()
            var foliage := MultiMeshInstance3D.new()
            foliage.multimesh = batch
            _add(foliage,row[0],row[1],row[4])
        if row[3] > 0:
            var item := MeshInstance3D.new()
            item.mesh = _mesh(data,_paper,folded,true)
            _add(item,row[0],row[1],row[5])
    assert(data.done())

func tick(dt: float, _cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    var value := clampf(rain,0.,1.)
    if _wet < 0.:
        _wet = value
    _wet = maxf(_wet,value*.71)
    _wet = move_toward(_wet,value,dt*(.32 if value>_wet else .057))
    var weather := Vector3(value,daylight,_wet)
    if _weather.distance_squared_to(weather) > .000001:
        _weather = weather
        for mat: ShaderMaterial in [_leaves,_paper]:
            mat.set_shader_parameter("rain",value)
            mat.set_shader_parameter("daylight",daylight)
            mat.set_shader_parameter("wetness",_wet)
