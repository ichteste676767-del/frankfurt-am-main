extends RefCounted
## Cut in the neutral pose of each scan. Transfer each point back to bind
## space once, sharing the resident's skeleton thereafter. One opaque surface
## per outfit including seams, brass hardware and the shop's enamel pin.
const Human=preload("res://humans/human.gd")
const CREAM:="ffe4b2"
const GOLD:="fdb351"
const RED:="bb2433"
const INK:="161d27"
var _surface: SurfaceTool
var _bind: Array[Transform3D]=[]
var _joints:=PackedFloat32Array()
var _height: float
var _cloth: String
var _profile: PackedFloat32Array
var _yoke: float
var _spine: int
var _head: int
var _segments: Dictionary={}
var _tailoring:=""

func sew(h: Human,role: String) -> void:
    _surface=SurfaceTool.new()
    _bind.clear()
    _joints.clear()
    _tailoring=role
    _surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    _height=h.height
    _spine=h.slots.Spine
    _head=h.slots.Head
    for i in h.matrices.size():
        _bind.append((h.matrices[i]*h.model.inverse[i]).affine_inverse())
        _joints.append(h.matrices[i].origin.y)
    match role:
        "grill","obst","cafe": _apron(role=="grill")
        "mode","kiosk": _ribbon(role=="mode")
        "vinyl": _headphones()
        "flirt": _jewels(h)
        "local": _watch(h)
        "salon","nacht","friseur": _pin(role)
        _: return
    _surface.index()
    var uniform:=MeshInstance3D.new()
    uniform.name="Handwerk"
    uniform.mesh=_surface.commit()
    uniform.layers=1<<15
    uniform.visibility_range_end=18. if role in ["grill","obst","vinyl","mode","kiosk","cafe"] else 8.5
    uniform.visibility_range_end_margin=1.4
    uniform.custom_aabb=Human.BOX
    uniform.skeleton=NodePath()
    uniform.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    h.add_child(uniform)
    h.parts.workwear=uniform
    RenderingServer.instance_attach_skeleton(uniform.get_instance(),h.skeleton)

func _vertex(pos: Vector3,n: Vector3,bone: int) -> void:
    var j:=bone
    var k:=bone
    var blend:=.0
    if bone<0:
        k=0
        while k<_spine and pos.y>_joints[k]:
            k+=1
        j=maxi(0,k-1)
        if j!=k:
            blend=clampf(inverse_lerp(_joints[j],_joints[k],pos.y),.0,1.)
    _surface.set_bones(PackedInt32Array([j,k,0,0]))
    _surface.set_weights(PackedFloat32Array([1.-blend,blend,.0,.0]))
    _surface.set_normal((_bind[j].basis*n).normalized())
    _surface.set_uv(Vector2(pos.x,pos.y))
    _surface.add_vertex((_bind[j]*pos).lerp(_bind[k]*pos,blend))

func _panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: String,bone:=-1) -> void:
    var normal:=(b-a).cross(d-a).normalized()
    if normal.z<.0: normal=-normal
    _surface.set_color(Color(ink).srgb_to_linear())
    for p: Vector3 in [a,d,c,a,c,b]:
        _vertex(p,normal,bone)

func _part(kind: String,p: Vector3,r: Vector3,tilt: Basis,color: String,j: int) -> void:
    if not _segments.has(kind):
        var shape: PrimitiveMesh
        if kind=="box":
            shape=BoxMesh.new()
        elif kind=="stone":
            var orb:=SphereMesh.new()
            orb.rings=5
            orb.radial_segments=9
            shape=orb
        elif kind=="loop":
            var hoop:=TorusMesh.new()
            hoop.outer_radius=.5
            hoop.inner_radius=.422
            hoop.rings=19
            hoop.ring_segments=5
            shape=hoop
        else:
            var disc:=CylinderMesh.new()
            disc.radial_segments=19
            disc.rings=0
            shape=disc
        _segments[kind]=shape.get_mesh_arrays()
    var arrays: Array=_segments[kind]
    _surface.set_color(Color(color).srgb_to_linear())
    for i in arrays[Mesh.ARRAY_INDEX]:
        var v: Vector3=arrays[Mesh.ARRAY_VERTEX][i]
        var n: Vector3=arrays[Mesh.ARRAY_NORMAL][i]
        _vertex(p+tilt*(r*v),tilt*(n/r).normalized(),j)

