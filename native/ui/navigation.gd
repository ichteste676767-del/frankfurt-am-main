extends RefCounted

# Spawn positions are checked with a full-height capsule at build time.
# An optional waypoint can also be dropped anywhere on the large plan.
const Club=preload("res://club/club.gd")
const Port=preload("res://river/osthafen.gd")
const Pub=preload("res://kneipe/kneipe.gd")
const Arcades=preload("res://kaiser/kaiser.gd")
const Station=preload("res://hbf/lage.gd")
const EXPRESS:=Station.FRAME*Station.DOOR
const Cycles=preload("res://rad/depots.gd")
const CENTRAL = [
    # Face the open walkway beside the lamp, bench and bin.
    ["Römerberg",446.5,-219.7,1.107,"Rathaus und Ostzeile"],
    ["Eiserner Steg",406.41,-34.13,.32,"Mainufer und Badestelle"],
    ["Hühnermarkt",561.,-263.,.54,"Neue Altstadt"],
    ["Zeil",402.,-629.,-1.7063,"Fußgängerzone und MyZeil"],
    ["Hauptwache",208.,-516.,2.34,"An der Hauptwache"],
    ["Alte Brücke",846.13,-21.6,-.21,"Blick über die Maininsel"],
    ["Sachsenhausen",459.4,140.4,-2.872,"Schaumainkai"],
    ["Backstube Kranz",452.312,-239.722,2.833,"Kaffee und Frankfurter Kranz"],
    ["Mainkauf",264.63,-617.57,2.983,"Lebensmittel auf der Zeil"],
    ["Cabaret Rouge",Club.OUTSIDE.x,Club.OUTSIDE.z,Club.HEADING,"Taunusstraße · Revue und Bar · 18+"],
    ["Biebergasse · Auto",182.50,-621.89,-1.6892,"Fahrt zum Rathenauplatz"],
    ["Main Tower",-266.04,-426.52,.766,"Aussichtsplattform",198.15],
    ["Hauptbahnhof",-814.,123.,-1.0179,"Vorplatz · Empfangsgebäude"],
    ["Waldstadion",-2088.40578,4334.12567,-.763339706,"Stadtwald · Gegengerade"],
    ["Skyline · Abend",831.16,-21.6,-1.847,"Alte Brücke · 21:32 Uhr"],
    ["Motorboot · Main",716.,-23.,-1.397,"MONA · Maininsel",-4.]
]
const NIGHT:=[
    ["Linie 16 · Ankunft",-787.634,110.0715,-.926454,"Im Wagen zum Hauptbahnhof"],
    [Pub.TITLE+" · Kneipe",Pub.OUTSIDE.x,Pub.OUTSIDE.z,Pub.HEADING,"Taunusstraße · Theke und Musik"],
    ["Kaiserpassage",Arcades.SOUTH.x,Arcades.SOUTH.z,PI+Arcades.ROTATION,"Läden zwischen Kaiser- und Taunusstraße"],
    ["Mainfahrt · Mainkai",494.56,-53.34,.22113,"Am Anleger · E zum Einsteigen"],
    ["Hbf · Fernzug",EXPRESS.x,EXPRESS.z,Station.TOWARD_CITY,"Mainstern · Einfahrt auf Gleis 12",Station.PLATFORM+.103],
    ["Taxi · Hauptbahnhof",-794.95,135.66,-.66,"Wagen 69 · F einsteigen, G Funk"],
    ["Stadtrad · Hauptbahnhof",Cycles.START.x,Cycles.START.z,Cycles.VIEW,"Mainwerk 069 · F aufsteigen",Cycles.START.y],
    ["Wohnung · 45. Stock",-270.8,-431.46,.18,"Main Tower · Neue Mainzer Straße",179.165]
]
static var PLACES: Array = CENTRAL + ([["Osthafen",2384.,162.,2.364,"MONA · Einfahrt",-4.]] if Port.active else []) + NIGHT
static var PLACE_KEYS: Array = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0,KEY_F,KEY_T,KEY_H,KEY_B,KEY_L,KEY_O] + ([KEY_D] if Port.active else []) + [KEY_A,KEY_R,KEY_E,KEY_K,KEY_Z,KEY_X,KEY_V,KEY_J]
static var tram_index: int=PLACE_KEYS.find(KEY_A)
static var pub_index: int=PLACE_KEYS.find(KEY_R)
static var arcade_index: int=PLACE_KEYS.find(KEY_E)
static var cruise_index: int=PLACE_KEYS.find(KEY_K)
static var express_index: int=PLACE_KEYS.find(KEY_Z)
static var taxi_index: int=PLACE_KEYS.find(KEY_X)
static var home_index: int=PLACE_KEYS.find(KEY_J)
static var bike_index: int=PLACE_KEYS.find(KEY_V)
var drive:=preload("res://ui/fahrweg.gd").new()
var here := Vector3.ZERO
var index := 0
var mark := Vector3.INF
var custom_pin:=false
var title := ""
var district := ""
var timer := 0.
var pins := {}
var visited := {}
var _time := 0.
const Ways=preload("res://street/leben_wege.gd")
var walk_path:=PackedVector2Array()
var walking:=false
var foot:=preload("res://ui/fussweg.gd").new()
var foot_allowed:=false
var _walking_pin:=false
var _invitation:=-1
var _last_walk:=Vector2.INF
var _network: Ways
var promenade:=false
var turn_name:=""
var turn_metres:=.0
const STROLL:=[
    Vector2(-787.47,109.95),Vector2(-773.,106.),Vector2(-730.,85.),
    Vector2(-671.,56.),Vector2(-640.,40.),Vector2(-641.6,36.),
    Vector2(-647.437,26.676),Vector2(-684.052,-31.856),
    Vector2(-695.75,-49.01),Vector2(Pub.OUTSIDE.x,Pub.OUTSIDE.z)
]
const CONCOURSE:=[
    Vector2(-1050.478,257.23),Vector2(EXPRESS.x,EXPRESS.z),
    Vector2(-901.27,166.43),Vector2(-854.277,137.85),
    Vector2(-848.296,134.211),Vector2(-828.,126.),
    # Cross the tracks at the opening north of the 16. The direct line
    # to the Kaiserstraße would lead straight into a waiting tram.
    Vector2(-820.,109.),Vector2(-807.75,97.),Vector2(-797.75,97.75),
    Vector2(-788.25,108.)
]
const ON_FOOT:=CONCOURSE+STROLL

