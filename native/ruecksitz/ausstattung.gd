extends Node3D
## Nuri kept the two little brass reels from his old projection room.
## The fob rides on its own spring, excited by the actual chauffeur.
const AMBER:=Color("ffbb57")
const PAPER:=Color("ffe2aa")
const DARK:=Color("15171a")
const Mirror=preload("res://ruecksitz/innenspiegel.gd")
var mirror:=Mirror.new()
var _meter: Label3D
var _speed: Label3D
var _screen: Label3D
var _station: Label3D
var _level: MeshInstance3D
var _fob: Node3D
var _lamp: OmniLight3D
var _reading: OmniLight3D
var _lining:=ShaderMaterial.new()
var _dial:=ShaderMaterial.new()
var _angle:=Vector2.ZERO
var _motion:=Vector2.ZERO
var _font: Font
var _dome:=.0

func _finish(c: Color,glow:=.0,metal:=.0) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=c
    m.metallic=metal
    m.roughness=.58
    m.metallic_specular=.22
    if glow>.0:
        m.emission_enabled=true
        m.emission=c
        m.emission_energy_multiplier=glow
    return m

func _shape(parent: Node3D,mesh: PrimitiveMesh,at: Vector3,m: Material) -> MeshInstance3D:
    mesh.material=m
    var piece:=MeshInstance3D.new()
    piece.mesh=mesh
    piece.position=at
    piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(piece)
    return piece

func _bar(parent: Node3D,at: Vector3,size: Vector3,m: StandardMaterial3D) -> MeshInstance3D:
    var box:=BoxMesh.new()
    box.size=size
    return _shape(parent,box,at,m)

func _print(parent: Node3D,at: Vector3,yaw: float,copy: String,ink: Color,pixel: float) -> Label3D:
    var label:=Label3D.new()
    label.text=copy
    label.font=_font
    label.font_size=64
    label.outline_size=0
    label.pixel_size=pixel
    label.modulate=ink
    label.position=at
    label.rotation.y=yaw
    label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    label.double_sided=false
    parent.add_child(label)
    return label

func _spool(at: Vector3,brass: ShaderMaterial) -> void:
    var disc:=CylinderMesh.new()
    disc.top_radius=.017
    disc.bottom_radius=.017
    disc.height=.003
    disc.radial_segments=24
    _shape(_fob,disc,at,brass).rotation.x=PI*.5

func _souvenir(gold: StandardMaterial3D) -> void:
    _fob=Node3D.new()
    _fob.position=mirror.transform*Vector3(-.092,-.041,-.01)
    _fob.scale=Vector3.ONE*.78
    add_child(_fob)
    _bar(_fob,Vector3(.0,-.036,.0),Vector3(.0017,.075,.0017),gold)
    var reel:=ShaderMaterial.new()
    reel.shader=preload("res://ruecksitz/rolle.gdshader")
    _spool(Vector3(-.0175,-.066,.0),reel)
    _spool(Vector3(.0175,-.066,.0),reel)
    _bar(_fob,Vector3(.0,-.095,.0),Vector3(.061,.032,.006),gold)
    _bar(_fob,Vector3(.0,-.095,.0),Vector3(.057,.028,.007),_finish(Color("173b3b"),.08))
    for sign_z: float in [-1.,1.]:
        _print(_fob,Vector3(.0,-.095,.0043*sign_z),PI if sign_z<.0 else .0,"17",PAPER,.000425)

func _ceiling() -> void:
    var roof:=PlaneMesh.new()
    roof.size=Vector2(1.235,2.154)
    roof.subdivide_width=18
    _lining.shader=preload("res://ruecksitz/dachhimmel.gdshader")
    _shape(self,roof,Vector3(.0,1.416,-.724),_lining)
    _reading=OmniLight3D.new()
    _reading.position=Vector3(-.168,1.34,-.324)
    _reading.omni_range=.94
    _reading.omni_attenuation=1.36
    _reading.light_color=Color("f7ceaa")
    _reading.light_specular=.13
    _reading.light_cull_mask=(1<<10)|(1<<11)
    add_child(_reading)

# Replace the thin seat-back cards seen edge-on from the rear with one
# continuous, padded leather cover, including a fine stitched border.
func _headrests() -> void:
    var box:=BoxMesh.new()
    box.size=Vector3(.279,.206,.161)
    box.subdivide_width=18
    box.subdivide_height=14
    box.subdivide_depth=12
    var fields:=box.surface_get_arrays(0)
    var vertices: PackedVector3Array=fields[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array=fields[Mesh.ARRAY_NORMAL]
    var bevel:=.022
    var core:=box.size*.5-Vector3.ONE*bevel
    for i in vertices.size():
        var p:=vertices[i]
        var centre:=p.clamp(-core,core)
        var normal:=centre.direction_to(p)
        vertices[i]=centre+normal*bevel
        normals[i]=normal
    fields[Mesh.ARRAY_VERTEX]=vertices
    fields[Mesh.ARRAY_NORMAL]=normals
    fields[Mesh.ARRAY_TANGENT]=null
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fields)
    var cover:=ShaderMaterial.new()
    cover.shader=preload("res://ruecksitz/polster.gdshader")
    mesh.surface_set_material(0,cover)
    for x: float in [-.4,.4]:
        var pad:=MeshInstance3D.new()
        pad.position=Vector3(x,1.22,-.185)
        pad.mesh=mesh
        pad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(pad)

