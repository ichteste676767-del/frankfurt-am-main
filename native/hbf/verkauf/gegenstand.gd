extends "res://play/marktleute_ware.gd"
## Movable counter pieces, metres from the underside. Bake all the little
## rings, inlays, paper edges and ceramic details into one mesh per object.
const GOLD:="dca550"
const IVORY:="fff3d4"
const INK:="272329"
const RUBY:="a72225"
const COBALT:="224a82"
const STEEL:="b1b8bc"
const SPOUT:=Vector3(.123,.172,0)
const GRIP:=Vector3(-.105,.096,0)
const PIP:=[0,16,257,273,325,341,365]
const FACES:=[Vector3.ZERO,Vector3(PI*.5,0,0),Vector3(0,0,-PI*.5),Vector3(0,0,PI*.5),Vector3(-PI*.5,0,0),Vector3(PI,0,0)]

func tube(color: String,a: Vector3,b: Vector3,r: float) -> void:
    var axis:=b-a
    _add(_disc,color,(a+b)*.5,Vector3(r,axis.length(),r),Basis(Quaternion(Vector3.UP,axis.normalized())))

func disc(color: String,y: float,r: float,thick: float) -> void:
    _round(color,Vector3(0,y,0),r,thick)

func sphere(color: String,p: Vector3,scale_: Vector3) -> void:
    _add(_orb,color,p,scale_)

# Lathed profiles can include a return along the inside of a hollow vessel.
func turn(color: String,points: Array,n:=24) -> void:
    _tool.set_color(Color(color).srgb_to_linear())
    for i in n:
        var a:=TAU*i/n
        var b:=TAU*(i+1)/n
        var l:=Vector3(sin(a),0,cos(a))
        var r:=Vector3(sin(b),0,cos(b))
        for j in points.size()-1:
            var h: Vector2=points[j]
            var k: Vector2=points[j+1]
            var slope:=k-h
            for index in [0,2,1,1,2,3]:
                var v: Vector3=l if (index&1)==0 else r
                var q: Vector2=h if index<2 else k
                _tool.set_normal((v*slope.x-Vector3.UP*slope.y).normalized())
                _tool.set_uv(Vector2(float(i+(index&1))/n,q.x))
                _tool.add_vertex(v*q.y+Vector3.UP*q.x)