func clear_walk() -> void:
    promenade=false
    walking=false
    _walking_pin=false
    foot.reset()
    walk_path.clear()
    _network=null
    _last_walk=Vector2.INF
    turn_name=""
    turn_metres=.0

func nadelsteg() -> void:
    set_pin(foot.RECORD,"Nadelsteg")

func follow_foot(allowed: bool,invitation: int=-1) -> void:
    foot_allowed=allowed and here.y<10.
    _invitation=invitation
    if promenade or not mark.is_finite():
        return
    if not foot_allowed:
        # A courier may have put their own line on the map in the meantime.
        if _walking_pin:
            clear_walk()
        return
    if here.z>704. and _network and not _walking_pin:
        return
    _walk(false)

func _walk(preview:bool) -> void:
    _walking_pin=true
    foot.guide(self,_invitation,_network!=null)
    if foot.arrived and not preview:
        set_pin(Vector3.INF,"")
        return
    walk_path=foot.line
    walking=walk_path.size()>1
    if walking:
        turn_name=foot.cue
        turn_metres=foot.cue_metres

func preview_walk() -> void:
    if foot_allowed and mark.is_finite() and not promenade and not _walking_pin and not _network:
        _walk(true)

# The quickest path to the pub normally skips the arcade. This optional
# stroll follows the actual directions through its two doors. Project onto
# the pavement again after a detour, e.g. a visit to the barber.
func _closest(at: Vector2) -> int:
    var gap:=INF
    var leg:=-1
    for i in range(1,ON_FOOT.size()):
        var q:=Geometry2D.get_closest_point_to_segment(at,ON_FOOT[i-1],ON_FOOT[i])
        var d:=q.distance_squared_to(at)
        if d<gap:
            gap=d
            leg=i
    return leg if gap<36.*36. else -1

func offer_stroll() -> bool:
    return here.y<3. and not mark.is_finite() and here.x< -591. and here.z<294. and here.z> -82. and _closest(Vector2(here.x,here.z))>0 and here.distance_squared_to(Pub.OUTSIDE)>5.*5.

func start_stroll() -> void:
    if not offer_stroll():
        return
    choose(pub_index)
    promenade=true
    _stroll()

func _stroll() -> void:
    var at:=Vector2(here.x,here.z)
    var leg:=_closest(at)
    if leg<0:
        set_pin(Vector3.INF,"")
        return
    if leg+1<ON_FOOT.size() and at.distance_squared_to(ON_FOOT[leg])<1.6*1.6:
        leg+=1
    walk_path.clear()
    walk_path.append(at)
    var past_station:=leg-CONCOURSE.size()
    var corner:=CONCOURSE.size()+(4 if past_station<=4 else (8 if past_station<=8 else 9))
    turn_name="Kaiserpassage" if past_station<=4 else ("Taunusstraße" if past_station<=8 else Pub.TITLE)
    if leg<=4:
        turn_name="Ausgang · Innenstadt"
        corner=4
    elif leg<=CONCOURSE.size():
        turn_name="Kaiserstraße"
        corner=CONCOURSE.size()
    turn_metres=.0
    for i in range(leg,ON_FOOT.size()):
        if i<=corner:
            turn_metres+=walk_path[-1].distance_to(ON_FOOT[i])
        walk_path.append(ON_FOOT[i])

