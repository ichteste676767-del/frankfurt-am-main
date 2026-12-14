extends RefCounted
## Small, original coloured turnings. One opaque surface per prop, shared
## between decks. Local +Z points towards the bill. Origin is the sole.
const GOLD:=Color("ffcc18")
const SUN:=Color("ffdf35")
const BILL:=Color("fe7114")
const BLUE:=Color("142840")
const INK:=Color("191622")
const WHITE:=Color("fffbe6")
const RED:=Color("ed3821")
var _vertices:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _pigment:=PackedColorArray()
var _indices:=PackedInt32Array()

# Rows go from the bottom to the top, then around the axis. Ellipsoid
# normals use the reciprocal scale, including the almost-flat cap peak.
func _row(p: Vector3,n: Vector3,c: Color,i: int,j: int,sides: int) -> void:
    var k:=_vertices.size()
    _vertices.append(p)
    _normals.append(n.normalized())
    _pigment.append(c)
    if i and j:
        _indices.append_array(PackedInt32Array([k-sides-2,k-1,k,k-sides-2,k,k-sides-1]))

func _oval(c: Color,x: float,y: float,z: float,rx: float,ry: float,rz: float,pitch:=.0,sides:=16) -> void:
    var r:=Vector3(rx,ry,rz)
    var center:=Vector3(x,y,z)
    var rot:=Basis(Vector3.RIGHT,pitch)
    var rows:=sides>>1
    for i in rows+1:
        var a:=PI*(float(i)/rows-.5)
        for j in sides+1:
            var b:=TAU*j/sides
            var p:=Vector3(sin(b)*cos(a),sin(a),cos(b)*cos(a))
            _row(center+rot*(p*r),rot*(p/r),c,i,j,sides)

func _ring(c: Color,y: float,z: float,radius: float,thick: float,striped:=false) -> void:
    var sides:=32
    for i in 9:
        var a:=TAU*i/8.
        for j in sides+1:
            var b:=TAU*j/sides
            var dir:=Vector3(sin(b),.0,cos(b))
            var n:=dir*cos(a)+Vector3.UP*sin(a)
            var top:=WHITE if striped and (j+1)%8<3 else c
            _row(Vector3(.0,y,z)+dir*radius+n*thick,n,top,i,j,sides)

func _band(c: Color,y: float,z: float,r: float,y2: float,r2: float) -> void:
    for i in 2:
        for j in 25:
            var a:=TAU*j/24.
            var dir:=Vector3(sin(a),.0,cos(a))
            var n:=dir*(y2-y)+Vector3.UP*(r-r2)
            _row(Vector3(.0,y2 if i else y,z)+dir*(r2 if i else r),n,c,i,j,24)

func _finish() -> ArrayMesh:
    var shape:=ArrayMesh.new()
    var surface:=[]
    surface.resize(Mesh.ARRAY_MAX)
    surface[Mesh.ARRAY_VERTEX]=_vertices
    surface[Mesh.ARRAY_NORMAL]=_normals
    surface[Mesh.ARRAY_COLOR]=_pigment
    surface[Mesh.ARRAY_INDEX]=_indices
    shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
    var enamel:=StandardMaterial3D.new()
    enamel.vertex_color_use_as_albedo=true
    enamel.vertex_color_is_srgb=true
    enamel.roughness=.39
    enamel.metallic=.038
    enamel.rim_enabled=true
    enamel.rim=.21
    enamel.rim_tint=.73
    shape.surface_set_material(0,enamel)
    return shape

func _visor(c: Color,y: float,z: float,r: float) -> void:
    _oval(BLUE,.0,y,z+r*.86,r*.91,r*.091,r*.91,.095)
    _band(BLUE,y-r*.14,z,r*.95,y+r*.24,r)
    _ring(GOLD,y+r*.115,z,r,r*.039)
    _oval(c,.0,y+r*.31,z-r*.14,r*1.14,r*.415,r*1.15,.082,24)
    _oval(GOLD,.0,y+r*.31,z+r*.969,r*.174,r*.17,r*.088,.0,12)
    _oval(BLUE,.0,y+r*.325,z+r*1.045,r*.065,r*.08,r*.023,.0,8)

func cap(c: Color) -> ArrayMesh:
    _visor(c,.0,.0,.118)
    return _finish()

