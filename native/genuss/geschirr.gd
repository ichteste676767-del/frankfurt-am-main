extends "res://play/schmaus_form.gd"
## Working in millimetres. Each profile returns along the inside wall,
## so the tilted cup still has a rounded lip when it is nearly empty.
const WHITE:="fff5dc"
const BLUE:="163f84"
const EDGE:="ddb368"
const GREY:="bac5c1"
const INK:="12347a"

func _loop(ink:String,points:PackedVector3Array,thickness:float) -> void:
    var line:=PackedVector3Array()
    for i in points.size()-1:
        for j in 6:
            line.append(points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],points[mini(i+2,points.size()-1)],j/6.))
    line.append(points[-1])
    tube(ink,line,thickness,12)

func espresso() -> ArrayMesh:
    turn(WHITE,Vector3.ZERO,[0,1.9,18,1.7,19,0,22,0,23,3,23,6,26,8,
        30,11,33,16,35,22,36.4,32,37.7,49,38.2,58,39,62,38.8,64,
        38,65,36,65,35,64,34.4,61,34,52,32.6,33,30.2,18,26,13,16,10,0,10],64)
    _loop(WHITE,PackedVector3Array([Vector3(-36,52,0),Vector3(-52,56,0),Vector3(-62,49,0),
        Vector3(-62,38,0),Vector3(-56,28,0),Vector3(-43,21,0),Vector3(-33,23,0)]),5.)
    ring(EDGE,Vector3(0,63.4,0),38.64,.72,64)
    ring(EDGE,Vector3(0,9.3,0),28.3,.73,64)
    ring(BLUE,Vector3(0,54.2,0),38.1,.71,64)
    # A cobalt silhouette of the stepped Commerzbank and the round Main
    # Tower repeats around the cup. Individual gold flecks catch the light.
    for quadrant in 4:
        var angle:=PI*.5*quadrant
        for i in 13:
            var h:float=[6,9,8,17,11,23,21,27,10,18,18,7,5][i]
            paint=Transform3D(Basis(Vector3.UP,angle+.101*(i-6)),Vector3.ZERO)
            var lo:=Vector3(.0,24.,35.65)
            var hi:=Vector3(.0,24.+h,36.04+h*.067)
            tube(BLUE if i!=10 else INK,PackedVector3Array([lo,hi]),1.59,6)
            if i in [3,7,10]:
                tube(INK,PackedVector3Array([hi,hi+Vector3(.0,4,.34)]),.37,5)
            if i in [2,6,9,11]:
                blob(EDGE,lo.lerp(hi,.66)+Vector3.BACK*1.68,Vector3(.61,.91,.32),0,0,5)
        paint=Transform3D.IDENTITY
    ring(BLUE,Vector3(0,23.2,0),35.45,.94,64)
    return surface()

func bembel() -> ArrayMesh:
    turn(GREY,Vector3.ZERO,[0,4,36,3.8,38,.3,43,.3,44,5,41,12,43,19,49,24,
        58,32,66,46,71,64,74,84,73,99,69,117,60,134,48,146,40,153,
        36,161,36,179,38,187,41,191,41,195,39,197,35,197,32,193,
        30,187,30,162,28,153,22,149,0,147],56,1.,.002)
    # The unlit interior shades into the amber surface in the throat.
    turn("311a0f",Vector3.ZERO,[30.5,184,30,179,29.4,163,25,154,0,151],36)
    _loop(GREY,PackedVector3Array([Vector3(33,171,0),Vector3(67,173,0),Vector3(94,159,0),
        Vector3(101,137,0),Vector3(99,95,0),Vector3(91,74,0),Vector3(68,62,0)]),10.)
    _loop(BLUE,PackedVector3Array([Vector3(41,180,0),Vector3(72,180,0),Vector3(101,164,0),
        Vector3(110,139,0),Vector3(109,93,0),Vector3(98,69,0),Vector3(76,54,0)]),2.15)
    for a in [[43,6],[42,15],[66.5,47],[71.5,116],[36,164],[36,179],[40,194]]:
        ring(BLUE,Vector3(0,a[1],0),a[0],1.9,56)
    # The blossom and vines are painted directly on the glaze. Their
    # outlines follow the belly of the jug without detached decal meshes.
    return surface()

func geripptes() -> ArrayMesh:
    # Rolled rim, a solid foot and four rows of pressed diamond facets.
    turn("fbffff",Vector3.ZERO,[0,1,29,1,32,0,34,2,34.2,6,34.8,15,40.5,119,41,131,
        41,133,40.1,134,39,134,38.2,133,38.1,119,32,18,31,14,30,11,24,10,0,10],60)
    ring("fbffff",Vector3(0,7,0),34.6,1.1,60)
    ring("fbffff",Vector3(0,119,0),40.62,.73,60)
    for j in 8:
        for i in 12:
            var a:=(i+.5*(j%2))*TAU/12.
            var y:=21.+12.45*j
            var triangle:=PackedVector3Array()
            for v in [Vector2(-1,0),Vector2(0,1),Vector2(1,0),Vector2(0,-1),Vector2(-1,0)]:
                var b:float=a+v.x*PI/12.
                var t:float=y+v.y*12.3
                triangle.append(Vector3(sin(b),.0,cos(b))*(34.+t*.056)+Vector3.UP*t)
            tube("e9f4f3",triangle,.78,5)
    return surface()

func coaster() -> ArrayMesh:
    turn("ae7750",Vector3.ZERO,[0,.1,54,.1,55,1,55,3.6,53,4,0,4],48,1.,.003)
    ring("63362b",Vector3(0,3.94,0),49,.78,48)
    ring("63362b",Vector3(0,3.94,0),42,.44,48)
    for i in 20:
        var a:=i*TAU/20.
        paint=Transform3D(Basis(Vector3.UP,a),Vector3.ZERO)
        tube("f7dfb3",PackedVector3Array([Vector3(-3,4,43),Vector3(0,4,47),Vector3(3,4,43)]),.64,5)
    return surface()

func fluid() -> ArrayMesh:
    # Unit cylinder with concentric rings on the surface. The GPU expands
    # each ring to the intersection of the vessel's taper and a water plane.
    turn("693713",Vector3.ZERO,[0,0,999,0,1000,1,1000,999,1000,1000],64)
    var base:=_v.size()
    for i in range(12,-1,-1):
        for j in 64:
            var a:=j*TAU/64.
            _pt(Vector3(sin(a)*i/12.,1.,cos(a)*i/12.)*1000.,Vector3.UP,Color.WHITE)
        if i<12:
            _rings(base,64)
            base+=64
    return surface()

func stream() -> ArrayMesh:
    var line:=PackedVector3Array()
    for i in 28:
        line.append(Vector3.UP*1000.*i/27.)
    tube("f7d488",line,1000.,10)
    return surface()
