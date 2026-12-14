extends RefCounted
## A small hand-drawn cutaway, in Selin's stage-flat idiom. No bodies in
## the private interlude. The three dimmer choices colour the city outside.
const SKY:=[Color("ac504c"),Color("51668b"),Color("7d385d")]
const DUSK:=Color("1c152f")
const GLASS:=Color("edbea0")
const ROOM:=Color("180f21")
const SHUT:=Color("100c19")
const BRASS:=Color("c48369")
const LIGHT:=Color("ffe1ad")
const CITY:=[
    [0,128,305],[128,99,211],[229,48,318],[280,98,390],[378,82,371],
    [453,117,302],[571,44,378],[616,157,279],[774,63,381],[838,43,346],
    [1044,71,344],[1111,128,243],[1220,117,315],[1333,143,284]
]

static func _box(d,x: float,y: float,w: float,h: float,col: Color) -> void:
    d.draw_rect(Rect2(x,y,w,h),col)

static func _shape(d,points: PackedVector2Array,c: Color) -> void:
    d.draw_colored_polygon(points,c)

static func _bulb(d,p: Vector2,r: float,c: Color) -> void:
    d.draw_circle(p,r*3.6,Color(c,.07),true,-1.,true)
    d.draw_circle(p,r*1.78,Color(c,.14),true,-1.,true)
    d.draw_circle(p,r,c,true,-1.,true)

static func _office(d,x: float,y: float,w: float,c: Color,seed_value: int) -> void:
    _box(d,x,y,w,520.-y,c)
    _box(d,x,y,w*.18,520.-y,c.darkened(.16))
    for k in int((520.-y)/18.):
        if (k+seed_value)%4==2: continue
        var span:=w*(.18+fposmod(k*.211+seed_value*.56,.49))
        var start:=x+(w-span)*(.22+.63*fposmod(k*.7314,.98))
        _box(d,start,y+11.+18.*k,span,2.7,Color(GLASS,.14+.24*fposmod(k*.4,.88)))

static func _cup(d,x: float,y: float,r: float,c: Color,t: float,side: float) -> void:
    var start:=Vector2(x+side*(r-5.),y+r*.78)
    d.draw_arc(start,r*.56,-PI*.65,PI*1.35,36,c,11.,true)
    _shape(d,PackedVector2Array([Vector2(x-r,y),Vector2(x+r,y),Vector2(x+.8*r,y+1.6*r),Vector2(x-.8*r,y+1.6*r)]),c)
    _shape(d,PackedVector2Array([Vector2(x-r,y),Vector2(x-.42*r,y),Vector2(x-.28*r,y+1.6*r),Vector2(x-.8*r,y+1.6*r)]),c.lightened(.11))
    _box(d,x-r,y,r*2.,3.,BRASS)
    for k in 2:
        var p:=Vector2(x+(k-.5)*17.,y-7.)
        for i in 12:
            var u:=i/12.
            var q:=Vector2(x+(k-.5)*17.+sin(u*5.-t*1.4+k*.51)*u*11.,y-9.-u*63.)
            d.draw_line(p,q,Color(LIGHT,.18*(1.-u)),3.6,true)
            p=q

