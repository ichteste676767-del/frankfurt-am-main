extends "res://play/marktleute_tracht.gd"
## The street uniforms use the same skinning as the indoor apron, with
## profiles fitted to these particular scans by strassenmarkt_schnitt.gd.
func _apron(grill: bool) -> void:
    var accent:="ffdb92" if grill else "dfe68b"
    var border:="7a2324" if grill else "154039"
    _cloth="bc3429" if grill else "226552"
    _profile=PackedFloat32Array([160,157,150,146,151,150,149,146,146,154,157,156,147,128,100,86] if grill else [149,144,139,134,143,166,165,167,170,174,175,175,159,124,94,58])
    _yoke=1.427 if grill else 1.411
    for i in 14:
        var a:=.466+i*.019
        var b:=a+.019
        var wa:=lerpf(.196,.111,smoothstep(.57,.71,a))
        var wb:=lerpf(.196,.111,smoothstep(.57,.71,b))
        for j in 18:
            var u:=(j-9.)/9.
            var v:=(j-8.)/9.
            var ink:=_cloth
            if j in [0,17] or i==0: ink=border
            elif i==13: ink=accent
            elif i<5 and j>=4 and j<=13:
                ink="a12a23" if grill else "20544a"
                if i==4: ink=accent
            elif grill and (j%2==0 or i%2==0):
                ink="c44235" if (j+i)%2 else "ce5241"
            _panel(_front(u*wa,a),_front(v*wa,a),_front(v*wb,b),_front(u*wb,b),ink)
    for s: float in [-1.,1.]:
        _tie(s,border)
        _part("disc",_front(.086*s,.716,.006),Vector3(.017,.004,.017),Basis(Vector3.RIGHT,PI*.5),GOLD,_spine)
        _part("disc",_front(.086*s,.716,.009),Vector3(.007,.003,.007),Basis(Vector3.RIGHT,PI*.5),border,_spine)
    # The embroidered roundels echo the sign above / beside each booth.
    _patch(Vector2(.0,.665),Vector2(.065,.065),border,.005)
    _patch(Vector2(.0,.665),Vector2(.060,.060),accent,.008)
    if grill:
        _patch(Vector2(.0,.665),Vector2(.052,.052),_cloth,.011)
        for i in 3:
            _patch(Vector2(.023*(i-1),.665),Vector2(.007,.037 if i==1 else .029),CREAM,.015)
    else:
        _patch(Vector2(-.013,.661),Vector2(.029,.031),"9a3020",.011)
        _patch(Vector2(.012,.661),Vector2(.028,.03),"c84523",.014)
        _patch(Vector2(-.011,.68),Vector2(.019,.007),border,.017)

func _tie(side: float,ink: String) -> void:
    # Follow the shirt over the collar, angling in toward the nape.
    var a:=_front(side*.086-.015,.718,.006)
    var b:=_front(side*.086+.015,.718,.006)
    for k in 10:
        var w:=float(k+1)*.1
        var mid:=side*(.086-.014*w)
        var v:=.718+w*.093
        var c:=_front(mid-.015,v,.006+.017*w)
        var d:=_front(mid+.015,v,.006+.017*w)
        _panel(a,b,d,c,ink)
        a=c
        b=d
    for p: Vector2 in [Vector2(.065,_yoke-.016),Vector2(.028,_yoke-.003),Vector2(-.015,_yoke),Vector2(-.059,_yoke-.012),Vector2(-.113,_yoke-.064)]:
        var c:=Vector3(.072*side-.015,p.y,p.x)
        var d:=Vector3(.072*side+.015,p.y,p.x)
        _panel(a,b,d,c,ink,_spine)
        a=c
        b=d
