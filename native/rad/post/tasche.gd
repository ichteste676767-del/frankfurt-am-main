extends MeshInstance3D
## Insulated satchels. Both bags fit on the carrier's 132 mm rails.
## The clasp, piping, lettering and retroreflective band share its draw.
const PRINT=preload("res://rad/post/tasche.gdshader")
const THREAD:=Color("152732")
const CREAM:=Color("fff5d5")
const STEEL:=Color("a7afb2")
const FABRIC:=[Color("ff6827"),Color("01bfaa")]
const RIM:=[Color("ffb643"),Color("70f0cc")]
static var _cache:Array[ArrayMesh]=[null,null]
var _tool:SurfaceTool
var _count:=0

func _init(channel:int) -> void:
    if _cache[channel]==null:
        _cache[channel]=_build(channel)
    mesh=_cache[channel]

func _box(center:Vector3,size:Vector3,c:Color,r:=.0,rot:=Basis.IDENTITY,material:=Vector2.ZERO) -> void:
    # Rounded cube parametrised in mm, sharing its normals across seams.
    _tool.set_color(c.srgb_to_linear())
    _tool.set_uv(material)
    var half:=size*.5
    var roundness:=minf(r,half[half.min_axis_index()]-.01)
    var trim:=half-Vector3.ONE*roundness
    var n:=4 if roundness>.01 else 2
    for axis in 3:
        var a:=(axis+1)%3
        var b:=(axis+2)%3
        for sign_side:float in [-1.,1.]:
            var begin:=_count
            _count+=n*n
            for v in n:
                for u in n:
                    var p:=Vector3.ZERO
                    p[axis]=sign_side*half[axis]
                    p[a]=(half[a] if u==0 or u==n-1 else trim[a])*(-1. if u*2<n else 1.)
                    p[b]=(half[b] if v==0 or v==n-1 else trim[b])*(-1. if v*2<n else 1.)
                    var normal:=Vector3.ZERO
                    normal[axis]=sign_side
                    if n>2:
                        var inner:=p.clamp(-trim,trim)
                        normal=inner.direction_to(p)
                        p=inner+normal*roundness
                    _tool.set_normal(rot*normal)
                    _tool.add_vertex((center+rot*p)*.001)
                    if u==0 or v==0: continue
                    var end:=begin+u+v*n
                    var j:=end-1 if sign_side>0. else end-n
                    var k:=end-n if sign_side>0. else end-1
                    for idx in [end-n-1,j,end,end-n-1,end,k]:
                        _tool.add_index(idx)

func _build(i:int) -> ArrayMesh:
    _tool=SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    var ink:Color=FABRIC[i]
    var bright:Color=RIM[i]
    var out:=1. if i==0 else -1.
    _box(Vector3.ZERO,Vector3(154,233,269),ink,20.)
    _box(Vector3(0,-95,0),Vector3(157,50,272),THREAD,16.)
    _box(Vector3(0,-65,0),Vector3(156,9,270),bright,3.,Basis.IDENTITY,Vector2(.6,.0))
    _box(Vector3(.0,83.,0),Vector3(157,40,272),THREAD,12.)
    _box(Vector3(.0,99.,0),Vector3(164,52,277),ink,14.)
    _box(Vector3(.0,80.,0),Vector3(165,7,278),bright,3.)
    _box(Vector3(.0,117.,.0),Vector3(93,20,127),ink,9.)
    for side:float in [-1.,1.]:
        _box(Vector3(0.,126,side*90),Vector3(145,4,22),THREAD)
        _box(Vector3(out*80,48.,side*90),Vector3(9,127,22),THREAD,3.)
        _box(Vector3(out*86,31.,side*90),Vector3(10,25,30),STEEL,4.,Basis.IDENTITY,Vector2(.0,.85))
        _box(Vector3(out*91,31.,side*90),Vector3(4,8,19),THREAD)
        _box(Vector3(out*-83,52.,side*77),Vector3(11,138,22),THREAD)
        _box(Vector3(out*-98,113.,side*77),Vector3(30,8,22),STEEL,3.,Basis.IDENTITY,Vector2(.0,.85))
        _box(Vector3(out*-108,102.,side*77),Vector3(9,24,22),STEEL,3.)
        # Envelope transfer on the outer face and rear, never a camera decal.
        _box(Vector3(out*80.,22.,side*22.),Vector3(3,5,55),ink,.0,Basis(Vector3.RIGHT,-side*.61))
        _box(Vector3(side*20,24.,-137),Vector3(49,5,3),ink,.0,Basis(Vector3.BACK,side*.62))
    _box(Vector3(out*78.,10.,0.),Vector3(3,61,97),CREAM,.0,Basis.IDENTITY,Vector2(.67,.0))
    _box(Vector3(0.,11.,-135),Vector3(87,58,3),CREAM,.0,Basis.IDENTITY,Vector2(.61,.0))
    _box(Vector3(0.,-37.,-134),Vector3(117,11,5),bright,.0,Basis.IDENTITY,Vector2(1.,.0))
    var material:=ShaderMaterial.new()
    material.shader=PRINT
    _tool.set_material(material)
    var result:=_tool.commit()
    _tool=null
    return result

static func rack(channel:int) -> Vector3:
    return Vector3(.163 if channel==0 else -.163,.64,-.674)