static func draw(d,light: int,t: float) -> void:
    var size: Vector2=d.size
    var scale:=maxf(size.x/1440.,size.y/900.)
    d.draw_set_transform((size-Vector2(1440.,900.)*scale)*.5,.0,Vector2.ONE*scale)
    var horizon: Color=SKY[light]
    for i in 64:
        _box(d,.0,i*8.,1440.,8.5,DUSK.lerp(horizon,float(i)/64.))
    var lamp:=Vector2(1068.,198.)
    for j in 8:
        d.draw_circle(lamp,178.-j*14.,Color(GLASS,.022))
    d.draw_circle(lamp,35.,Color("ffd8bc"),true,-1.,true)
    for i in CITY.size():
        var row: Array=CITY[i]
        _office(d,row[0],row[2],row[1],horizon.lerp(DUSK,.73+.2*fposmod(i*.414,.81)),i)
    # Main Tower, the wedge of the bank and a red aircraft warning light.
    _office(d,881.,195.,84.,Color("262039"),14)
    _box(d,887.,185.,72.,11.,DUSK)
    _box(d,921.,100.,5.,86.,DUSK)
    _bulb(d,Vector2(923.,99.),3.,Color("f45c64") if fposmod(t,2.6)<1.9 else Color("692b45"))
    _shape(d,PackedVector2Array([Vector2(475.,267.),Vector2(483.,162.),Vector2(537.,208.),Vector2(558.,305.),Vector2(475.,305.)]),DUSK)
    d.draw_line(Vector2(483.,164.),Vector2(536.,210.),BRASS,3.,true)
    _box(d,486.,211.,9.,92.,Color(BRASS,.43))
    _box(d,479.,309.,63.,14.,Color(BRASS,.49))
    for k in 10:
        var x:=157.*k-28.
        var y:=412.+69.*sin(4.1*k)
        _box(d,x,y,163.,520.-y,Color("22172a"))
        _box(d,x-4.,y-7.,167.,11.,ROOM)
        for j in 4:
            if (j+k)%3!=0:
                _box(d,x+14.+j*36.,y+17.,17.,31.,Color(BRASS,.49 if j==1 else .27))
    # A lit tram drifts behind the iron balcony.
    var tram:=fposmod(-t*82.+1260.,2290.)-710.
    for i in 4:
        var x:=tram+i*151.
        _box(d,x,438.,146.,55.,Color("42505d"))
        for j in 4:
            _box(d,x+9.+j*34.,444.,28.,21.,Color("e5a56f"))
        _box(d,x,471.,146.,5.,Color("79ada7"))
    _bulb(d,Vector2(tram+1.,471.),5.,LIGHT)
    _bulb(d,Vector2(tram+599.,467.),3.,Color("ee4259"))
    _box(d,.0,397.,1440.,12.,ROOM)
    for i in 23:
        _box(d,10.+i*65.,409.,8.,110.,ROOM)
    # Window sash and Venetian blinds cast across the room.
    for i in 5:
        _box(d,.0,i*23.,1440.,16.,SHUT)
        _box(d,.0,i*23.+15.,1440.,1.4,BRASS)
    for x in [133.,394.,763.,1284.]:
        _box(d,x,.0,25.,531.,SHUT)
        _box(d,x+25.,.0,2.,531.,Color(BRASS,.45))
    for k in [1.,-1.]:
        for j in 7:
            var x:=float(j)*29. if k>0. else 1440.-j*29.
            _shape(d,PackedVector2Array([Vector2(x,.0),Vector2(x+52.*k,.0),Vector2(x-37.*k,508.),Vector2(x-121.*k,508.)]),Color("270f25") if j%2==0 else Color("47132d"))
    _box(d,.0,502.,1440.,398.,ROOM)
    _box(d,.0,505.,1440.,5.,BRASS)
    _box(d,.0,513.,1440.,31.,Color("4d2a35"))
    _box(d,.0,545.,1440.,355.,SHUT)
    _cup(d,636.,451.,37.,Color("633047"),t,-1.)
    _cup(d,717.,443.,41.,Color("533248"),t+1.4,1.)
    _box(d,784.,499.,107.,5.,GLASS)
    _box(d,818.,496.,44.,3.,Color("e75076"))
    # Thin cord and warm glass pendant.
    _box(d,282.,.0,4.,162.,SHUT)
    _box(d,270.,150.,28.,42.,ROOM)
    _bulb(d,Vector2(284.,215.),35.,LIGHT)
    for u in 15:
        d.draw_circle(Vector2(284.,215.),67.+u*8.,Color(LIGHT,.012))
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
