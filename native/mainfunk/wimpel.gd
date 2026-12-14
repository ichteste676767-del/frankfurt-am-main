extends Node3D
## A trophy the player can actually see on MONA, one per recipient.
## A single batched strip of cloth, driven only by simulation time.
const Yard=preload("res://mainfunk/werft.gd")
const FLAGS:={
    "Lisbeth":["173e66","ffe196"],"Hedwig":["11766f","fff6d8"],
    "Lotte":["c63448","fff5df"],"Bembel":["247687","ccdce6"],
    "Hafen 7":["fe6226","232f49"],"Emil":["1c4d93","f7f2ef"],
    "Nidda":["8a2633","ffce58"],"Hafen 3":["e66017","fff2d6"],
    "Fina":["1176b2","ffeb74"]
}
var _time:=.0
var _refresh:=.0
var _panel:=ImmediateMesh.new()
var _cotton:=StandardMaterial3D.new()
var _angle:=-.99
var _last:=0

func setup() -> void:
    name="Entenpost"
    position=Vector3(-.78,.78,-2.546)
    var staff:=MeshInstance3D.new()
    staff.mesh=Yard.new().staff()
    add_child(staff)
    _cotton.vertex_color_use_as_albedo=true
    _cotton.vertex_color_is_srgb=true
    _cotton.cull_mode=BaseMaterial3D.CULL_DISABLED
    _cotton.roughness=.81
    _cotton.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
    _cotton.backlight_enabled=true
    _cotton.backlight=Color(.81,.8,.76)
    var silk:=MeshInstance3D.new()
    silk.mesh=_panel
    add_child(silk)
    hide()

func _corner(p: Vector3,n: Vector3,c: Color) -> void:
    _panel.surface_set_color(c)
    _panel.surface_set_normal(n)
    _panel.surface_add_vertex(p)

func tick(dt: float,ships: Dictionary,speed: float) -> void:
    visible=not ships.is_empty()
    if not visible:
        _last=0
        return
    _time+=dt
    _refresh-=dt
    var stream:=smoothstep(.0,13.,absf(speed))
    var target:=lerpf(-1.61+.28*sin(_time*1.73),-2.92 if speed>0. else -.39,stream)
    _angle=lerp_angle(_angle,target,1.-exp(-dt*5.4))
    if _last==ships.size() and _refresh>.0:
        return
    _last=ships.size()
    _refresh=.032
    _panel.clear_surfaces()
    _panel.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_cotton)
    var dir:=Vector3(sin(_angle),.0,cos(_angle))
    var cross:=dir.cross(Vector3.UP)
    var slot:=0
    var height:=minf(.224,.81/ships.size())
    for title in ships:
        var origin:=Vector3.UP*(.956-height*slot)
        var a:=Color(FLAGS[title][0])
        var b:=Color(FLAGS[title][1])
        var top:=origin
        var low:=origin-Vector3.UP*height*.9
        for j in range(1,13):
            var t:=j/12.
            var phase:=t*9.2-_time*(9.6+6.6*stream)+slot*1.83
            var wave:=sin(phase)*t*.037
            var centre:=origin+dir*t*.494+cross*wave
            centre.y+=sin(.73*phase)*t*.015-.45*height-.098*t*t*(1.-stream)
            var half:=Vector3.UP*height*(1.-t)*.45
            var normal:=(centre+half-top).cross(Vector3.UP).normalized()
            var ink:=b if j in [3,4,8] else a
            _corner(top,normal,ink)
            _corner(low,normal,ink)
            _corner(centre+half,normal,ink)
            _corner(centre+half,normal,ink)
            _corner(low,normal,ink)
            _corner(centre-half,normal,ink)
            top=centre+half
            low=centre-half
        slot+=1
    _panel.surface_end()
