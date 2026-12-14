extends "res://play/marktleute_tracht.gd"
## Fitted in the source actors' neutral frames. The brass rail badge, apron
## and lanyard deform with the torso, including when leaning over the counter.
func _apron(grill: bool) -> void:
    if grill:
        _profile=PackedFloat32Array([221,215,212,211,213,218,216,215,205,187,172,153,140,110,93,76])
        _yoke=1.48
    else:
        _profile=PackedFloat32Array([153,154,144,141,148,150,146,137,135,138,159,148,143,128,112,101])
        _yoke=1.394
    _cloth="224758" if grill else "9c3520"
    var seam:="60999d" if grill else "ffcf8a"
    var width:=.222 if grill else .18
    for i in 17:
        var a:=.403+i*.021
        var b:=a+.021
        var low:=width*lerpf(1.,.55,smoothstep(.596,.701,a))
        var high:=width*lerpf(1.,.55,smoothstep(.596,.701,b))
        for j in 18:
            var x:=(j-9.)/9.
            var y:=x+1./9.
            var ink:=_cloth
            if i in [1,15] or j in [0,17]: ink=seam
            elif grill and j%2==1: ink="325464"
            if i in [6,7] and j in range(3,15): ink="233635" if grill else "74261c"
            _panel(_front(x*low,a),_front(y*low,a),_front(y*high,b),_front(x*high,b),ink)
    for s: float in [-1.,1.]:
        _strap(.093*s,.033,.798,.752,_cloth)
        _part("disc",_front(.093*s,.744,.005),Vector3(.019,.003,.019),Basis(Vector3.RIGHT,PI*.5),GOLD,_spine)
    _patch(Vector2(.0,.68),Vector2(.065,.065),GOLD,.006)
    _patch(Vector2(.0,.68),Vector2(.06,.06),CREAM,.008)
    if grill:
        _patch(Vector2(.0,.676),Vector2(.033,.035),_cloth,.01)
        _rectangle(-.016,.016,.683,.699,.012,_cloth)
        _rectangle(-.024,.024,.698,.702,.012,_cloth)
        _patch(Vector2(.031,.684),Vector2(.017,.017),_cloth,.012)
        _patch(Vector2(.033,.684),Vector2(.011,.011),CREAM,.014)
    else:
        for i in 6:
            var a:=i*PI/3.
            _patch(Vector2(.029*sin(a),.68+.029*cos(a)/_height),Vector2(.014,.014),_cloth,.011)

func _pin(_role: String) -> void:
    var origin:=Vector3(.103,1.27,.149)
    var tilt:=Basis(Vector3.UP,.27)*Basis(Vector3.RIGHT,-.09)
    _part("box",origin,Vector3(.106,.055,.006),tilt,"182c48",_spine)
    _part("box",origin+tilt.z*.004,Vector3(.098,.047,.005),tilt,"faf2da",_spine)
    _part("box",origin+tilt*Vector3(-.03,0,.008),Vector3(.026,.035,.002),tilt,"c72720",_spine)
    for i in 3:
        _part("box",origin+tilt*Vector3(.013,.01-i*.009,.008),Vector3(.043-i*.004,.004,.002),tilt,"133056",_spine)
    for side: float in [-1.,1.]:
        var a:=Vector3(.071*side,1.39,.02)
        var b:=Vector3(.035*side,1.353,.117)
        var c:=Vector3(.025*side,1.362,.095)
        _panel(a,b,c,a+Vector3(.011*side,.026,0),"ab1927",_spine)
        _panel(b,Vector3(-.013,1.278,.16),Vector3(.022,1.279,.16),c,"bc192a",_spine)
    _part("box",Vector3(.0,1.342,.126),Vector3(.046,.025,.025),Basis(Vector3.BACK,.2),"fa4b38",_spine)