func captain() -> ArrayMesh:
    _oval(GOLD,.0,.181,-.026,.206,.175,.273,.0,28)
    _oval(GOLD,.0,.213,-.253,.126,.069,.132,.52)
    _ring(RED,.108,-.024,.235,.047,true)
    for s: float in [-1.,1.]:
        _oval(SUN,s*.161,.216,-.067,.073,.102,.164,.125,20)
        _oval(GOLD,s*.205,.203,-.106,.037,.056,.11,.14)
    _oval(SUN,.0,.373,.102,.177,.167,.172,.0,28)
    for s: float in [-1.,1.]:
        _oval(INK,s*.099,.401,.238,.031,.042,.024)
        _oval(WHITE,s*.095,.415,.258,.009,.012,.007,.0,10)
        _oval(Color("ff9f19"),s*.139,.347,.203,.021,.017,.024)
    _oval(Color("ca3d14"),.0,.314,.28,.092,.032,.098)
    _oval(INK,.0,.334,.291,.097,.012,.096)
    _oval(BILL,.0,.349,.295,.105,.032,.113,-.04,24)
    for s: float in [-1.,1.]:
        _oval(Color("a7330a"),s*.029,.378,.3,.008,.004,.014,.0,8)
    _visor(WHITE,.508,.096,.138)
    return _finish()

# A real open pail with a rolled lip. The handle pivot is at the wrist.
func pail() -> ArrayMesh:
    _band(RED,-.406,.0,.112,-.127,.162)
    _band(Color("992418"),-.127,.0,.158,-.404,.11)
    _oval(RED,.0,-.405,.0,.112,.005,.112)
    _ring(WHITE,-.147,.0,.158,.009)
    _ring(RED,-.126,.0,.162,.012)
    _ring(Color("af2515"),-.381,.0,.117,.006)
    _oval(BLUE,.0,-.014,.0,.077,.016,.018)
    for s: float in [-1.,1.]:
        _oval(Color("dae3e1"),s*.16,-.16,.0,.013,.024,.024)
        var axis:=Vector3(s*.138,-.151,.0)
        var rot:=Basis(Vector3.BACK,atan2(-axis.x,axis.y))
        var start:=_vertices.size()
        _oval(WHITE,.0,.0,.0,.006,.11,.006,.0,10)
        for i in range(start,_vertices.size()):
            _vertices[i]=rot*_vertices[i]+Vector3(s*.094,-.087,.0)
            _normals[i]=rot*_normals[i]
    return _finish()

# Two buoyant chambers, shoulder yoke, belt and reflective patches.
# Coordinates are relative to the midpoint of the two shoulder joints.
func collar(c: Color) -> ArrayMesh:
    for s: float in [-1.,1.]:
        _oval(c,s*.116,.008,.022,.066,.059,.157,-.099)
        _oval(c,s*.109,-.143,.136,.083,.237,.081,.013)
        _oval(WHITE,s*.11,-.081,.206,.051,.041,.009,-.069,12)
        _oval(BLUE,s*.109,-.291,.185,.079,.023,.023,.108,12)
    _oval(c,.0,-.093,-.061,.177,.155,.066)
    _oval(BLUE,.0,-.286,.165,.117,.022,.021)
    _oval(Color("313740"),.0,-.284,.183,.035,.032,.019,.0,10)
    return _finish()

func staff() -> ArrayMesh:
    var steel:=Color("d4d5cc")
    _oval(BLUE,.0,.013,.0,.063,.021,.063)
    _band(steel,.0,.0,.016,.978,.008)
    _band(BLUE,.04,.0,.029,.116,.022)
    _ring(GOLD,.087,.0,.026,.004)
    _oval(Color("edba62"),.0,.994,.0,.029,.028,.029,.0,12)
    return _finish()

# Soft ambient contact on the slightly crowned teak engine hatch.
func shade() -> ArrayMesh:
    for i in 3:
        var alpha: float=[.79,.57,.0][i]
        for j in 25:
            var a:=TAU*j/24.
            var p:=Vector3(.32*sin(a),.0,.38*cos(a))*(i*.5)
            _row(p,Vector3.UP,Color(.025,.013,.008,alpha),i,j,24)
    var shape:=_finish()
    var m:=shape.surface_get_material(0) as StandardMaterial3D
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    return shape
