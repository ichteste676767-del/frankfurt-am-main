extends RefCounted

## Jessi's sleeve ends in an open, nearly circular 18.8 mm tube.
## Refit that part of the jacket once, in bind space. Keep the existing
## topology, UV islands, cloth LODs, hand mesh and moving watch.

# The two open hems, including duplicate points at the texture seams.
# Vertex order belongs to the scan pair checked in fit().
const EDGE: Array[int]=[
    19131,19133,19134,19135,19139,19140,19141,19143,19144,19184,19185,19192,19200,
    19280,19281,19282,19284,19285,19286,19287,19289,19290,19291,19293,19294,19295,
    19462,19479,19480,19481,19482,19484,19485,19486,19488,19506,19515,50320,
    39091,39094,39095,39096,39097,39099,39162,39165,39166,39167,39168,39169,39176,
    39177,39238,39239,39241,39243,39250,39304,39305,39315,39317,39318,39320,39367,
    39368,39370,39371,39372,39374,39378,39379,39382,39383,39384,39390,39392,39419,
    39421,39422,46079,46080,46081,46108
]

# Half-open spans of the sleeve UV islands. Only visit these small
# sections of the 62k point body, then limit the fit by metric distance.
const PANELS:={
    9:[Vector2i(18961,19835),Vector2i(42111,42365),Vector2i(50230,50483),
        Vector2i(57386,57539),Vector2i(60722,62430)],
    28:[Vector2i(6658,6726),Vector2i(37827,39559),Vector2i(45882,46277),
        Vector2i(54795,55134),Vector2i(60394,60955),Vector2i(61878,62647)]
}

static func fit(a:Array,info:Dictionary,inverse:Array[Transform3D]) -> void:
    if info.surfaces.body.length!=1755014 or info.surfaces.get("crown",{}).get("length")!=127076:
        return
    var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
    var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
    for hand:int in PANELS:
        # Mirrored local frame, X in millimetres from wrist towards elbow.
        var watch:=hand==9
        var side:=1. if watch else -1.
        var wrist:=inverse[hand].affine_inverse().origin
        var along:=wrist.direction_to(inverse[hand-1].affine_inverse().origin)
        var across:=along.cross(Vector3.BACK).normalized()
        var frame:=Basis(along,across*side,along.cross(across))
        var mm:=1000.*inverse[hand].basis.x.length()
        var opening:=Vector2(26.5,39.) if watch else Vector2(24.,36.)
        for span:Vector2i in PANELS[hand]:
            for i in range(span.x,span.y):
                if side*points[i].x<.465: continue
                var raw:=((points[i]-wrist)*frame)*mm
                var x:=raw.x
                if x>108.: continue
                var fold:=x<8. and i in EDGE
                var blend:=smoothstep(61.,108.,x)
                var centre:=Vector2(-5.4,4.)*smoothstep(15.,65.,x)
                var angle:=(Vector2(raw.y,raw.z)-centre).normalized()
                var taper:=smoothstep(18.,65.,x)
                var radii:=Vector2(14.5,27.) if fold else opening.lerp(Vector2(27.,35.),taper)
                # The bare wrist has room for a deeper return on the inside
                # of a bend. On the other hand it must clear the watch.
                var inside:=.0
                if fold:
                    if not watch:
                        inside=maxf(smoothstep(-.2,.8,-angle.y),smoothstep(.32,.93,-angle.x))
                    radii*=.96 if watch else 1.-.15*inside
                else:
                    # Ease over the watch case. On the other side distribute
                    # the panel around the long chord in the coarsest LOD.
                    var axis:=Vector2(.81,-.59)
                    var facing:=angle.dot(axis)
                    if watch:
                        radii+=Vector2(5.6,4.6)*smoothstep(.6,.9,facing)*(1.-smoothstep(17.,45.,x))
                    else:
                        var wrap:=smoothstep(.1,.65,facing)*(1.-smoothstep(32.,59.,x))
                        angle=(angle+axis*.7*wrap).normalized()
                        radii+=Vector2.ONE*3.8*wrap
                # Shorten the watch side slightly. Turn the very last row
                # under the wrist so even an end-on view has a closed lining.
                var p:=Vector2(-2.,-1.).lerp(Vector2(-6.,1.),taper)+angle*radii
                var end:=7.6-2.*angle.x-.35*angle.y if watch else -1.5
                var length:=(x-7.7)*lerpf(.08,1.,smoothstep(19.,42.,x))
                var pos:=Vector3(end+(1.6+3.8*inside if fold else length),p.x,p.y)
                # This one return point supports a long triangle in both LODs.
                if i==39162: pos+=Vector3(-.8,2.4,2.73)
                points[i]=wrist+frame*pos.lerp(raw,blend)/mm
                var normal:=Vector3(-1. if fold else -.08,angle.x,angle.y*radii.x/radii.y)
                normals[i]=(frame*normal.normalized()).lerp(normals[i],blend).normalized()
                # Keep upper arm pull out of the hem in a deep elbow bend.
                # Retain a little wrist rotation, fading into the scan weights.
                var free:=1.-smoothstep(44.,108.,x)
                var turn:=(.19 if watch else .22)*(1.-smoothstep(20.,57.,x))
                if fold:
                    turn=.19+.05*smoothstep(.75,.94,angle.dot(Vector2(.64,-.77))) if watch else .29+.19*inside
                for k in range(i*4,i*4+4):
                    var target:=.0
                    if bones[k]==hand-1: target=1.-turn
                    elif bones[k]==hand: target=turn
                    weights[k]=lerpf(weights[k],target,free)