func build(key: String) -> void:
    _cube.size=Vector3.ONE
    _disc.height=1.
    _disc.top_radius=1.
    _disc.bottom_radius=1.
    _disc.radial_segments=14
    _disc.rings=0
    _orb.radial_segments=10
    _orb.rings=5
    _orb.height=1.
    _orb.radius=.5
    _tool=SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    match key:
        "kanne":
            turn("c24529",[Vector2(0,.058),Vector2(.009,.065),Vector2(.052,.073),Vector2(.115,.065),Vector2(.15,.052),Vector2(.17,.057)])
            for h in [.013,.028,.147,.162]: disc(IVORY,h,.067 if h<.03 else .056,.004)
            disc(STEEL,.174,.059,.009)
            disc(INK,.179,.044,.008)
            sphere(INK,Vector3(0,.195,0),Vector3(.045,.03,.046))
            tube("a03921",Vector3(.05,.07,0),Vector3(.089,.103,0),.026)
            tube("b53e21",Vector3(.085,.096,0),SPOUT,.018)
            tube(STEEL,SPOUT,SPOUT+Vector3(.004,.003,0),.02)
            tube(INK,Vector3(-.046,.147,0),Vector3(-.104,.154,0),.011)
            tube(INK,Vector3(-.104,.162,0),Vector3(-.104,.039,0),.014)
            tube(INK,Vector3(-.106,.037,0),Vector3(-.051,.028,0),.011)
            for x in [-1,1]: sphere(GOLD,Vector3(.0,.09,.068*x),Vector3(.065,.067,.006))
        "becher":
            turn(IVORY,[Vector2(0,.038),Vector2(.008,.04),Vector2(.114,.049),Vector2(.119,.052),Vector2(.123,.05),Vector2(.123,.046),Vector2(.006,.036)])
            turn("883321",[Vector2(.027,.043),Vector2(.09,.048)])
            turn(GOLD,[Vector2(.032,.044),Vector2(.035,.044)])
            sphere(IVORY,Vector3(0,.059,.046),Vector3(.042,.041,.003))
            sphere("7a3928",Vector3(0,.059,.049),Vector3(.019,.028,.003))
            disc("b88565",.005,.037,.005)
        "kaffee":
            disc("5b2b15",.0,.046,.003)
            for j in 17:
                var a:=TAU*j/17.
                sphere("d09552",Vector3(.037*sin(a),.002,.037*cos(a)),Vector3(.012,.002,.013))
        "strahl": disc("713811",.0,.005,1.)
        "stempel":
            _box(INK,Vector3(0,.005,0),Vector3(.09,.01,.065))
            _box("68412a",Vector3(0,.018,0),Vector3(.093,.016,.068))
            _box(GOLD,Vector3(0,.028,0),Vector3(.088,.005,.063))
            disc(INK,.043,.018,.036)
            turn(RUBY,[Vector2(.05,.014),Vector2(.097,.024),Vector2(.105,.026)])
            sphere(RUBY,Vector3(.0,.105,0),Vector3(.052,.039,.052))
            disc(GOLD,.057,.017,.007)
        "plan":
            _box("234477",Vector3(0,.005,0),Vector3(.309,.009,.233))
            for i in 4:
                _box(IVORY,Vector3(0,.011+.002*i,0),Vector3(.282,.002,.211),.022*i)
            _box(COBALT,Vector3(.0,.019,.079),Vector3(.267,.001,.031))
            for i in 12:
                for j in 2:
                    _box("817977",Vector3((j-.5)*.136,.019,.051-i*.012),Vector3(.103-.009*(i%3),.001,.002))
            _box(RUBY,Vector3(-.101,.02,.078),Vector3(.048,.002,.025))
        "marke":
            disc("a12e38",.0,.029,.0006)
            disc("dec5a1",.0004,.026,.0006)
            _box("b83b27",Vector3(0,.001,0),Vector3(.046,.001,.006),.26)
        "leder":
            turn("5e311e",[Vector2(0,.061),Vector2(.008,.061),Vector2(.122,.047),Vector2(.131,.045),Vector2(.134,.001)])
            for i in 2:
                disc("361c17",.011+.103*i,.062-.012*i,.013)
                disc(GOLD,.011+.103*i,.0624-.012*i,.002)
            disc("7d4624",.131,.044,.006)
            for i in 10: _box("e0a552",Vector3(.009,.021+i*.0087,.061-i*.00105),Vector3(.007,.0015,.0018))
            sphere(GOLD,Vector3(-.016,.071,.053),Vector3(.038,.041,.004))
        "würfel":
            _box(IVORY,Vector3.ZERO,Vector3.ONE*.030)
            for i in 6:
                var orient:=Basis.from_euler(FACES[i])
                for j in 9:
                    if PIP[i+1]&(1<<j):
                        var spot:=Vector3((j%3-1)*.008,.0151,(floori(j/3.)-1)*.008)
                        _add(_disc,RUBY if i==0 else INK,orient*spot,Vector3(.0026,.0006,.0026),orient)
        "matte":
            disc("412e21",.003,.154,.006)
            disc(GOLD,.006,.15,.002)
            disc("17504c",.008,.145,.003)
            disc("2b6457",.01,.087,.001)
        "tüte":
            _box("a96e38",Vector3(0,.067,0),Vector3(.193,.134,.116))
            _box("deb074",Vector3(0,.07,0),Vector3(.19,.132,.122))
            _box("f3cf95",Vector3(0,.131,.054),Vector3(.198,.028,.017))
            _box("bc4226",Vector3(0,.087,.062),Vector3(.027,.096,.003))
            _box("e6c482",Vector3(0,.09,.064),Vector3(.016,.047,.003))
            for s: float in [-1.,1.]:
                var p:=Vector3(-.059,.124,.05*s)
                for j in 9:
                    var a:=PI*(j+1)/9.
                    var q:=Vector3(-.059*cos(a),.124+.107*sin(a),.05*s*(1.-sin(a)))
                    tube("ad7641",p,q,.004)
                    p=q
                _box(IVORY,Vector3(.026,.066,.062*s),Vector3(.084,.071,.003))
                for k in 4:
                    _box(INK,Vector3(.026,.083-k*.012,.064*s),Vector3(.06-(k%2)*.012,.003,.001))
                _box(RUBY,Vector3(-.054,.07,.062*s),Vector3(.039,.039,.004))
                _box(IVORY,Vector3(-.054,.07,.065*s),Vector3(.032,.009,.002))
        "stöffche":
            disc("a0ced2",.006,.042,.012)
            turn("c17b19",[Vector2(.011,.041),Vector2(.138,.054)])
            disc("f4d378",.139,.054,.005)
            turn("c9e6d7",[Vector2(.141,.054),Vector2(.153,.056),Vector2(.154,.052)])
            for i in 12:
                for j in 2:
                    var a:=TAU*(i+j*.5)/12.
                    var p:=Vector3(sin(a),0,cos(a))*(.042+.006*j)+Vector3.UP*(.012+j*.062)
                    for k in [-1,1]:
                        var b: float=a+PI*k/12.
                        var end:=Vector3(sin(b),0,cos(b))*(.048+.006*j)+Vector3.UP*(.074+j*.062)
                        tube("ffd885",p,end,.0016)
        "brezel":
            _box("f5ddaf",Vector3(0,.002,0),Vector3(.227,.004,.162),-.06)
            var path:=[Vector2(-.076,.039),Vector2(.033,-.048),Vector2(.063,-.043),Vector2(.084,-.023),Vector2(.093,.011),Vector2(.078,.039),Vector2(.04,.053),Vector2(0,.056),Vector2(-.042,.052),Vector2(-.078,.04),Vector2(-.093,.015),Vector2(-.087,-.017),Vector2(-.071,-.042),Vector2(-.041,-.05),Vector2(.076,.039)]
            for j in path.size()-1:
                var a:=Vector3(path[j].x,.023,path[j].y)
                var b:=Vector3(path[j+1].x,.023,path[j+1].y)
                var r:=.012+.006*sin(PI*j/13.)
                if j==0:
                    a.y=.045
                    b.y=.042
                tube("ab511e",a,b,r)
                sphere("ad5019",a,Vector3.ONE*(2.*r))
                for k in 3:
                    sphere("ffeac4",a.lerp(b,k/3.)+Vector3(.003*sin(4*j+k),r*.98,.004*cos(j+k)),Vector3(.004,.003,.003))
        "kranz","weck","stück","handkäs","soss","mandeln": plate(key)
    _tool.index()
    mesh=_tool.commit()
    _tool=null
    _disc=null
    _cube=null
    _orb=null
    layers=1<<15
    cast_shadow=SHADOW_CASTING_SETTING_OFF

