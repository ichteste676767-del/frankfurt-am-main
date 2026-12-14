extends "res://play/schmaus_form.gd"
## Goldammer porcelain, the tulip glass, pressed juice and pastry slices.
## Local origin is the centre of the base of each object.
const IVORY:="fff3d9"
const GOLD:="dda749"
const GREEN:="145447"
const FOAM:="fff9eb"
const TEA:="a6360c"
const COOL:={"main":"f37319","orange":"ffad16","granat":"a70c2e","apfel":"d59726","ayran":"f6f7ed"}
const WARM:={"espresso":"4c2416","kaffee":"351c14","cappuccino":"b46a32","kakao":"642c19","cay":TEA}

static func rim(id: String) -> Vector2:
    if id=="cay": return Vector2(32,98)
    if id=="ayran": return Vector2(39,112)
    if id in COOL: return Vector2(36,134)
    if id=="espresso": return Vector2(31,53)
    if id=="kaffee": return Vector2(39,76)
    return Vector2(46,74)

func saucer(id: String,option: int) -> void:
    var r:=61. if id in ["espresso","cay"] else 78.
    turn(IVORY,Vector3.ZERO,[1,1,r*.48,1,r*.6,2,r*.92,7,r,11,r,12,r*.94,12,r*.64,6,r*.56,5,1,5],40)
    ring("c33523" if id=="cay" else GOLD,Vector3(0,11.6,0),r*.935,1.1)
    if id in ["kaffee","espresso","cay"]:
        for i in option:
            slab("fef5d6",Vector3(-r*.64,7.,-8.+18.*i),16,14,16,.22-i*.31,2.)
    var q:=Vector3(.0,10,r*.66)
    tube("9c907a",[q+Vector3(-29,0,0),q+Vector3(61,5,0)],2.3,8)
    blob("d7d2c5",q+Vector3(-33,0,0),Vector3(16,2,9))
    blob("c4baa8",q+Vector3(57,5,0),Vector3(12,1.5,4))

func cup(id: String) -> void:
    var size:=rim(id)
    var r:=size.x
    var h:=size.y
    if id=="cay":
        # A ruby core and specular fluting on the clear edges.
        turn("dcbb8e",Vector3.ZERO,[1,0,25,0,27,3,26,6,1,7],32)
        ring("ffe3bc",Vector3(0,96,0),30.3,1.28)
        ring("efb443",Vector3(0,90,0),29.5,1.)
        for k in [0.,.16,-2.61]:
            var line:=PackedVector3Array()
            for p in [Vector2(29,13),Vector2(31,24),Vector2(28.8,34),Vector2(23.6,48),Vector2(22.8,58),Vector2(25,72),Vector2(30,89)]:
                line.append(Vector3(cos(k)*p.x,p.y,sin(k)*p.x))
            tube("f6c888",line,.79,5)
    elif id=="ayran":
        turn("eae7d7",Vector3.ZERO,[1,0,28,0,29,5,37,106,38,111,36,112,34,108,32,93,1,85])
        turn("155e97",Vector3.ZERO,[29.5,7,30,11,30.7,23,30.6,24])
        turn("155e97",Vector3.ZERO,[34.5,71,35.,73,37.7,100,36.4,101])
        for k in 12:
            var a:=k*PI/6.
            blob("107aa1",Vector3(cos(a)*32,46.,sin(a)*32),Vector3(5,11,5),.0,.04,8)
        ring("fffcf5",Vector3(0,110,0),38,2.1)
    elif id in COOL:
        turn("d1aa79",Vector3.ZERO,[1,0,27,0,29,3,29,9,1,9])
        ring("fce9c0",Vector3(0,7,0),28,1.)
        ring("f3d9ae",Vector3(0,132,0),35.6,1.35)
        for k in 20:
            var a:=k*PI*.1
            var d:=Vector3(cos(a),0,sin(a))
            tube("f6bf7d" if k%4 else "fce5cc",[d*28.9+Vector3.UP*6.,d*31.+Vector3.UP*46.],.9,5,.46)
            if k%5==1:
                tube("ffe7bb",[d*31.7+Vector3.UP*55.,d*35.8+Vector3.UP*131.],.63,6,1.6)
            if k%3==0:
                blob("fff5cb",d*33.6+Vector3.UP*rng.randf_range(89,101),Vector3(1.13,1.77,1.13))
    else:
        var glaze:="166453" if id=="espresso" else IVORY
        turn(glaze,Vector3.ZERO,[1,0,r*.57,0,r*.62,3,r*.61,6,r*.74,h*.17,r*.91,h*.39,r*.985,h*.73,r,h-3,r-1,h,r-3,h,r-4,h-3,r*.8,h*.41,r*.61,h*.23,1,h*.22],40)
        ring(GOLD,Vector3(0,h-4,0),r,1.1)
        ring(GOLD,Vector3(0,4,0),r*.61,1.)
        # A classic C handle and a small goldfinch on both faces.
        var loop:=PackedVector3Array()
        for i in 17:
            var angle:=-.51+i*.259
            loop.push_back(Vector3(r*.94+sin(angle)*r*.58,h*(.531+.284*cos(angle)),0))
        tube(glaze,loop,r*.114,9)
        for sign_ in [-1,1]:
            var q:=Vector3(0,h*.57,sign_*r*.939)
            blob(GOLD,q,Vector3(9,8,2))
            blob("e8942b",q+Vector3(5,6,0),Vector3(5,5,2))
            blob("8c561b",q+Vector3(-3,-.4,sign_*1.1),Vector3(6,3,2))
            blob("362711",q+Vector3(6,7,sign_*2.),Vector3(1,1,.6),0.,0.,6)

