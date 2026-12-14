extends Node3D
## The 198-metre lookout is part of the continuous district, including its
## parapet, lift core, seats and telescopes. No proxy panorama is used.
const Packed=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const SKIN=preload("res://world/hochhaus.gdshader")
const OFFICE=preload("res://world/hochhaus_glas.gdshader")
const OFFICE_PATH:="res://content/hochhaus/"
const CENTRE:=Vector3(-270.8,198.,-435.7)
var skin:=ShaderMaterial.new()
var offices:=ShaderMaterial.new()
var foyer:=ShaderMaterial.new()
var glass:=StandardMaterial3D.new()
var _light:=Vector2(-1.,-1.)
var deck:=StaticBody3D.new()
var distant: Node3D
var air:=ShaderMaterial.new()

func _material(row: Dictionary) -> Material:
    return glass if row.key=="Glas" else skin

func _shape(shape: Shape3D,at: Vector3,yaw:=.0) -> void:
    var node:=CollisionShape3D.new()
    node.shape=shape
    node.transform=Transform3D(Basis(Vector3.UP,yaw),at)
    deck.add_child(node)

func _cylinder(r: float,h: float,p:=Vector3.ZERO) -> void:
    var tube:=CylinderShape3D.new()
    tube.radius=r
    tube.height=h
    _shape(tube,p)

func _lift_core() -> void:
    # Preserve the measured cylinder, leaving a 1.77 m walk-through to
    # the lift. The moving doors and the cabin carry separate colliders.
    const R:=4.29
    const HALF:=.887
    var a:=asin(HALF/R)
    var faces:=PackedVector3Array()
    for i in 64:
        var left:=Vector3(.0,.0,R).rotated(Vector3.UP,lerpf(a,TAU-a,i/64.))
        var right:=Vector3(.0,.0,R).rotated(Vector3.UP,lerpf(a,TAU-a,(i+1)/64.))
        var rise:=Vector3.UP*4.87
        faces.append_array([left,left+rise,right,right,left+rise,right+rise])
    var core:=ConcavePolygonShape3D.new()
    core.backface_collision=true
    core.set_faces(faces)
    _shape(core,Vector3.ZERO,0.)
    var lintel:=BoxShape3D.new()
    lintel.size=Vector3(1.86,2.52,.446)
    _shape(lintel,Vector3(.0,3.54,4.03),.0)

func setup() -> void:
    skin.shader=SKIN
    for label in ["paver","granit","blech","kies","holz","ao_boden","ao_koerper"]:
        skin.set_shader_parameter(label,Packed.texture("res://content/turm/"+label+".jpg"))
    skin.set_shader_parameter("plates",Packed.texture("res://content/turm/panorama.png"))
    glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.albedo_color=Color(.53,.73,.77,.13)
    glass.metallic=.63
    glass.roughness=.08
    glass.cull_mode=BaseMaterial3D.CULL_DISABLED
    Props.build(self,"res://content/skyline.area",_material,false)
    Props.build(self,"res://content/lichter.area",_material,false)
    offices.shader=OFFICE
    offices.set_shader_parameter("etagen",Packed.texture(OFFICE_PATH+"etagen.png"))
    offices.set_shader_parameter("himmel",Packed.texture(OFFICE_PATH+"himmel.png",0,false))
    offices.set_shader_parameter("innen",Packed.texture(OFFICE_PATH+"innen.png"))
    offices.set_shader_parameter("granit",skin.get_shader_parameter("granit"))
    skin.set_shader_parameter("innen",offices.get_shader_parameter("innen"))
    skin.set_shader_parameter("etagen",offices.get_shader_parameter("etagen"))
    Props.build(self,OFFICE_PATH+"krone.area",_material,false)
    Props.build(self,OFFICE_PATH+"fenster.area",func(_s): return offices,false)
    foyer.shader=preload("res://world/hochhaus_foyer.gdshader")
    foyer.set_shader_parameter("innen",offices.get_shader_parameter("innen"))
    for label in ["granit","holz"]:
        foyer.set_shader_parameter(label,skin.get_shader_parameter(label))
    Props.build(self,OFFICE_PATH+"foyer.area",func(_s): return foyer,false)
    var district:=get_parent()
    if district and "street_glass" in district:
        district.street_glass.bind_surface(offices)
        district.street_glass.bind_surface(foyer)
    deck.position=CENTRE
    deck.collision_layer=1
    deck.collision_mask=0
    add_child(deck)
    _cylinder(16.22,2.76,Vector3.DOWN*1.38)
    _lift_core()
    var panel:=BoxShape3D.new()
    panel.size=Vector3(1.97,3.14,.167)
    for i in 48:
        var yaw:=i*TAU/48.
        _shape(panel,Vector3(0.,1.56,14.43).rotated(Vector3.UP,yaw),yaw)
    for a in [22.,112.,202.,297.]:
        _cylinder(.32,1.58,Vector3(.0,.79,12.58).rotated(Vector3.UP,deg_to_rad(a)))
    var seat:=BoxShape3D.new()
    seat.size=Vector3(2.63,1.02,.72)
    for a in [-71.,71.,180.]:
        var yaw:=deg_to_rad(a)
        _shape(seat,Vector3(.0,.51,6.42).rotated(Vector3.UP,yaw),yaw)

func tick(_dt: float, _cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    var high:=_cam.y>104.
    if high and not distant:
        air.shader=preload("res://world/horizont.gdshader")
        air.set_shader_parameter("map",Packed.texture("res://content/turm/umland.jpg"))
        distant=Props.build(self,"res://content/turm/ferne.area",func(_s): return air,false)
        _light=Vector2(-1.,-1.)
    if distant and distant.visible!=high:
        distant.visible=high
    var next:=Vector2(daylight,rain)
    if _light.distance_squared_to(next)>.000001:
        _light=next
        skin.set_shader_parameter("daylight",daylight)
        skin.set_shader_parameter("rain",rain)
        offices.set_shader_parameter("daylight",daylight)
        offices.set_shader_parameter("rain",rain)
        if distant:
            air.set_shader_parameter("daylight",daylight)
