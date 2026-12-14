extends RefCounted
## Each person has somewhere to be. Walk through a portal, look up a
## connection, wait for a friend, pick up a coffee or go out on the square.
## All points are local to the station. No teleport or hidden spawn seam.
const Guest=preload("res://hbf/pendler/gast.gd")
const BAY:=9.07
const WEST:=Vector2(-94.,.55)
const CITY:=Vector2(12.,.0)
const BOARD:=Vector2(-56.,.05)
const CAST=[
    ["studentin","Tessa","roll","bb4245","walk",1.24],
    ["banker","Jens","business","955235","confident",1.31],
    ["rentner","Otto","","ffffff","oldwalk",.84],
    ["tuch","Dilek","coffee","7e3252","walk",1.08],
    ["hoodie","Flo","bag","de983c","quickwalk",1.44],
    ["leder","Miro","","ffffff","g_pockets",1.15],
    ["buero","Yvonne","roll","315475","quickwalk",1.47],
    ["brille","Georg","","ffffff","phonewalk",1.29],
    ["fan","Leon","guitar","434653","walk",1.22],
    ["gruen","Liv","","ffffff","textwalk",1.11],
    ["student","Timo","bag","336568","quickwalk",1.59],
    ["pulli","Hanna","roll","d17b2d","walk",1.16],
    ["jogger","Elli","","ffffff","quickwalk",1.54],
    ["tourist","Rolf","roll","488183","walk",1.09],
    ["bau","Cem","coffee","8a341f","confident",1.17],
    ["oma","Hanne","","ffffff","oldwalk",.93]
]

static func person(owner: Node,id: String,first: String,at: Vector2,pace: float,prop:="",tint:="ffffff",kind:="walk",role:="weg") -> Guest:
    var g:=Guest.new()
    owner.add_child(g)
    g.introduce(owner.people.size()+1,id,first,at,pace,prop,tint,kind,role)
    owner.people.append(g)
    if role!="weg":
        owner.cast[role]=g
    return g

static func pair(a: Guest,b: Guest) -> void:
    a.partner=b
    b.partner=a
    b.follows=true

static func _through(p: Guest,z: float,going_in: bool,offset: float) -> void:
    var sign_x:=-1. if going_in else 1.
    var side:=z+offset
    p.stop(-sign_x*3.,side)
    p.stop(sign_x*2.83,side)

static func _commuters(host: Node) -> void:
    # Loop across the forecourt between two different entrance bays. Some
    # change aisle at a cross-passage. The outer bays serve the shop side.
    var pairs:=[[0,1],[0,-1],[-1,0],[1,0],[-1,1],[1,-1],[0,1],[0,-1]]
    for i in 23:
        var c: Array=CAST[(i*5)%CAST.size()]
        var p:=person(host,c[0],c[1] if i<16 else ["Maja","Ali","Bernd","Ines","Sonja","Manu","Lutz"][i-16],
            Vector2.ZERO,c[5]*(1.+.054*sin(i*2.43)),c[2],c[3],c[4])
        var route: Array=pairs[i%pairs.size()]
        var a: float=route[0]*BAY
        var b: float=route[1]*BAY
        var lane:=.36+.116*sin(i*2.53)
        var x:=5.8+fposmod(i*2.79,6.12)
        var near:=a-lane if a!=.0 else -1.32-.97*sin(i*1.49)
        var far:=b+lane if b!=.0 else 1.48+1.12*cos(i*1.61)
        var west:=-60.6-fposmod(i*3.93,9.3)
        p.stop(x,b+lane)
        p.stop(x+.54,a-lane,4.+fposmod(i*1.95,9.) if i%4==0 else .0,"call" if c[2]=="" else "wait",CITY)
        _through(p,a,true,-lane)
        p.stop(-8.2,near)
        p.stop(-18.,near,6.7 if a!=.0 and i%3==0 else .0,"order",Vector2(-18.,signf(a)*13.2))
        p.stop(-26.1,near)
        if i%5==1:
            p.stop(-26.8,far,5.73,"lookup",BOARD)
            p.stop(-36.1,far)
            p.stop(-45.8,far)
            p.stop(-46.4,near)
        elif i%5==3 and a==.0:
            p.stop(-34.,near,7.82,"text",BOARD)
        p.stop(-53.7,near)
        p.stop(west,near,5.08+i%6 if i%3!=1 else .0,"cup" if c[2]=="coffee" else "lookup",Vector2(-74.,-1.6))
        p.stop(west-.69,far,6.32 if i%4==1 else .0,"wait",WEST)
        p.stop(-54.1,far)
        p.stop(-36.3,far,5.27 if b!=.0 and i%3==2 else .0,"order",Vector2(-36.,signf(b)*13.32))
        p.stop(-12.2,far)
        p.stop(-6.48,far)
        _through(p,b,false,lane)
        # Distribute walkers by distance rather than by equal stop number.
        var total:=.0
        for j in p.stops.size():
            total+=p.stops[j].at.distance_to(p.stops[j-1].at)
        var at:=total*fposmod(.132+i*.61803398875,1.)
        for j in p.stops.size():
            var previous:=p.stops[j-1].at
            var length:=p.stops[j].at.distance_to(previous)
            if at<length:
                p.pos=previous.move_toward(p.stops[j].at,at)
                p.start(j)
                break
            at-=length