func glass(id: String) -> void:
    if id=="cay":
        turn("ffdec1",Vector3.ZERO,[24,6,29,12,30,22,28,34,23,48,22,58,24,72,29,89,31,96],36)
    elif id in COOL and id!="ayran":
        turn("e9f1fb",Vector3.ZERO,[29,9,36,132],36)

func liquid(id: String,opt: int) -> void:
    var r:=rim(id).x-3.5
    var milk:=id in ["cappuccino","kakao"]
    var hot:=id in WARM
    var dye: String=WARM[id] if hot else COOL[id]
    if id=="cay":
        turn("8a2106",Vector3(0,-89,0),[1,6,24,6,29,12,30,22,28,34,23,48,22,58,24,72,28,89],36)
    elif not hot and id!="ayran":
        turn(dye,Vector3(0,-125,0),[1,8,28,8,34,124,32.5,125],36)
    disk(dye,Vector3(0,-2,0),r,2.,40)
    ring("e0a558" if hot else "ffdb92",Vector3(0,0,0),r*.94,.98,36)
    if milk:
        disk("cc8646" if id=="cappuccino" else "844120",Vector3.ZERO,r*.93,.6,36)
        # Tulip with feathered milk lines pulled through the crema.
        var ink:=FOAM if opt!=1 else "ffe3b2"
        for i in 10:
            var v:=float(i)/10.
            for k in [-1.,1.]:
                var path:=PackedVector3Array()
                for j in 9:
                    var t:=j*.125
                    var x: float=k*sin(t*2.35)*r*(.63-.48*v)
                    path.push_back(Vector3(x,1.31+i*.062,r*(.58-v*.97-t*t*.32)))
                tube(ink,path,3.-v*1.03,6,.22)
        tube(ink,[Vector3(0,2.1,29),Vector3(0,2.2,-25)],1.8,7,.25)
        for k in [-1,1]:
            blob(ink,Vector3(5*k,1.6,-21),Vector3(7,1.1,8),-.4*k)
        if opt>0:
            for j in 72:
                var a:=rng.randf()*TAU
                var q:=sqrt(rng.randf())*r*.81
                blob("512618" if opt==1 else "b36322",Vector3(cos(a)*q,3.,sin(a)*q),Vector3(.9,.6,1.2),.0,.07,5)
    elif id!="cay":
        var foam:="e2ab6d" if hot else ("fffef1" if id=="ayran" else "ffcf89")
        for i in 36:
            var theta:=TAU*rng.randf()
            var d:=r*rng.randf_range(.68,.98)
            blob(foam,Vector3(cos(theta)*d,.38,sin(theta)*d),Vector3(1,.49,1)*rng.randf_range(.67,2.8),.0,.07,6)
    if opt==1 and not hot:
        for i in 3:
            var a:=-1.+i
            var dir:=Vector3(sin(a),.31,cos(a))
            blob("529e39",dir*14.,Vector3(7,1.6,15),a,.094,10,-.31)
            tube("b4d65c",[Vector3(0,2,0),dir*25.],.76,5,.1)