# Front depths in mm, sampled at 2.7% increments of model height. A little
# fullness over the abdomen keeps the cloth away from the underlying shirt.
func _front(x: float,t: float,z:=.0) -> Vector3:
    var row:=clampf((t-.43)/.027,.0,_profile.size()-1.001)
    var i:=floori(row)
    var depth:=lerpf(_profile[i],_profile[i+1],row-i)*.001
    var fold:=.0026*sin(x*104.+t*11.)+.0019*sin(x*55.-t*25.)
    var curve:=x*x*lerpf(1.14,1.72,smoothstep(.552,.62,t))
    if _tailoring in ["kiosk","mode"]:
        var s:=signf(x)
        var weight:=smoothstep(.72,.855,t)
        x+=.01*sin(t*31.+s)*(.87-weight)+s*.018*weight
        depth+=.008*sin(41.*t+s)*(.83-weight)
    elif absf(x)>.158:
        # Soft side folds at the waist, leaving room for the thighs.
        var skirt:=smoothstep(.403,.574,t)
        curve+=smoothstep(.16,.233,absf(x))*(.013+.059*skirt)
        depth+=.011*(1.-skirt)
    return Vector3(x,t*_height,depth+fold+z-curve)

func _rectangle(left: float,right: float,bottom: float,top: float,z: float,color: String) -> void:
    _panel(_front(left,bottom,z),_front(right,bottom,z),_front(right,top,z),_front(left,top,z),color)

func _strap(x: float,width: float,top: float,bottom: float,color: String) -> void:
    var left:=x-width*.5
    var right:=x+width*.5
    for i in 12:
        var a:=lerpf(bottom,top,i/12.)
        var b:=lerpf(bottom,top,(i+1)/12.)
        _rectangle(left,right,a,b,.002,color)
    var a:=_front(left,top)
    var b:=_front(right,top)
    for k: Vector2 in [Vector2(.016,_yoke-.008),Vector2(-.024,_yoke),Vector2(-.078,_yoke-.011),Vector2(-.126,_yoke-.045),Vector2(-.153,_yoke-.124)]:
        var slope:=signf(x)*.39*width
        var c:=Vector3(right,k.y-slope*.5,k.x)
        var d:=Vector3(left,k.y+slope*.5,k.x)
        _panel(a,b,c,d,color,_spine)
        a=d
        b=c

