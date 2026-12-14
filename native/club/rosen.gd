extends MultiMeshInstance3D
## Single draw for a flurry of rose petals and gold foil. All movement is
## relative to the stage (or the booth), including when the game is paused.
const COUNT:=54
var age:=0.
var spread:=1.

func _ready() -> void:
    var fleck:=QuadMesh.new()
    fleck.size=Vector2(.034,.051)
    var m:=StandardMaterial3D.new()
    m.vertex_color_use_as_albedo=true
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    m.metallic=.63
    m.roughness=.235
    m.emission_enabled=true
    m.emission=Color("f0372d")
    m.emission_energy_multiplier=.18
    fleck.material=m
    var field:=MultiMesh.new()
    field.transform_format=MultiMesh.TRANSFORM_3D
    field.use_colors=true
    field.mesh=fleck
    field.instance_count=COUNT
    for i in COUNT:
        field.set_instance_color(i,[Color("ffc67a"),Color("e71949"),Color("ffa864")][i%3])
    multimesh=field
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    hide()

func burst(where: Vector3,width: float) -> void:
    global_position=where
    spread=width
    age=.0
    show()
    tick(.0)

func tick(dt: float) -> void:
    if not visible:
        return
    age+=dt
    if age>3.32:
        hide()
        return
    var n:=0
    for i in COUNT:
        var t:=age-fmod(i*.347,.72)
        if t<.0:
            continue
        var y:=2.83-.35*t*t-(.11+.42*fmod(.364*i,1.))*t
        if y<.015:
            continue
        var a:=2.4*i
        var p:=Vector3(cos(a)*(.65+.37*sin(2.4*t+a)),y,.44*sin(a)+.21*cos(a+t*3.1))
        p.x*=spread
        var basis_:=Basis.from_euler(Vector3(a+t*4.9,t*2.7+a,t*5.7))
        multimesh.set_instance_transform(n,Transform3D(basis_,p))
        n+=1
    multimesh.visible_instance_count=n
