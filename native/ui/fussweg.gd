extends RefCounted

## Walking directions share the map, never the wheel, timetable or player.
## Keep the user's actual pin intact even where a shop's spawn point, its
## walkable door and the final interaction are several metres apart.
const Network=preload("res://ui/fussnetz.gd")
const Station=preload("res://hbf/lage.gd")
const Arcade=preload("res://kaiser/kaiser.gd")
const Pub=preload("res://kneipe/kneipe.gd")
const Club=preload("res://club/club.gd")
const Lobby=preload("res://pforte/schnitt.gd")
static var RECORD:=Arcade.ORIGIN+Basis(Vector3.UP,Arcade.ROTATION)*Vector3(3.4,Arcade.FLOOR,-67.)
static var LIFT:=Lobby.ORIGIN+Basis(Vector3.UP,Lobby.YAW)*Vector3(0.,0.,9.35)
const LOCAL:=[
    [Vector2(-773.,106.),12.,"An der Uhr"],
    [Vector2(-695.58,-48.842),9.,"Nordportal"],
    [Vector2(-641.6,36.),10.,"Südportal"],
    [Vector2(-674.63,-57.77),12.,"Am Gleis 13"],
    [Vector2(-529.60,-160.64),11.,"Am Rouge"],
    [Vector2(434.,-209.),15.,"Am Brunnen"],
    [Vector2(452.,-175.),23.,"Nikolaikirche"],
    [Vector2(340.,-298.),42.,"Paulskirche"],
    [Vector2(453.5,-243.5),12.,"An der Backstube"],
    [Vector2(417.,-37.),18.,"Am Eisernen Steg"],
    [Vector2(494.,-53.),13.,"Am Anleger"],
    [Vector2(196.,-555.),27.,"An der Hauptwache"],
    [Vector2(266.,-619.),14.,"Am Mainkauf"],
    [Vector2(-286.,-427.),13.,"Am Main Tower"],
]
# Cross streets that are genuinely useful as intermediate bearings on a
# long straight. Use only a few widely spaced, identifiable places.
const SIGHTS:=[
    [Vector2(-833.,31.),14.,"Taunusstraße"],
    [Vector2(-738.,-22.),13.,"Moselstraße"],
    [Vector2(-632.,-83.),13.,"Elbestraße"],
    [Vector2(-541.,-136.),11.,"Weserstraße"],
    [Vector2(-373.,-230.),13.,"Taunusanlage"],
    [Vector2(-140.,-67.),24.,"Willy-Brandt-Pl."],
    [Vector2(-71.,-68.),14.,"Neue Mainzer Str."],
    [Vector2(70.,-441.),25.,"Roßmarkt"],
    [Vector2(207.,-548.),32.,"Hauptwache"],
    [Vector2(334.,-623.),47.,"Zeil"],
    [Vector2(389.,-461.),27.,"Liebfrauenberg"],
    [Vector2(403.,-354.),17.,"Berliner Straße"],
    [Vector2(437.,-229.),32.,"Römerberg"],
    [Vector2(562.,-255.),14.,"Hühnermarkt"],
    [Vector2(634.,-214.),18.,"Weckmarkt"],
    [Vector2(421.,-44.),17.,"Eiserner Steg"],
    [Vector2(493.,-66.),19.,"Anleger"],
    [Vector2(665.,-112.),13.,"Mainkai"],
    [Vector2(460.,135.),16.,"Schaumainkai"]
]
var net:=Network.new()
var line:=PackedVector2Array()
var metres:=.0
var cue:=""
var cue_metres:=.0
var arrived:=false
var _path:=PackedVector2Array()
var _street:=PackedInt32Array()
var _tail:=PackedFloat32Array()
var _step:=1
var _cue_step:=-1
var _target:=Vector2.INF
var _last:=Vector2.INF
var _snap:=Vector2.INF
var _radius:=1.6
var _end:=""
var _local:=false
var _invite:=-1

static func flat(p:Vector3) -> Vector2:
    return Vector2(p.x,p.z)

func reset() -> void:
    _last=Vector2.INF
    _target=Vector2.INF
    _snap=Vector2.INF
    _invite=-1
    _local=false
    arrived=false
    line.clear()
    _path.clear()
    metres=.0
    cue=""
    cue_metres=.0