func _apron(grill: bool) -> void:
    _cloth="105a58" if grill else "336442"
    _profile=PackedFloat32Array([221,215,212,211,213,218,216,215,205,187,172,153,140,110,93,76]) if grill else PackedFloat32Array([163,164,162,162,157,154,153,151,145,151,153,138,113,97,64,59])
    _yoke=1.48 if grill else 1.331
    var stripe:="df7638" if grill else "d3db79"
    var w:=.222 if grill else .187
    if _tailoring=="cafe":
        _profile=PackedFloat32Array([153,154,144,141,148,150,146,137,135,138,159,148,143,128,112,101])
        _yoke=1.394
        _cloth="10504b"
        stripe="dda74a"
        w=.18
    for i in 17:
        var low:=.403+i*.021
        var high:=low+.021
        var a:=w*lerpf(1.,.55,smoothstep(.596,.701,low))
        var b:=w*lerpf(1.,.55,smoothstep(.596,.701,high))
        for k in 16:
            var u:=(k-8)/8.
            var v:=(k-7)/8.
            var ink:=_cloth
            if i==1 or i==15: ink=stripe
            if i==8: ink="233635" if grill else "233c2c"
            if i<8 and k>=3 and k<13 and i>=3:
                ink="184844" if grill else "2c5336"
            var hem:=.0037*cos(u*5.) if i==0 else .0
            _panel(_front(u*a,low+hem),_front(v*a,low+hem),_front(v*b,high),_front(u*b,high),ink)
    # Long stitched pocket with bound selvage, tab and hanging loop.
    for j in 10:
        var a:=(j-5)*.021
        _rectangle(a,a+.021,.565,.569,.004,CREAM)
    _rectangle(.068,.092,.541,.564,.006,stripe)
    for s: float in [-1.,1.]:
        _strap(.093*s,.033,.798,.752,_cloth)
        _part("disc",_front(.093*s,.744,.005),Vector3(.019,.003,.019),Basis(Vector3.RIGHT,PI*.5),GOLD,_spine)
    # Embroidered shop emblem, large enough to read in shoulder view.
    _patch(Vector2(.0,.68),Vector2(.058,.059),CREAM,.006)
    if _tailoring=="cafe":
        _patch(Vector2(-.004,.677),Vector2(.034,.025),"d59022",.008)
        _patch(Vector2(.019,.69),Vector2(.015,.016),"d59022",.009)
        _patch(Vector2(.038,.69),Vector2(.008,.003),_cloth,.009)
        _patch(Vector2(.02,.692),Vector2(.003,.003),_cloth,.011)
        _patch(Vector2(-.011,.68),Vector2(.018,.012),_cloth,.011)
    elif grill:
        for i in 3:
            _patch(Vector2((i-1)*.024,.68),Vector2(.009,.036 if i==1 else .022),"c84225",.009)
    else:
        _patch(Vector2(.0,.674),Vector2(.036,.035),"f08323",.009)
        _patch(Vector2(.012,.698),Vector2(.018,.008),_cloth,.009)

func _patch(at: Vector2,r: Vector2,color: String,z: float) -> void:
    for i in 10:
        var a:=PI*i/10.-PI*.5
        var b:=PI*(i+1)/10.-PI*.5
        var low:=at.y+sin(a)*r.y/_height
        var high:=at.y+sin(b)*r.y/_height
        var w:=maxf(.001,r.x*cos(a))
        var v:=maxf(.001,r.x*cos(b))
        for j in 4:
            var x:=(j-2.)*.5
            _panel(_front(at.x+w*x,low,z),_front(at.x+w*(x+.5),low,z),_front(at.x+v*(x+.5),high,z),_front(at.x+v*x,high,z),color)

func _ribbon(tape: bool) -> void:
    _profile=PackedFloat32Array([158,162,162,172,181,179,174,177,177,182,193,194,163,156,127,99]) if tape else PackedFloat32Array([205,199,192,185,184,200,202,199,195,181,164,160,146,126,97,62])
    _yoke=1.401 if tape else 1.512
    var width:=.032 if tape else .086
    for side: float in [-1.,1.]:
        var x:=side*(.107 if tape else .113)
        var bottom:=.503 if side<.0 else .567
        _strap(x,width,.795,bottom,"eebe35" if tape else "761329")
        if tape:
            for i in 36:
                var t:=bottom+.0078*i
                if t>.79: break
                _rectangle(x-.014,x+(.003 if i%5==0 else -.006),t,t+.0014,.006,INK)
            _rectangle(x-.015,x+.015,bottom,bottom+.013,.006,"a46a29")
        else:
            for i in 6:
                var t:=bottom+.039*i
                _rectangle(x-.044,x+.044,t,t+.016,.005,INK)
                _rectangle(x-.044,x+.044,t+.017,t+.021,.006,CREAM)
            for i in 8:
                var a:=x-.043+i*.011
                _rectangle(a,a+.007,bottom-.027,bottom,.002,CREAM if i%2 else RED)

