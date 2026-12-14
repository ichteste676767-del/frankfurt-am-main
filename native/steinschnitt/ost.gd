extends RefCounted
## Supplement the 1888 entrance in its own frame. Keep the existing clock
## material so the carvings follow the same sky, wetness and light pool.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const FOLDER := "res://content/steinschnitt/"
const REFLECTION := "res://content/hbf/schnitt/reflex.webp"

static func install(station: Node3D, stone: ShaderMaterial) -> void:
    if not FileAccess.file_exists(FOLDER+"ost.pack") or not FileAccess.file_exists(FOLDER+"bossen.png"):
        push_warning("Steinschnitt am Hauptbahnhof fehlt. Bitte python3 tools/native/steinschnitt.py und node tools/native/steinschnitt.mjs ausführen.")
        return
    var input := Pack.new(FOLDER+"ost.pack")
    var relief := Node3D.new()
    relief.name="Steinschnitt"
    station.add_child(relief)
    stone.set_shader_parameter("bossage",Pack.texture(FOLDER+"bossen.png"))
    if FileAccess.file_exists(REFLECTION):
        stone.set_shader_parameter("forecourt",Pack.texture(REFLECTION))
    for part in input.header.parts:
        var mesh := MeshInstance3D.new()
        mesh.name=part[0]
        mesh.mesh=Props.mesh(input,{"uv":true,"rgba":true,"custom":["finish"]})
        mesh.material_override=stone
        # The original volume already casts on the plaza. The small
        # returns and carved undercuts carry their own occlusion.
        mesh.layers=DETAIL
        mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh.visibility_range_end=part[2]
        mesh.visibility_range_end_margin=12.
        relief.add_child(mesh)
    assert(input.done())
