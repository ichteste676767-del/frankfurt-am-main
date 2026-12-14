extends MeshInstance3D

## Small paper carriers on the shopping streets. Origin is the point where
## the doubled cord passes through the left hand. Dimensions are in metres.
const Human = preload("res://humans/human.gd")
const PAPER := [Color("c69e6e"),Color("e5dfce"),Color("335c55"),Color("883c35")]
const PRINT := [Color("843626"),Color("31444c"),Color("d9caab"),Color("e1d7bc")]
static var _styles: Dictionary
var _angle := .0
var _speed := .0
var _previous := .0
var _first := true

static func _quad(m: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
    m.set_color(tint.srgb_to_linear())
    m.set_normal((b-a).cross(c-a).normalized())
    for v in [a,c,b,a,d,c]:
        m.add_vertex(v)

static func _cord(m: SurfaceTool,a: Vector3,b: Vector3,tint: Color) -> void:
    var axis := (b-a).normalized()
    var right := axis.cross(Vector3.RIGHT).normalized()*.0034
    var round_axis := axis.cross(right)
    var last := right
    for i in range(1,6):
        var next := right*cos(i*TAU*.2)+round_axis*sin(i*TAU*.2)
        _quad(m,a+last,a+next,b+next,b+last,tint)
        last=next

static func _make(style: int) -> ArrayMesh:
    if _styles.has(style):
        return _styles[style]
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo=true
    material.roughness=.801
    material.cull_mode=BaseMaterial3D.CULL_DISABLED
    var m := SurfaceTool.new()
    m.begin(Mesh.PRIMITIVE_TRIANGLES)
    var tint: Color=PAPER[style]
    var ink: Color=PRINT[style]
    var edge := tint.darkened(.16)
    var cord := ink.darkened(.25)
    for sign_x in [-1.,1.]:
        var x: float=sign_x*.06
        var f := Vector3(x,-.155,.146)
        var r := Vector3(x,-.155,-.146)
        var top := Vector3.UP*.012
        var low := Vector3.DOWN*.294
        _quad(m,f,r,r+low,f+low,tint)
        _quad(m,f+top,r+top,r,f,tint.lightened(.064))
        var print_x: float=x*1.013
        _quad(m,Vector3(print_x,-.412,.146),Vector3(print_x,-.412,-.146),
            Vector3(print_x,-.432,-.146),Vector3(print_x,-.432,.146),ink)
        for k in 3:
            var y := -.263-k*.017
            var length := .061 if k==0 else .039 if k==1 else .018
            _quad(m,Vector3(print_x,y,length),Vector3(print_x,y,-length),
                Vector3(print_x,y-.006,-length),Vector3(print_x,y-.006,length),ink)
        for sign_z in [-1.,1.]:
            var z: float=sign_z*.146
            _quad(m,Vector3(x,-.143,z),Vector3(.0,-.153,z*.846),
                Vector3(.0,-.449,z*.966),Vector3(x,-.449,z),edge if sign_x>.0 else tint.darkened(.04))
            var tie := Vector3(x,-.169,z*.485)
            var bend := Vector3(x*.25,-.016,z*.189)
            var grip := Vector3(sign_x*.002,.0,z*.103)
            _cord(m,tie,bend,cord)
            _cord(m,bend,grip,cord)
        _cord(m,Vector3(sign_x*.002,.0,-.015),Vector3(sign_x*.002,.0,.015),cord)
    _quad(m,Vector3(-.06,-.449,-.146),Vector3(-.06,-.449,.146),
        Vector3(.06,-.449,.146),Vector3(.06,-.449,-.146),edge)
    m.set_material(material)
    var result := m.commit()
    _styles[style]=result
    return result

func setup(key: int) -> void:
    mesh=_make(key%PAPER.size())
    scale=Vector3.ONE*(.895+.041*(key%5))
    visibility_range_end=39.
    visibility_range_end_margin=3.5
    visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func sync(a: Human,dt: float) -> void:
    var grip := a.joint_local("LeftFinger2").origin.lerp(a.joint_local("LeftFinger21").origin,.51)
    var speed := .0 if _first or dt>.11 else (grip.z-_previous)/maxf(.013,dt)
    _first=false
    _previous=grip.z
    # Damp a short pendulum in hand space. Tilt outwards as the hand
    # passes the thigh, and lay the carrier on its side during a fall.
    var target := clampf(.105*speed+.228*grip.z,-.26,.26)
    var step := minf(.05,dt)
    _speed+=((target-_angle)*58.-_speed*10.4)*step
    _angle+=_speed*step
    var tilt := clampf(.089+(.247-grip.x)*4.4,.067,.66)
    tilt=maxf(tilt,acos(clampf((grip.y-.086)/(.456*scale.x),.0,1.)))
    rotation=Vector3(_angle,.036,tilt)
    position=grip