func build(game,pilot) -> void:
    _headrests()
    _ceiling()
    _font=game.hud.bold
    var black:=_finish(DARK)
    var wood:=_finish(Color("372720"),.03)
    var gold:=_finish(Color("bb8646"),.11,.58)
    var sign:=_finish(Color("fda90f"),.61)
    _bar(self,Vector3(0.,1.591,-.19),Vector3(.442,.127,.203),sign)
    for side: float in [-1.,1.]:
        _print(self,Vector3(0.,1.59,-.19+side*.104),.0 if side>.0 else PI,"TAXI",DARK,.00213)
    # A paper concession number in the near corner of the rear glass.
    var plaque:=Node3D.new()
    add_child(plaque)
    plaque.position=Vector3(-.487,1.14,-1.993)
    plaque.rotation.x=-.48
    _bar(plaque,Vector3.ZERO,Vector3(.151,.109,.003),_finish(PAPER,.04))
    _print(plaque,Vector3(.0,.0,-.002),PI,"17",DARK,.00165)
    _print(plaque,Vector3(.0,.0,.002),.0,"17",DARK,.00159)
    # A meter fitted over the blank top of the original dashboard.
    _bar(self,Vector3(.0,.934,.878),Vector3(1.58,.135,.194),black)
    _bar(self,Vector3(.0,.933,.778),Vector3(1.51,.017,.007),wood)
    var gauge:=QuadMesh.new()
    gauge.size=Vector2(.283,.107)
    _dial.shader=preload("res://ruecksitz/instrumente.gdshader")
    _shape(self,gauge,Vector3(.4,.896,.705),_dial).rotation.y=PI
    _speed=_print(self,Vector3(.4,.904,.701),PI,"0",Color("eae8d8"),.00052)
    _print(self,Vector3(.4,.88,.701),PI,"km/h",Color("96bab7"),.00023)
    _bar(self,Vector3(-.027,1.031,.849),Vector3(.216,.084,.096),black)
    _bar(self,Vector3(-.027,1.029,.799),Vector3(.211,.075,.006),gold)
    _bar(self,Vector3(-.027,1.029,.794),Vector3(.206,.069,.005),black)
    _meter=_print(self,Vector3(-.027,1.027,.79),PI,"8,00 €",AMBER,.00079)
    # Glare-free displays, legible from the back even while the dome
    # lamp is still lit. Preserve the existing moulded dashboard bezel.
    var display:=_finish(Color("112123"))
    display.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _bar(self,Vector3(.0,.911,.686),Vector3(.275,.115,.003),display)
    _screen=_print(self,Vector3(.0,.932,.682),PI,"",Color("caf0e6"),.000408)
    _station=_print(self,Vector3(.0,.89,.682),PI,"",Color("a1bbb7"),.00034)
    _level=_bar(self,Vector3(.0,.863,.681),Vector3(.255,.003,.001),_finish(AMBER,.66))
    _bar(self,Vector3(-.027,1.029,.79),Vector3(.201,.065,.003),display)
    _meter.position.z=.786
    add_child(mirror)
    mirror.build(pilot)
    _bar(self,Vector3(.0,1.396,.419),Vector3(.016,.073,.018),black).rotation.x=-.24
    _bar(self,Vector3(.0,1.425,.408),Vector3(.047,.018,.031),black)
    _souvenir(gold)
    _lamp=OmniLight3D.new()
    _lamp.position=Vector3(.0,1.274,.388)
    _lamp.light_color=Color("f9ce9d")
    _lamp.omni_range=1.86
    _lamp.omni_attenuation=1.75
    _lamp.light_specular=.075
    _lamp.light_energy=.14
    add_child(_lamp)

func tick(ride,dt: float) -> void:
    var car=ride.car
    var inertia:=Vector2(car.acceleration*.027,-sin(car.steer)*car.speed*car.speed*.011)
    var h:=minf(dt,.04)
    _motion+=((inertia-_angle)*40.-_motion*5.)*h
    _angle+=_motion*h
    _fob.rotation=Vector3(_angle.x,-.245+_angle.y*.37,_angle.y)
    var bright: bool=ride.phase in [ride.BOARD,ride.EXIT]
    _dome=move_toward(_dome,1. if bright else .0,dt*1.76)
    var day: float=ride.game.city.weather.daylight
    _lamp.light_energy=(.127+_dome*.41)*(1.-.52*day)
    _reading.visible=ride.active and not ride.lens.inside()
    _reading.light_energy=(.113+_dome*.16)*(1.-.48*day)
    _lining.set_shader_parameter("cabin",Vector2(_dome,day))
    _dial.set_shader_parameter("instruments",Vector3(car.speed*.03,car.speed*.023+maxf(.0,car.acceleration)*.067,car.shown_lights.w))
    _screen.text=ride.destination().to_upper() if ride.active else "WAGEN 17"
    _station.text=ride.driver.TITLES[ride.driver.song]
    var progress:=clampf(car.travel/maxf(1.,ride.length),.001,1.)
    _level.scale.x=progress
    _level.position.x=.1275*(1.-progress)
    _speed.text=str(roundi(car.speed*3.6))
    _meter.text="8,00 €" if ride.active else "FREI"