func _destination(nav,invitation:int) -> void:
    _invite=invitation
    _target=flat(nav.mark)
    _radius=1.65
    _end="Wegpunkt"
    var id:int=-1 if nav.custom_pin else nav.nearest(nav.mark,.1)
    if nav.mark.y< -1.:
        _target=Vector2.INF
    elif id==11 or id==nav.home_index or _target.distance_squared_to(Vector2(-286.257,-427.179))<.04:
        _target=flat(LIFT)
        _radius=.62
        _end="Zum Aufzug"
    elif nav.mark.y>10.:
        _target=Vector2.INF
    elif nav.custom_pin and nav.title.begins_with("Nebenan · "):
        _radius=.46
        _end=nav.title.trim_prefix("Nebenan · ")
    elif id==9:
        _target=flat(Club.DOOR.lerp(Club.OUTSIDE,.32))
        _radius=.63
        _end="Zum Eingang"
    elif id==nav.pub_index:
        _target=flat(Pub.DOOR.lerp(Pub.OUTSIDE,-.47))
        _radius=.68
        _end="In die Kneipe"
    elif id==nav.arcade_index:
        _target=flat(Arcade.ORIGIN+Vector3(.0,.0,-3.1).rotated(Vector3.UP,Arcade.ROTATION))
        _radius=.92
        _end="In die Passage"
    elif id==7 or id==8:
        var front:=Vector2(453.53125,-243.53125) if id==7 else Vector2(265.257812,-621.523438)
        _target=front+_target.direction_to(front)*1.12
        _radius=.57
        _end="In die Backstube" if id==7 else "In den Laden"
    elif _target.distance_squared_to(flat(RECORD))<.04:
        _target=flat(RECORD-Vector3(.36,0.,0.).rotated(Vector3.UP,Arcade.ROTATION))
        _radius=.49
        _end="Plattenladen"
    elif id==10 and invitation==10:
        var look:=Vector2(sin(nav.heading(10)),cos(nav.heading(10)))
        _target+=look*6.37+look.orthogonal()*5.28
        _radius=.65
        _end="Zum Koffer"
    elif id==14 or id==5:
        _radius=.62
        _end="Am Geländer"
    elif id==nav.tram_index:
        _radius=.71
        _end="Zur Linie 16"
    elif id==nav.express_index:
        _radius=.83
        _end="Gleis 12"
    elif id==nav.bike_index or nav.title=="Stadtrad":
        _radius=.67
        _end="Zum Stadtrad"
    elif id==nav.taxi_index:
        _radius=.78
        _end="Wagen 69"
    elif id==nav.cruise_index:
        _radius=.77
        _end="Zum Anleger"
    elif id==12:
        _end="Vorplatz"
    elif id>=0:
        _end=nav.title.get_slice(" · ",0)
    _snap=net.approach(_target,1.52 if id>=0 else 2.25)
    if _snap.is_finite() and _snap.distance_squared_to(_target)>1.:
        _end="Am Wegpunkt"

func _plan(at:Vector2) -> void:
    line.clear()
    _path.clear()
    _street.clear()
    _step=1
    _cue_step=-1
    cue=""
    cue_metres=.0
    metres=.0
    var from:=net.approach(at,1.53)
    if not from.is_finite() or not _snap.is_finite():return
    _path.append(at)
    _street.append(-1)
    if from.distance_squared_to(at)>.48:
        _path.append(from)
        _street.append(-1)
    if from.distance_squared_to(_snap)>32.*32. or not net.clear(from,_snap):
        var route:=net.route(from,_snap)
        if route.is_empty():
            _path.clear()
            return
        for i in route:
            var point:=net.points[i]
            if point.distance_squared_to(_path[-1])<.09 or point.distance_squared_to(_snap)<.09:continue
            _path.append(point)
            _street.append(i)
    _path.append(_snap)
    _street.append(-1)
    _tail.resize(_path.size())
    _tail[-1]=.0
    for i in range(_path.size()-2,-1,-1):
        _tail[i]=_tail[i+1]+_path[i].distance_to(_path[i+1])

# A short look ahead at forks keeps us from walking backwards on reaching a
# turn. Stay with the known safe leg until we can actually see the next one.
func _advance(at:Vector2) -> bool:
    var to:=_path[_step]
    var anchor:=Geometry2D.get_closest_point_to_segment(at,_path[_step-1],to)
    var miss:=at.distance_squared_to(anchor)
    if miss>4.6*4.6:return false
    var distance:=at.distance_squared_to(to)
    if _step+1<_path.size() and distance<8.*8.:
        var next:=_path[_step+1]
        var after:=Geometry2D.get_closest_point_to_segment(at,to,next)
        if distance<.45*.45 or (distance<1.38*1.38 or at.distance_squared_to(after)<miss) and net.clear(at,next,1):
            _step+=1
            return true
    if miss>.68*.68 and not net.clear(at,at.move_toward(to,11.),1):
        return false
    return true