static func _platforms(host: Node) -> void:
    for i in 14:
        var c: Array=CAST[(i*7+6)%CAST.size()]
        var middle:=i%3!=2
        var side:=.0 if middle else 10.91 if i%2==0 else -14.65
        var at:=-76.-i*4.77
        var p:=person(host,c[0],["Nina","Theo","Robert","Jasmin","Dirk","Vera","Stella","Frank","Mehmet","Ira","Antje","Phil","Eren","Anja"][i],
            Vector2(at,side+(.53 if i%2==0 else -.78)),c[5],c[2],c[3],c[4])
        var target:=-112.-fposmod(i*15.3,111.)
        if i%4==0: target=-92.-i*2.9
        p.platform=true
        var out:=side+(.57 if middle else .45)
        var back:=side-(.89 if middle else .53)
        p.stop(-72.,back)
        p.stop(target,back,4.7,"lookup",Vector2(target-3.,side-2.67))
        p.stop(target+.19,out,9.7+i%4,"cup" if c[2]=="coffee" else "platform",Vector2(target+3.1,side+3.94))
        p.stop(-72.,out)
        p.stop(-69.+i%5,out)
        p.stop(-67.+i%4,signf(side)*5.7 if not middle else 4.12+i*.48,7.4,"wait",BOARD)
        p.stop(-62.1,back,4.5,"lookup",WEST)
        p.start(1 if i%2 or at>target else 3)
    # Pairs use the actual shared back-to-back benches. Seat anchoring is
    # relative to the hip so the soles can retain their individual lengths.
    for i in 6:
        var c: Array=CAST[(i*5+12)%CAST.size()]
        var x: float=[-89.631,-89.631,-114.373,-135.281,-93.481,-91.511][i]
        var z: float=[-3.18,-3.18,-3.18,-3.18,13.08,-16.67][i]
        var sign_z:=-1. if i in [3,4] else 1.
        var p:=person(host,c[0],["Anni","Rainer","Anna","Chris","Evi","Lars"][i],Vector2.ZERO,1.05,"coffee" if i==1 else "","963823")
        p.seat=true
        p.stop(x+(.754 if i%2 else -.744),z+.37*sign_z,INF,"seat",Vector2(x,z+3.28*sign_z))
        p.start(0,true)
        p.rotation.y=.0 if sign_z>.0 else PI
        p.facing=Vector2(.0,sign_z)
        if i==1:
            pair(host.people[-2],p)

