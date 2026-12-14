extends "res://play/marktleute_ware.gd"
## One coloured mesh per moving prop. In fruit space the origin is the
## fruit's centre. The tongs pivot between the fingers, jaws along +Z.
func setup(kind: String) -> void:
    _cube.size=Vector3.ONE
    _disc.height=1.
    _disc.top_radius=1.
    _disc.bottom_radius=1.
    _disc.radial_segments=12
    _disc.rings=0
    _orb.radial_segments=14
    _orb.rings=7
    _tool=SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    match kind:
        "apfel","birne","orange": _fruit(kind)
        "zange": _tongs()
        "probe","senf","scharf","grie": _portion(kind)
        "deckel": _board(true)
        "schild": _board(false)
    _tool.index()
    mesh=_tool.commit()
    _tool=null
    layers=1<<15
    cast_shadow=SHADOW_CASTING_SETTING_OFF

const APPLE:=[Vector2(.001,-.034),Vector2(.017,-.042),Vector2(.032,-.039),Vector2(.044,-.022),Vector2(.052,.0),Vector2(.053,.018),Vector2(.047,.031),Vector2(.034,.042),Vector2(.018,.044),Vector2(.0,.034)]
const PEAR:=[Vector2(.0,-.055),Vector2(.021,-.054),Vector2(.038,-.045),Vector2(.048,-.028),Vector2(.049,-.013),Vector2(.046,.0),Vector2(.035,.019),Vector2(.028,.036),Vector2(.024,.056),Vector2(.018,.065),Vector2(.0,.071)]

func _skin(profile: Array,j: int,k: int) -> void:
    var angle:=TAU*k/18.
    var p: Vector2=profile[j]
    var tangent: Vector2=(profile[mini(j+1,profile.size()-1)]-profile[maxi(0,j-1)]).normalized()
    var direction:=Vector3(cos(angle),.0,sin(angle))
    var normal: Vector3=(direction*tangent.y-Vector3.UP*tangent.x).normalized()
    var mottled:=.51+.234*sin(angle*3.+p.y*41.)+.083*sin(angle*7.+p.y*23.)+p.y*3.
    var color:=Color("ad1914").lerp(Color("f85321"),mottled)
    var seam:=.0017*cos(5.*angle)*smoothstep(.007,.036,absf(p.y))
    var point:=direction*p.x+Vector3.UP*(p.y+seam)
    if profile==PEAR:
        point.x+=smoothstep(.0,.064,p.y)*.009
        color=Color("91a625").lerp(Color("edcb53"),mottled)
    _tool.set_color(color.srgb_to_linear())
    _tool.set_normal(normal)
    _tool.set_uv(Vector2(point.x,point.y))
    _tool.add_vertex(point)

func _fruit(kind: String) -> void:
    if kind=="orange":
        _add(_orb,"ff8510",Vector3.ZERO,Vector3(.107,.102,.107))
        _round("a35919",Vector3(.0,.051,.0),.007,.004)
        return
    var profile:=PEAR if kind=="birne" else APPLE
    for j in profile.size()-1:
        for k in 18:
            _skin(profile,j,k)
            _skin(profile,j,k+1)
            _skin(profile,j+1,k)
            _skin(profile,j+1,k)
            _skin(profile,j,k+1)
            _skin(profile,j+1,k+1)
    var crown:=Vector3(.01,.069,.0) if kind=="birne" else Vector3(.0,.036,.0)
    _add(_disc,"71422a",crown+Vector3(.004,.012,.0),Vector3(.003,.031,.003),Basis(Vector3.BACK,-.3))
    _add(_orb,"628b28",crown+Vector3(.019,.024,.0),Vector3(.046,.008,.023),Basis.from_euler(Vector3(.38,-.16,.41)))