# Give street names at sustained turns, not at each individual lamp or
# bollard. Locals also point out close shopfronts and recognisable sights.
func _landmark(i:int) -> String:
    var p:=_path[i]
    var next:=_path[i+1]
    if p.x< -830. and p.y>100.:
        var station:=Station.local(Vector3(p.x,0.,p.y))
        if absf(station.z)<17. and absf(station.x)<6.:
            return "Ausgang Stadt" if next.x>p.x else "Empfangshalle"
        if absf(station.x+70.)<7. and absf(station.z)<20.:
            return "Querbahnsteig"
    if p.distance_squared_to(Vector2(-805.,97.))<8.*8.:
        if next.y<90.:return "Am Vorplatz"
        if absf(next.x-p.x)>5.:return "Gleise queren"
    if p.distance_squared_to(Vector2(-641.6,36.))<6.*6.:
        return "Kaiserpassage" if next.y<p.y else "Kaiserstraße"
    if p.distance_squared_to(Vector2(-695.58,-48.84))<6.*6.:
        return "Kaiserpassage" if next.y>p.y else "Taunusstraße"
    if p.x>824. and p.x<851. and (absf(p.y+107.)<7. or absf(p.y-126.)<7.):
        if absf(next.y)<absf(p.y):return "Alte Brücke"
    if _local and _tail[i]>14.:
        for item in LOCAL:
            if p.distance_squared_to(item[0])<item[1]*item[1]:
                return item[2]
    if _tail[i]>42.:
        for item in SIGHTS:
            if p.distance_squared_to(item[0])<item[1]*item[1]:
                return item[2]
    return ""

func corner() -> int:
    return _cue_step-_step+1

func local_tip() -> bool:
    return _local

func _next_cue() -> void:
    var previous:=cue
    _cue_step=_path.size()-1
    cue=_end
    for i in range(_step,_path.size()-1):
        var name_:String=_landmark(i)
        if name_==previous and name_!="":continue
        if name_!="":
            cue=name_
            _cue_step=i
            break
        if _tail[i]<6.:continue
        var a:=i-1
        var b:=i+1
        while a>0 and _tail[a]-_tail[i]<8.:a-=1
        while b<_path.size()-1 and _tail[i]-_tail[b]<8.:b+=1
        var before:=_path[i]-_path[a]
        var after:=_path[b]-_path[i]
        var angle:=before.angle_to(after)
        if absf(angle)<.69 or before.length_squared()<3. or after.length_squared()<3.:
            if _tail[_step-1]-_tail[i]>93. and _tail[i]>52.:
                var ahead:=net.street(_street[i])
                if ahead!="" and ahead!=previous and ahead.length()<18:
                    cue=ahead
                    _cue_step=i
                    break
            continue
        var street:=net.street(_street[b])
        if street.length()>12:street=street.replace("straße","str.")
        var side:="Rechts" if angle>0. else "Links"
        if absf(angle)>2.57:
            cue="Um die Ecke"
        elif street=="" or street.length()>10 or street==net.street(_street[a]):
            cue=side+" abbiegen"
        else:
            cue=side+" · "+street
        _cue_step=i
        break

func guide(nav,invitation:int,local_tip:bool) -> void:
    var at:=flat(nav.here)
    if invitation!=_invite:
        reset()
    if not _last.is_finite():
        _destination(nav,invitation)
    if local_tip!=_local:
        _local=local_tip
        cue=""
        _cue_step=-1
        _last=Vector2.INF
    if at.distance_squared_to(_last)<(.27*.27 if not _path.is_empty() else .92*.92):return
    _last=at
    if not _snap.is_finite():return
    if at.distance_squared_to(_snap)<_radius*_radius:
        arrived=true
        return
    if _path.is_empty() or not _advance(at):
        _plan(at)
        if _path.is_empty():return
    if _cue_step<_step:_next_cue()
    line=_path.slice(_step-1)
    line[0]=at
    metres=at.distance_to(_path[_step])+_tail[_step]
    cue_metres=maxf(.0,metres-_tail[_cue_step])