static func _reunion(host: Node) -> void:
    var a:=person(host,"buero","Mara",Vector2(-82.36,1.03),1.25,"flower","ffffff","walk","mara")
    var b:=person(host,"studentin","Jule",Vector2(-112.1,.35),1.31,"bag","994640","walk","jule")
    var passenger:=person(host,"banker","Arne",Vector2(-98.6,1.06),1.42,"business","744124","quickwalk","arne")
    pair(a,b)
    # The return journey to the platform goes via separate entrances.
    # A new train ride can restart this scene from anywhere on that loop.
    for p: Guest in [a,b]:
        var leader:=p==a
        var side:=1. if leader else -1.
        p.stop(-82.36 if leader else -83.77,1.03 if leader else .91,38.,"flowers" if leader else "meet",Vector2(-92. if leader else -82.,2.8))
        p.stop(-77.,.09+side*.54)
        p.stop(-70.1,1.31+side*.51)
        p.stop(-60.62,1.88+side*.49,9.4,"chat",BOARD)
        p.stop(-47.,1.62+side*.56)
        p.stop(-28.,1.24+side*.56)
        p.stop(-11.48,1.+side*.55)
        p.stop(-8.1,1.34+side*.62,6.2,"chat",CITY)
        _through(p,.0,false,side*.54)
        p.stop(7.,side*1.41,12.42,"wait",CITY)
        p.stop(9.8,side*BAY)
        _through(p,side*BAY,true,-.28)
        p.stop(-36.1,side*BAY,7.82,"order",Vector2(-36.,side*12.82))
        p.stop(-58.,side*BAY)
        p.stop(-67.,side*BAY)
        p.stop(-68.,side*.81)
        p.stop(-75.,side*.77)
        if not leader:
            p.stop(-108.72,-.83,8.35,"lookup",Vector2(-109.,-3.1))
        p.start(0,leader)
    passenger.stop(-94.1,.53)
    passenger.stop(-71.,.71)
    passenger.stop(-64.1,7.5)
    passenger.stop(-58.1,9.37)
    passenger.stop(-18.,9.37,8.14,"order",Vector2(-18.,13.4))
    _through(passenger,BAY,false,.36)
    passenger.stop(8.7,9.27)
    passenger.stop(11.25,-.53,7.2,"call",CITY)
    _through(passenger,.0,true,-.48)
    passenger.stop(-23.73,-1.62)
    passenger.stop(-70.,-.74)
    passenger.stop(-97.4,-.92,12.97,"wait",Vector2(-105.,.92))
    passenger.start()