func ask_way(ways: Ways) -> PackedVector2Array:
    if promenade:
        return walk_path
    if here.z<704. and mark.is_finite() and mark.y<100. and here.y<10. and not foot.net.points.is_empty():
        _network=ways
        _walk(true)
        return walk_path
    clear_walk()
    if not mark.is_finite() or mark.y>100. or here.y>100.:
        return walk_path
    var dest:=Vector2(mark.x,mark.z)
    var at:=Vector2(here.x,here.z)
    var id:=ways.nearest(dest,10.,true)
    if id<0:
        return walk_path
    var stop:=Ways.Stop.new([id,dest.x,dest.y,0.,0.,"walk",title])
    var line:=ways.route(at,stop,.0)
    if line.is_empty():
        return walk_path
    walk_path.append(at)
    walk_path.append_array(line)
    _last_walk=at
    _network=ways
    return walk_path

func point(i: int) -> Vector3:
    var row: Array=PLACES[i]
    return Vector3(row[1],row[5] if row.size()>5 else .185,row[2])

func heading(i: int) -> float:
    return PLACES[i][3]

func nearest(p: Vector3,max_dist:=INF) -> int:
    var loc := -1
    var best := max_dist*max_dist
    for i in PLACES.size():
        var d:=Vector2(point(i).x-p.x,point(i).z-p.z).length_squared()
        if d<best:
            loc=i
            best=d
    return loc

func set_pin(p: Vector3,label: String="Wegpunkt",custom:=true) -> void:
    clear_walk()
    drive.reset()
    mark=p
    custom_pin=p.is_finite() and custom
    title=label

func choose(i: int) -> void:
    index=wrapi(i,0,PLACES.size())
    set_pin(point(index),PLACES[index][0],false)

func distance() -> float:
    return Vector2(mark.x-here.x,mark.z-here.z).length() if mark.is_finite() else INF

func update(dt: float,p: Vector3,water: bool) -> void:
    here=p
    timer=maxf(0.,timer-dt)
    _time-=dt
    if _time>.0:
        return
    _time=.24
    var local := nearest(p,49.)
    var close := nearest(p,13.)
    if close>=0:
        visited[PLACES[close][0]]=true
    # Give a fresh street pin one chance to resolve its walkable entrance
    # before the usual 4.25 m map radius can clear it across a window.
    var pending:=foot_allowed and not _walking_pin and not promenade and not _network
    if distance()<4.25 and not walking and not pending:
        mark=Vector3.INF
        custom_pin=false
        title=""
        clear_walk()
    elif promenade:
        if water:
            set_pin(Vector3.INF,"")
        else:
            _stroll()
    elif _network and not _walking_pin and not water and _last_walk.distance_squared_to(Vector2(p.x,p.z))>5.5*5.5:
        ask_way(_network)
    var area := "Altstadt"
    if p.y>174. and p.y<186.:
        area="Wohnung  ·  45. Stock"
    elif p.y>180.:
        area="Main Tower · 198 m"
    elif Port.active and p.x>2260. and p.z<172. and p.z> -328.:
        area="Osthafen"
    elif water:
        area="Main"
    elif p.z>1224.:
        area="Waldstadion" if p.distance_to(point(13))<342. else ("Stadtwald" if p.z>2900. or p.x> -1500. else "Niederrad")
    elif Station.covered(p):
        var indoor:=Station.local(p)
        area="Hbf · Gleis 12" if indoor.x< -74. and absf(indoor.z)<5. else ("Bahnsteighalle" if indoor.x< -56. else "Empfangshalle")
    elif local==12 or local==tram_index:
        area="Hauptbahnhof"
    elif p.distance_squared_to(Pub.DOOR)<12.*12. and p.y<4. and (p-Pub.DOOR).dot(Vector3(sin(Pub.HEADING),0.,cos(Pub.HEADING)))>.04:
        area=Pub.TITLE
    elif p.x> -701. and p.x< -631. and p.z> -52. and p.z<42. and p.y<4. and absf((p-Arcades.ORIGIN).dot(Vector3(cos(Arcades.ROTATION),0.,-sin(Arcades.ROTATION))))<9.5:
        area="Kaiserpassage"
    elif p.x< -370. and p.x> -960. and p.z> -.61*(p.x+640.)-235. and p.z<480.:
        area="Bahnhofsviertel"
    elif p.x< -915. and p.z> -70. and p.z<460.:
        area="Hauptbahnhof"
    elif p.x< -430. and p.z< -425.:
        area="Westend"
    elif p.x< -66. and p.z< -104.:
        area="Bankenviertel"
    elif p.x<195. and p.x>35. and p.z< -606. and p.z> -652.:
        area="Biebergasse"
    elif local>=0 and local<7:
        area=PLACES[local][0]
    elif here.z > 130.:
        area="Sachsenhausen"
    elif here.z > -103.:
        area="Mainkai"
    elif here.z< -498.:
        area="Innenstadt"
    elif here.x>604. and here.z< -173. and here.z> -353.:
        area="Domviertel"
    elif here.z < -414.:
        area="Liebfrauenberg"
    if area!=district:
        district=area
        timer=3.92
