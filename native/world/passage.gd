extends Node3D
## Ground-level views along the Zeil. The surveyed walls still own collision.
const Props = preload("res://world/props.gd")
const Packed = preload("res://packed.gd")
const ROOT = "res://content/passage/"
const SKIN = preload("res://world/passage.gdshader")
const GLASS = preload("res://world/passage_glas.gdshader")
const CONTACT = preload("res://world/platz_schatten.gdshader")
const BLOCKS = ["myzeil", "zeilost", "zeilwest"]
var fronts: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var _skin: ShaderMaterial
var _glass: ShaderMaterial
var _contact: ShaderMaterial
var _weather := Vector2(-1., -1.)
var _old: Node3D

func _material(row: Dictionary) -> ShaderMaterial:
    match row.key:
        "glass", "atrium":
            return _glass
        "shadow":
            return _contact
        _:
            return _skin

func _spill(at: Vector3, cool: bool) -> void:
    var lamp := OmniLight3D.new()
    lamp.position = at
    lamp.omni_range = 5.2
    lamp.omni_attenuation = 1.43
    lamp.light_specular = .41
    lamp.light_bake_mode = Light3D.BAKE_DISABLED
    lamp.light_color = Color.html("ffdfb6" if cool else "ffbf80")
    lamp.visible = false
    add_child(lamp)
    lamps.append(lamp)

func _lighting(bay: Dictionary) -> void:
    var start := Vector3(bay.x, 2.74, bay.z)
    var axis := Basis(Vector3.UP, bay.yaw)
    if bay.brand == "MyZeil":
        for u in [-10., -4., 4., 10.]:
            _spill(start + axis * Vector3(u, .52, .846), true)
    else:
        _spill(start + axis * Vector3(bay.width*.5, 0., -.247), bay.brand in ["lauf","glas","park"])

func _occlusion() -> ImageTexture3D:
    var bytes := FileAccess.get_file_as_bytes(ROOT+"licht.ao").decompress(1024*40*208,FileAccess.COMPRESSION_ZSTD)
    assert(bytes.size()==1024*40*208)
    var planes: Array[Image] = []
    for z in 208:
        var plane := bytes.slice(z*40960,(z+1)*40960)
        planes.append(Image.create_from_data(1024,40,false,Image.FORMAT_R8,plane))
    var volume := ImageTexture3D.new()
    var result := volume.create(Image.FORMAT_R8,1024,40,208,false,planes)
    if result != OK:
        push_error("Schatten der Passage fehlen")
    return volume

func setup() -> void:
    if not fronts.is_empty():
        return
    var patina := Packed.texture("res://content/platz/patina.webp")
    _skin = ShaderMaterial.new()
    _skin.shader = SKIN
    _skin.set_shader_parameter("occupancy", _occlusion())
    _skin.set_shader_parameter("patina", patina)
    _skin.set_shader_parameter("print_sheet", Packed.texture(ROOT+"druck.png"))
    _glass = ShaderMaterial.new()
    _glass.shader = GLASS
    _glass.set_shader_parameter("patina", patina)
    for name_ in ["nw","no","sw","so"]:
        _glass.set_shader_parameter("view_"+name_, Packed.texture(ROOT+name_+".jpg"))
    _glass.render_priority = 1
    _contact = ShaderMaterial.new()
    _contact.shader = CONTACT
    _contact.render_priority = -1
    for key in BLOCKS:
        var front := Props.build(self, ROOT+key+".area", _material, false)
        fronts.append(front)
        for bay in front.get_meta("details").bays:
            _lighting(bay)
    # The upper original is included in the replacement with transmitting
    # panes. Keep the unmodified landmark as fallback for partial scenes.
    var district := get_parent()
    if "sectors" in district and district.sectors.has("landmarks"):
        var mall: Node3D = district.sectors.landmarks.places.get("astra-zeil")
        if mall and mall.visible:
            _old = mall
            mall.visible = false

func tick(_dt: float, cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    var key := Vector2(rain, daylight)
    if _weather.distance_squared_to(key) > .000001:
        _weather = key
        for mat in [_skin,_glass]:
            mat.set_shader_parameter("wet", rain)
            mat.set_shader_parameter("daylight", daylight)
    var night := 1. - smoothstep(.08, .83, daylight)
    if "weather" in get_parent():
        night=maxf(night,get_parent().weather.twilight*.65)
    for lamp in lamps:
        var amount := night * (1. - smoothstep(13., 23., lamp.position.distance_to(cam)))
        lamp.visible = amount > .002
        if lamp.visible:
            lamp.light_energy = amount * 2.48

func _exit_tree() -> void:
    if is_instance_valid(_old):
        _old.visible = true