static func _friends(host: Node) -> void:
    var a:=person(host,"rentner","Erwin",Vector2.ZERO,.876,"map","ffffff","oldwalk","erwin")
    var b:=person(host,"oma","Ruth",Vector2.ZERO,.918,"","ffffff","oldwalk","ruth")
    pair(a,b)
    for p: Guest in [a,b]:
        var s:=-1. if p==a else 1.
        p.stop(-25.78+s*.79,-3.98,14.2,"map" if p==a else "chat",Vector2(-23.,-2.62))
        p.stop(-26.56+s*.52,-1.48+s*.48)
        p.stop(-44.1,-1.26+s*.47)
        p.stop(-48.4,-1.78+s*.56,8.8,"lookup",BOARD)
        p.stop(-61.8,-1.88+s*.6)
        p.stop(-63.2,-6.06+s*.66,17.4,"map" if p==a else "chat",WEST)
        p.stop(-61.1,-2.61+s*.66)
        p.stop(-53.1,-1.76+s*.51)
        p.stop(-27.1,-1.84+s*.56)
        p.companion=true
        p.start(0,true)
    var c:=person(host,"student","Amir",Vector2(5.72,.44),1.36,"guitar","523533","quickwalk","amir")
    var d:=person(host,"gruen","Mai",Vector2(-29.,1.44),1.28,"","ffffff","walk","mai")
    pair(c,d)
    for p: Guest in [c,d]:
        var s:=-1. if p==c else 1.
        p.stop(-9.24-s*.69,3.98,14.7,"hello",Vector2(-7.3,2.4))
        p.stop(-10.2,1.93+s*.54)
        p.stop(-31.71,1.16+s*.49)
        p.stop(-46.3,1.52+s*.55,6.7,"chat",BOARD)
        p.stop(-61.7,1.61+s*.56)
        p.stop(-67.62,4.26+s*.71,12.1,"chat",WEST)
        p.stop(-62.,1.27+s*.52)
        p.stop(-46.3,1.54+s*.67)
        p.stop(-45.59,BAY*s)
        p.stop(-18.,BAY*s,7.8,"order",Vector2(-18.,s*13.8))
        if p==c:
            _through(p,-BAY,false,.34)
            p.stop(7.4,-8.77)
            p.stop(7.36,-.43,8.7,"wait",CITY)
            _through(p,.0,true,-.4)
            p.stop(-8.2,1.7)
            p.start(p.stops.size()-3)
        else:
            p.stop(-8.43,BAY)
            p.start(0)
    var cam:=person(host,"hoodie","Kim",Vector2(-79.42,-.95),1.19,"","ffffff","walk","kim")
    cam.stop(-79.42,-.95,11.38,"photo",Vector2(-84.12,3.06))
    cam.stop(-74.,-.81)
    cam.stop(-69.2,4.82,13.31,"photo",Vector2(-77.91,3.69))
    cam.stop(-61.4,6.41)
    cam.stop(-60.61,-6.52,10.93,"photo",Vector2(-72.3,1.63))
    cam.stop(-68.64,-2.72)
    cam.stop(-71.09,-.81)
    cam.start(0,true)
    var coffee:=person(host,"brille","Luis",Vector2.ZERO,1.08,"coffee","8c2834","confident","luis")
    coffee.stop(-17.54,-8.97,4.16,"order",Vector2(-18.,-12.5))
    coffee.stop(-26.7,-9.21)
    coffee.stop(-27.62,-2.4,8.42,"cup",BOARD)
    coffee.stop(-46.,-1.81)
    coffee.stop(-45.58,-7.91,9.21,"cup",Vector2(-42.,-12.41))
    coffee.stop(-45.44,-9.1)
    coffee.start(0,true)

static func build(host: Node) -> void:
    _reunion(host)
    _friends(host)
    _commuters(host)
    _platforms(host)
    _ensemble(host)
    for guest: Guest in host.people:
        _counter_stops(guest)