func plate(key: String) -> void:
    disc(IVORY,.006,.106,.011)
    turn(IVORY,[Vector2(.006,.104),Vector2(.018,.126),Vector2(.022,.124),Vector2(.011,.102)])
    turn(COBALT,[Vector2(.018,.119),Vector2(.02,.122)])
    match key:
        "kranz":
            for j in 6: _box("dda051" if j%2==0 else "ffebac",Vector3(0,.019+.014*j,0),Vector3(.112,.014,.074))
            for i in 8:
                for j in 6:
                    sphere("ab6329" if (i+j)%3 else "e5b048",Vector3(-.049+i*.014,.02+.014*j,.037),Vector3(.014,.014,.008))
            sphere(IVORY,Vector3(.0,.105,0),Vector3(.063,.036,.051))
            sphere(RUBY,Vector3(.0,.124,0),Vector3.ONE*.029)
        "weck","stück":
            sphere("d28c36",Vector3(0,.03,0),Vector3(.182,.049,.117))
            sphere("ffdd83",Vector3(0,.046,0),Vector3(.171,.014,.112))
            if key=="weck":
                sphere("bc6522",Vector3(0,.061,0),Vector3(.183,.041,.119))
                sphere("edbb62",Vector3(0,.08,0),Vector3(.136,.008,.02))
            else:
                for k in 8: _box(IVORY,Vector3((k-3.5)*.016,.052,.0),Vector3(.004,.003,.087),.21)
        "handkäs":
            for j in 2:
                _round("eab354",Vector3((j-.5)*.088,.032,0),.043,.038)
                for k in 5: _box("f4e3ba",Vector3((j-.5)*.088+.021*sin(k*2.),.053,.03*cos(k*2.)),Vector3(.016,.009,.01),k*.52)
        "soss":
            disc("698641",.014,.089,.009)
            for i in 4:
                var p:=Vector3(sin(PI*.5*i),0,cos(PI*.5*i))*.057
                sphere(IVORY,p+Vector3.UP*.021,Vector3(.062,.029,.068))
                sphere("f4b52f",p+Vector3.UP*.034,Vector3(.034,.009,.036))
        "mandeln":
            for j in 3:
                var p:=Vector3(sin(TAU*j/3.),0,cos(TAU*j/3.))*.044
                sphere("c88435",p+Vector3.UP*.031,Vector3(.055,.043,.055))
                for k in 3:
                    sphere("ffdca0",p+Vector3(.016*sin(TAU*k/3.),.045,.016*cos(TAU*k/3.)),Vector3(.014,.021,.017))
