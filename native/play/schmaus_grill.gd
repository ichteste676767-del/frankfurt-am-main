extends "res://play/schmaus_form.gd"
## The sandwich is open towards the guest (+Z), with the bread pressed
## together at the back. A rolled flatbread has its cut end facing +Z.
func _bread(at: Vector3,top: bool) -> void:
    var prior:=paint
    paint*=Transform3D(Basis(Vector3.RIGHT,-.41 if top else .0),at)
    if top:
        turn("bd6624",Vector3.ZERO,[1,0,66,0,77,5,80,11,76,15,62,20,34,23,1,25],36,.64,.029)
        turn("ecac4e",Vector3.ZERO,[80,8,79,12,74,16,63,20,42,23,1,26],36,.64,.033)
        for i in 121:
            var a:=rng.randf()*TAU
            var t:=sqrt(rng.randf())*.957
            var p:=Vector3(76.*t*sin(a),26.-12.*pow(t,2.4),48.*t*cos(a))
            if i%7==0:
                blob("b66821",p,Vector3(7,1.73,3),a,.094,6)
            else:
                blob("ffe3a1" if i%9 else "472512",p+Vector3.UP*1.25,Vector3(1.,.75,2.15),a,.03,6)
    else:
        turn("bf6729",Vector3.ZERO,[1,0,49,1,67,4,77,10,78,15,73,18,1,18],34,.67,.044)
        turn("f4c679",Vector3.ZERO,[76,14,77,16,76,19,64,21,1,20],34,.67,.031)
    paint=prior

func _leaves(at: Vector3,r: float,n: int) -> void:
    for j in n:
        var a:=j*2.399
        var p:=at+Vector3(sin(a)*r,cos(a*3.)*3.,cos(a)*r*.69)
        for k in 3:
            var dx:=a+k*.74
            var leaf:=p+Vector3(sin(dx)*8.,.0,cos(dx)*11.)
            blob(["619c27","92bd28","b1d53a"][(k+j)%3],leaf,Vector3(12,4,15),dx,.195,7,sin(j+k)*.42)

func _slice(at: Vector3,r: float,cucumber: bool) -> void:
    var old:=paint
    paint*=Transform3D(Basis(Vector3.RIGHT,.29)*Basis(Vector3.BACK,.2*sin(at.x)),at)
    disk("428335" if cucumber else "ce2b10",Vector3.ZERO,r,6.,15,1.,.03)
    disk("c9e880" if cucumber else "fc5822",Vector3.UP*5.,r*.86,2.,14)
    for k in 5:
        var a:=k*TAU/5.
        blob("fff0a7" if cucumber else "ffc159",Vector3(cos(a)*r*.52,7,sin(a)*r*.52),Vector3(2,.8,1.4),a,.0,5)
    paint=old

func _shavings(at: Vector3,chicken: bool,n: int) -> void:
    for i in n:
        var dx:=rng.randf_range(-1.,1.)
        var p:=at+Vector3(dx*60.,rng.randf_range(-4,7),rng.randf_range(-23,27)*(1.-dx*dx*.4))
        var brown: String=(["ce8131","f8b258","d77e24"] if chicken else ["914218","632509","b86329"])[i%3]
        blob(brown,p,Vector3(17,4.7,10),i*2.4,.15,7,sin(i*.69)*.71)
        if i%4==0:
            blob("ffc06a" if chicken else "daa470",p+Vector3.UP*3.2,Vector3(11,2,4),i*2.4,.19,7)

func _sauce(at: Vector3,green: bool,heat: int) -> void:
    var dye:="b4cf62" if green else "fff4d8"
    for j in 3:
        var path:=PackedVector3Array()
        for i in 23:
            var a:=(i-11)*.091
            var p:=at+Vector3(a*62.,-a*a*5.+sin(a*9)*1.6,sin(i*1.258)*9.+(j-1)*11.)
            path.append(p)
            if green or heat>0:
                var tint:="22622a" if green else "bd200b"
                blob(tint,p+Vector3.UP*3.6,Vector3(1.63,1.2,2.4),i*.71,.161,6)
        tube("dd2a0a" if heat>j else dye,path,4.46,7,.64)