func _cream(at: Vector3,size_: float) -> void:
    var path:=PackedVector3Array()
    for i in 45:
        var u:=i/44.
        var radial:=(1.-u)*size_
        path.append(at+Vector3(cos(i*.47)*radial,size_*(u*1.49+.46),sin(i*.47)*radial))
    tube("fff5de",path,size_*.48,10,.21)
    blob(IVORY,at+Vector3.UP*size_*.58,Vector3(.94,.65,.94)*size_)

func _kranz() -> void:
    var foot:=PackedVector2Array([Vector2(-56,43),Vector2(-22,47),Vector2(19,47),Vector2(56,43),Vector2(24,-37),Vector2(0,-34),Vector2(-24,-37)])
    var y:=.0
    for layer in [["d29b4d",3],["f1c671",14],["fff0bf",6],["ab1722",3],["fdde8c",15],["fff0c1",7],["f7d486",14],["fff2cb",5]]:
        slice_(layer[0],foot,y,layer[1])
        y+=layer[1]
    # Hazelnut brittle densely scattered along the outside and top.
    for i in 302:
        var x:=rng.randf_range(-1.,1.)
        var z:=rng.randf_range(-34,43)
        var v:=Vector3(x*(38.+.37*z),67,z)
        if i%2==0:
            v=Vector3(x*55.,rng.randf_range(1,66),47.-x*x*4.)
        blob(["a25014","cd7d26","d89136","e1ad4a"][i%4],v,Vector3(1.49,1.,1.21)*rng.randf_range(1.36,3.55),i*.76,.147,5)
    _cream(Vector3(0,69,6),17.)
    blob("b40e22",Vector3(0,99,6),Vector3(12.,11.,11.),.0,.03,18)
    blob("ff8380",Vector3(5,105,14),Vector3(2,2,2))

func pastry(id: String,opt: int) -> void:
    if id=="kranz":
        _kranz()
    elif id=="kaese":
        var foot:=PackedVector2Array([Vector2(-52,38),Vector2(-27,46),Vector2(0,49),Vector2(27,46),Vector2(52,38),Vector2(0,-71)])
        slice_("b16826",foot,.0,7.)
        slice_("ffecb1",foot,7.,49.)
        slice_("e2a04b",foot,56.,2.)
        for i in 75:
            var z:=rng.randf_range(-47.,38.)
            var p:=Vector3(rng.randf_range(-1.,1.)*(24.+z*.41),58.,z)
            blob("ca752a" if i%3==1 else "fac265",p,Vector3(5,1.1,6),i*2.4,.15,6)
        for i in 18:
            var x:=rng.randf_range(-49,49)
            blob("bd6b28",Vector3(x,32,48.-x*x*.004),Vector3(5,25,3),.0,.09,7)
    elif id=="streusel":
        slab("c17b2b",Vector3(-5,0,0),101,17,85,.0,5.)
        slab("ebba67",Vector3(-5,17,0),99,15,84,.0,5.)
        for i in 11:
            blob("f1d78f",Vector3(-47+i*8,33,0),Vector3(11,10,42),.1,.07)
        for i in 138:
            var p:=Vector3(rng.randf_range(-50,39),rng.randf_range(42,49),rng.randf_range(-40,40))
            blob(["d69236","e8ba6e","c47929","fff5dd"][i%4],p,Vector3(7,4.6,6),i*1.57,.14,6)
    else:
        turn("cf8538",Vector3.ZERO,[1,0,22,1,26,8,21,24,12,36,1,39],20,1.,.04)
        for k in 3:
            var a:=TAU*k/3.
            blob("fff2c2",Vector3(sin(a)*19.,20.,cos(a)*19.),Vector3(8,4,17),a,.047,12,1.08)
        disk("e3b46d",Vector3.ZERO,28,2.)
    if opt==1:
        _cream(Vector3(59,0,-12),14.)
    for j in 17:
        var a:=TAU*rng.randf()
        blob("cb8e43",Vector3(65.*cos(a),.64,58.*sin(a)),Vector3(1.6,1,2),a,.13,5)