func _headphones() -> void:
    for side: float in [-1.,1.]:
        var at:=Vector3(side*.089,1.481,.097)
        var tilt:=Basis(Vector3.UP,.74*side)*Basis(Vector3.RIGHT,PI*.429)
        _part("disc",at,Vector3(.119,.032,.13),tilt,"141416",_spine)
        _part("disc",at+tilt.y*.038,Vector3(.111,.008,.111),tilt,"ab562c",_spine)
        _part("disc",at+tilt.y*.052,Vector3(.097,.011,.097),tilt,"1d2128",_spine)
        _part("disc",at+tilt.y*.064,Vector3(.024,.002,.024),tilt,"a69889",_spine)
        _part("box",at+Vector3(.021*side,.062,-.069),Vector3(.025,.121,.03),Basis(Vector3.RIGHT,-.81),"22262c",_spine)
        _part("box",at+Vector3(.021*side,.103,-.169),Vector3(.019,.032,.121),Basis.IDENTITY,"2b3038",_spine)

func _pin(role: String) -> void:
    var at: Vector3={"salon":Vector3(.097,1.226,.099),"nacht":Vector3(.104,1.269,.144),"friseur":Vector3(.102,1.312,.146)}[role]
    var face:=Basis(Vector3.UP,.24)*Basis(Vector3.RIGHT,PI*.45)
    _part("disc",at,Vector3(.062,.006,.062),face,"e0ac62",_spine)
    _part("disc",at+face.y*.007,Vector3(.056,.002,.056),face,{"nacht":"892046","friseur":"082f36","salon":"644aa7"}[role],_spine)
    if role=="friseur":
        for i in 3:
            _part("box",at+face.y*.011+Vector3(0,(i-1)*.012,0),Vector3(.026,.01,.004),Basis(Vector3.BACK,.31),RED if i==1 else CREAM,_spine)
    else:
        for i in 5:
            var angle:=i*TAU/5.
            var p:=at+Vector3(.013*cos(angle),.013*sin(angle),.012)
            _part("stone",p,Vector3(.02,.008,.009),Basis(Vector3.BACK,angle),GOLD if role=="nacht" else CREAM,_spine)

func _jewels(h: Human) -> void:
    var pose: Basis=(h.matrices[_head].basis*h.model.inverse[_head].basis).orthonormalized()
    for s: float in [-1.,1.]:
        var ear:=h.matrices[_head].origin+pose*Vector3(.074*s,.026,.015)
        _part("stone",ear,Vector3(.013,.006,.013),Basis.IDENTITY,GOLD,_head)
        _part("loop",ear-Vector3.UP*.021,Vector3(.052,.055,.052),Basis(Vector3.UP,s*.55)*Basis(Vector3.RIGHT,PI*.5),GOLD,_head)
        _part("stone",ear-Vector3.UP*.046,Vector3(.018,.014,.017),Basis.IDENTITY,"46cabc",_head)
    var cuff: int=h.slots.LeftForeArm
    var wrist:=h.matrices[h.slots.LeftHand].origin
    var up:=wrist.direction_to(h.matrices[cuff].origin)
    var edge:=up.cross(Vector3.BACK).normalized()
    var axis:=Basis(edge,up,edge.cross(up))
    for i in 3:
        var at:=wrist+up*(.018+i*.009)
        _part("loop",at,Vector3(.084,.075,.084),axis,GOLD if i!=1 else "37c1af",cuff)

func _watch(h: Human) -> void:
    var forearm: int=h.slots.RightForeArm
    var wrist:=h.matrices[h.slots.RightHand].origin
    var up:=wrist.direction_to(h.matrices[forearm].origin)
    var front:=Vector3.LEFT.slide(up).normalized()
    var b:=Basis(up.cross(front),up,front)
    var at:=wrist+up*.044
    _part("loop",at,Vector3(.098,.288,.098),b,"4d2e1c",forearm)
    var face:=b*Basis(Vector3.RIGHT,PI*.5)
    _part("disc",at+front*.045,Vector3(.047,.006,.047),face,GOLD,forearm)
    _part("disc",at+front*.052,Vector3(.041,.002,.041),face,"113248",forearm)
    _part("box",at+front*.055,Vector3(.029,.002,.002),b*Basis(Vector3.BACK,.63),CREAM,forearm)