func _tongs() -> void:
    _box("584236",Vector3(0.,.0,-.061),Vector3(.021,.017,.025))
    for s: float in [-1.,1.]:
        var turn:=Basis(Vector3.UP,s*.084)
        var at:=Vector3(s*.015,.0,.062)
        _add(_cube,"b8b7ab",at,Vector3(.007,.019,.269),turn)
        _add(_cube,"6d3522",at-turn.z*.073,Vector3(.012,.026,.109),turn)
        _add(_cube,"ccc4a8",at+turn.z*.124,Vector3(.01,.033,.074),turn)
        for i in 4:
            _add(_cube,"f4e3bf",at+turn.z*(.11+.015*i)-turn.x*s*.006,Vector3(.01,.035,.006),turn)

func _portion(kind: String) -> void:
    # Pleated paper boat, grilled ends, mustard and a wooden fork.
    _box("ebe0c7",Vector3(0,.0,.0),Vector3(.15,.006,.094))
    for s: float in [-1.,1.]:
        _add(_cube,"fff1d2",Vector3(.0,.016,.052*s),Vector3(.17,.036,.004),Basis(Vector3.RIGHT,s*.34))
        _add(_cube,"e9dbba",Vector3(.079*s,.016,.0),Vector3(.004,.036,.109),Basis(Vector3.BACK,-s*.34))
    if kind=="grie":
        # Two loose layers and narrow cut ends, kept inside the paper rim.
        for j in 22:
            var turn:=Basis.from_euler(Vector3(.26*sin(j*1.41),.49*cos(j*2.7),.215*sin(j*2.)))
            var pos:=Vector3(.0106*(j%11-5),.016+.015*floorf(j/11.)+.003*(j%3),.006*cos(j*.72))
            _add(_cube,"fabe4d" if j%3 else "db8b2a",pos,Vector3(.011,.013,.072+.008*cos(j*3.)))
        for j in 12:
            var x: float=.0093*(j-5)
            var z:=.013*sin(j*.95)
            _add(_orb,"85984c" if j%3 else "a4b260",Vector3(x,.043,z),Vector3(.03,.015,.029))
            _box("445c21",Vector3(x,.050,z),Vector3(.003,.002,.006),j*.83)
    for j in (0 if kind=="grie" else 3):
        var pos:=Vector3(-.044+j*.046,.036,.002*sin(j*6.))
        _add(_disc,"843a1b",pos,Vector3(.031,.043,.031),Basis(Vector3.BACK,PI*.5))
        _add(_disc,"df9062",pos+Vector3.RIGHT*.022,Vector3(.027,.002,.027),Basis(Vector3.BACK,PI*.5))
        if kind!="probe":
            _add(_orb,"eaa529" if kind=="senf" else "df3216",pos+Vector3.UP*.031,Vector3(.061,.013,.022),Basis(Vector3.UP,.34 if j==1 else -.34))
    _add(_cube,"dea75b",Vector3(.043,.086,.004),Vector3(.006,.078,.004),Basis(Vector3.BACK,-.38))

func _board(hatch: bool) -> void:
    var w:=.347 if hatch else .755
    var h:=.217 if hatch else .251
    var ink:="8a241b" if hatch else "133d35"
    _box(ink,Vector3.ZERO,Vector3(w,h,.012))
    for s: float in [-1.,1.]:
        _box("f9d99a",Vector3(.0,s*(h*.5-.009),.007),Vector3(w-.014,.004,.002))
        _box("f9d99a",Vector3(s*(w*.5-.009),.0,.007),Vector3(.004,h-.015,.002))
        _add(_orb,"be8e46",Vector3(s*(w*.5-.019),.0,.006),Vector3(.011,.011,.007))

func lettering(face: Font,hatch: bool) -> void:
    var line:=Label3D.new()
    line.text="Bin da!\nProbier mal." if hatch else "Kostprobe aufs Haus"
    line.font=face
    line.font_size=64
    line.pixel_size=.000635 if hatch else .000897
    line.line_spacing=0.
    line.outline_size=0
    line.modulate=Color("ffedc3")
    line.position.z=.009
    line.double_sided=false
    line.cast_shadow=SHADOW_CASTING_SETTING_OFF
    line.layers=layers
    line.visibility_range_end=15.
    line.visibility_range_end_margin=1.
    add_child(line)
