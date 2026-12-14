extends Node3D
## Uferabschnitte im gemeinsamen Weltmaßstab des Flusses. Die schlanken
## Körper von Decks und Rampen verwenden die gleiche Geometrie wie der Kai.
const Props = preload("res://world/props.gd")
const Packed = preload("res://packed.gd")
const DIR := "res://content/uferpark/"
var surface := ShaderMaterial.new()
var shrub := ShaderMaterial.new()
var _climate := Vector2(-1.,-1.)
var areas: Array[Node3D] = []
var triangles := 0

func setup() -> void:
    if not areas.is_empty():
        return
    surface.shader = preload("res://world/uferpark.gdshader")
    shrub.shader = preload("res://world/uferpark_laub.gdshader")
    surface.set_shader_parameter("druck",Packed.texture(DIR+"tafeln.png"))
    var world := get_parent()
    var sectors: Dictionary = world.sectors if "sectors" in world else {}
    if sectors.has("river"):
        var stone: ShaderMaterial = sectors.river._stone
        surface.set_shader_parameter("stone",stone.get_shader_parameter("stone"))
        surface.set_shader_parameter("relief",stone.get_shader_parameter("relief"))
        surface.set_shader_parameter("grain",stone.get_shader_parameter("noise_map"))
    else:
        surface.set_shader_parameter("stone",Packed.texture("res://content/river/quay_diff.jpg",1024))
        surface.set_shader_parameter("relief",Packed.texture("res://content/river/quay_nor.jpg",1024))
        surface.set_shader_parameter("grain",Packed.texture("res://content/river/foam.png"))
    if sectors.has("boden"):
        surface.set_shader_parameter("meadow",sectors.boden._terrain.get_shader_parameter("grass"))
    else:
        surface.set_shader_parameter("meadow",Packed.texture("res://content/boden/grass.jpg",1024))
    if sectors.has("baum"):
        shrub.set_shader_parameter("leaves",sectors.baum._texture("hero_sprigs.png"))
    else:
        shrub.set_shader_parameter("leaves",Packed.texture("res://content/baum/hero_sprigs.png",1024))
    var ids: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR+"bereiche.json"))
    for id in ids:
        var area := Props.build(self,DIR+id+".area",func(s: Dictionary):return shrub if s.key=="laub" else surface)
        var details: Dictionary = area.get_meta("details")
        triangles += int(details.triangles)
        areas.append(area)
        if details.boxes.is_empty():
            continue
        var body := Props.wall(area)
        for p in details.boxes:
            var shape := Props.box(body,Vector3(p[0],p[1],p[2])-area.position,Vector3(p[3],p[4],p[5]))
            shape.rotation = Vector3(p[7],p[6],0.)

func tick(_dt: float,_cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    var key := Vector2(rain,daylight)
    if _climate.distance_squared_to(key)<.000001:
        return
    _climate = key
    surface.set_shader_parameter("daylight",daylight)
    surface.set_shader_parameter("wet",rain)
    shrub.set_shader_parameter("wet",rain)
    shrub.set_shader_parameter("daylight",daylight)