func _sandwich(id: String,opt: int) -> void:
    var minced:=id in ["falafel","koefte"]
    var hot:=opt if minced else (1 if opt>1 else 0)
    _bread(Vector3.ZERO,false)
    _leaves(Vector3(0,23,4),54,16)
    if minced:
        for i in 5:
            var p:=Vector3((i-2)*28.,44,20-i%2*34.)
            if id=="falafel":
                blob("a75215",p,Vector3(18,18,19),.0,.141,13)
                for j in 23:
                    var a:=j*2.4
                    blob("e29324" if j%2==0 else "6b3206",p+Vector3(17*sin(a),10*cos(j),17*cos(a)),Vector3(2,1.5,2.8),a,.186,6)
            else:
                blob("6c3115",p,Vector3(18,16,24),i,.13)
                for j in 3:
                    blob("38170a",p+Vector3(0,12,j*8-7),Vector3(16,3,2),.2,.166,7)
    else:
        _shavings(Vector3(0,39,13),opt%2==1,53)
    for i in 8:
        var a:=rng.randf_range(-.54,.54)
        blob("9a2061" if i%2 else "6d1248",Vector3(-52+i*14,49+i%3,37.),Vector3(19,3,8),a,.17,7)
    for i in 5:
        _slice(Vector3(-48+i*24,55+i%2*4,32+i%2*5),17.,i%2==1)
        ring("ffe2db",Vector3(-41+i*18,64,31),15.,1.69,14,.62,sin(i)*3.)
    _sauce(Vector3(0,67,33),id=="grie",hot)
    _bread(Vector3(0,54,-8),true)

func _wrap(opt: int) -> void:
    var old:=paint
    paint*=Transform3D(Basis(Vector3.UP,.76)*Basis(Vector3.RIGHT,1.49),Vector3(-50,30,-51))
    turn("e9b46b",Vector3.ZERO,[1,0,28,2,33,12,37,134,37,143,32,144,31,135,1,130],23,1.,.024)
    for i in 39:
        var a:=rng.randf()*TAU
        blob("a96129",Vector3(35.*sin(a),rng.randf_range(70,143),35.*cos(a)),Vector3(6,3,2),a,.212,7)
    ring("ffe7a7",Vector3(0,144,0),35.,1.8,27,1.,.8)
    for i in 46:
        var a:=i*2.39996
        var t:=sqrt(rng.randf())*29.
        var tint: String=["bf2317","429433","eae798","9e265e","7aab2d","d7e554","ffecd3","f7e1b5",("cd812f" if opt%2 else "914722")][i%9]
        blob(tint,Vector3(sin(a)*t,rng.randf_range(141,150),cos(a)*t),Vector3(6,9,7),a,.193,7)
    ring("d82c0f" if opt>=2 else "fff1cf",Vector3(0,152,0),19,2.6,18,.63,2.)
    turn("fff1cf",Vector3.ZERO,[1,-1,33,-1,36,22,36,79,35,83,34,82])
    for y in [16,66,71]:
        ring("c92a18",Vector3(0,y,0),36.,2.2)
    paint=old

func _plate(opt: int) -> void:
    blob("e6c997",Vector3(-22,7,-24),Vector3(47,16,33),.0,.114,13)
    for i in 145:
        var a:=i*2.39
        var r:=sqrt(rng.randf())
        var p:=Vector3(-22+sin(a)*44*r,9+14*sqrt(1.-r*r),-24+cos(a)*31*r)
        blob("fff0bc" if i%3 else "ffd98d",p,Vector3(1.95,1.66,4.86),a,.117,5)
    _leaves(Vector3(41,7,-25),13,7)
    _slice(Vector3(43,22,-24),24,false)
    for j in 2:
        for i in 10:
            var p:=Vector3(-54+i*12,17,14+j*21.)
            blob("853214" if i%2 else "a34117",p,Vector3(13,14,12),.0,.153,9)
            blob("391505",p+Vector3(1,11,0),Vector3(2,2.6,10),.3,.15,6)
    for j in opt+1:
        tube("ba270e" if opt else "509223",[Vector3(-50,29,25-j*11),Vector3(-26,38,25-j*11),Vector3(6,36,20-j*8),Vector3(42,32,26-j*6)],6.,8,.21)

func meal(id: String,opt: int) -> void:
    if id=="dueruem":
        _wrap(opt)
    elif id=="adana":
        _plate(opt)
    else:
        _sandwich(id,opt)