static func _ensemble(host: Node) -> void:
    # Each bench has three bays separated by steel armrests. Keep the
    # paper and scarf placed by the hall's artist on the other cushions.
    var seats:=[[ -18.,-1.,-1.21,"student","Anton","coffee"],[-18.,-1.,.0,"pulli","Feli",""],
        [-18.,1.,.0,"tourist","Rudi",""],[-36.,-1.,.0,"gruen","Edda","coffee"],
        [-36.,1.,-1.21,"leder","Jan",""],[-36.,1.,1.21,"tuch","Dara","coffee"]]
    for i in seats.size():
        var row: Array=seats[i]
        var x: float=row[0]+row[2]
        var z: float=row[1]*6.12
        var passenger:=person(host,row[3],row[4],Vector2.ZERO,1.05,row[5],"8f5427" if i%2 else "3b685d")
        passenger.seat=true
        passenger.stop(x,z,INF,"seat",Vector2(x,.0))
        passenger.start(0,true)
        if i==1:
            pair(host.people[-2],passenger)
    # A friend lines up two visitors against the head of the train. Then
    # they crowd around the phone, reshoot under the clock and trade places.
    var photographer:=person(host,"brille","Sven",Vector2.ZERO,1.24,"","ffffff","walk","sven")
    var waving:=person(host,"jogger","Saskia",Vector2.ZERO,1.22,"bag","247476","walk","saskia")
    var smiling:=person(host,"fan","Yusuf",Vector2.ZERO,1.27,"","ffffff","confident","yusuf")
    for p: Guest in [photographer,waving,smiling]:
        var i:=0 if p==photographer else 1 if p==waving else 2
        var u:=.52 if i==1 else -.52
        p.stop(-67.2 if i==0 else -71.6,4.27 if i==0 else 4.12+u,10.6,"group",Vector2(-71.6 if i==0 else -67.2,4.2))
        p.stop(-68.62 if i==0 else -69.27,4.31 if i==0 else 4.31+u,6.9,"proof",Vector2(-69.1,4.27))
        p.stop(-66.2+1.06*i,.0)
        p.stop(-63.41 if i==1 else -67.76,-8.01 if i==1 else -8.1+(.54 if i==0 else -.54),10.6,"group",Vector2(-67.76 if i==1 else -63.41,-8.1))
        p.stop(-64.54 if i==1 else -65.49,-8.11 if i==1 else -8.1+(.57 if i==0 else -.57),8.5,"proof",Vector2(-65.13,-8.1))
        p.stop(-63.1+i*.7,-2.61+i*.54)
        p.stop(-60.13,3.98+1.16*i,11.38,"lookup",Vector2(-73.73,3.14))
        p.start(0,true)
    # Travellers studying the board leave at different moments and split
    # across the outer doors. Only the late runner breaks into a jog.
    for i in 4:
        var c: Array=CAST[[6,4,0,9][i]]
        var p:=person(host,c[0],["Petra","Erik","Alba","Mina"][i],Vector2.ZERO,c[5],c[2],
            ["a4844b","794038","39677a","ffffff"][i],c[4],"eilig" if i==1 else "weg")
        var s:=-1. if i%2 else 1.
        var z:=s*(2.42 if i<2 else 1.65)
        p.stop(-18.03-i*1.41,z,6.82+i*4.81,"lookup",Vector2(-32.,.0))
        p.stop(-40.,z)
        p.stop(-46.53,z,4.65 if i==2 else .0,"text",BOARD)
        p.stop(-55.,z)
        p.stop(-59.17-i,z)
        p.stop(-64.52-i,s*8.,8.26+i,"wait",WEST)
        p.stop(-58.,s*BAY)
        p.stop(-45.12,s*BAY)
        p.stop(-26.84,s*BAY)
        p.stop(-8.63-i*.4,s*BAY)
        p.stop(-8.65,z)
        p.start(0,true)

static func guide_couple(erwin: Guest,ruth: Guest) -> void:
    # Keep both visitors on the same side of each obstacle. Arrival, a
    # shared look at the train and a thank-you are a consequence of E.
    for p: Guest in [erwin,ruth]:
        if p.leg>5:
            continue
        var s:=-1. if p==erwin else 1.
        var extra: Array[Guest.Stop]=[]
        extra.append(Guest.Stop.new(-66.46,-2.02+s*.54,.0,"",WEST))
        extra.append(Guest.Stop.new(-70.82,-.63+s*.52,.0,"",WEST))
        extra.append(Guest.Stop.new(-77.23,-.52+s*.55,9.82,"thanks",Vector2(-81.,3.55)))
        extra.append(Guest.Stop.new(-71.14,-.38+s*.53,.0,"",CITY))
        for i in extra.size():
            p.stops.insert(6+i,extra[i])
        if p.leg==0:
            p.stops[3].time=.0
            p.stops[5].time=1.44

static func _counter_stops(p: Guest) -> void:
    # Step out of the passing lane to order. The middle of each counter
    # stays available for player interaction, with a customer on one wing.
    for i in range(p.stops.size()-1,-1,-1):
        var order:=p.stops[i]
        if order.action!="order" or order.time<=.0 or absf(order.at.y)<8.:
            continue
        var side:=signf(order.at.y)
        var x:=(-36. if order.at.x< -27. else -18.)+(1.51 if p.uid%2 else -1.51)
        var in_lane:=side*9.37
        order.at=Vector2(x,side*10.91)
        order.look=Vector2(x,side*13.12)
        p.stops.insert(i+1,Guest.Stop.new(x,in_lane,.0,"",Vector2.INF))
        p.stops.insert(i,Guest.Stop.new(x,in_lane,.0,"",Vector2.INF))
        if p.leg>i:
            p.leg+=2
        elif p.leg==i:
            if p.stay>.0:
                p.start(i+1,true)
            else:
                p.start(i)
