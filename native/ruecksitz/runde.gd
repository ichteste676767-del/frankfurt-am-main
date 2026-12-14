extends RefCounted
## Die Taunusstraße ist stadtauswärts eine Einbahnstraße. Zum Rouge geht
## es deshalb um die Südseite des Bahnhofs und durch die Niddastraße.
## Wo der Wagen im Linienverkehr schwimmt, teilt er dessen vermessene Spur,
## Kreuzungsvorrang und die echten Haltelinien der Stadt.
const Route=preload("res://verkehr/route.gd")
const SPACING:=.76
# IDs in the packed network are non-negative. This local junction is
# added once, when Wagen 17 first joins the circulating traffic.
const MERGE_GATE:=-17.
const MERGE:=Vector3(-374.,.0,-219.)
# Stop just before the marked crossing, so waiting travellers still have
# the full width of their route from the island to the station.
const STATION:=Vector3(-810.25,.0,114.35)
# The right rear door is 96 cm behind the axle midpoint. Align that
# door with the walk up to the double doors, on both inbound routes.
const CLUB:=Vector3(-527.62,.0,-153.44)
const EXCHANGE:=Vector3(168.,.0,-621.9)
# The station lane widens at the crossing. Move along the right edge
# of the carriageway, then merge back before the bay of the other cab.
const HBF_SOUTH:=[
    Vector2(-811.57,112.3),Vector2(-806.74,119.56),Vector2(-801.23,127.39),
    Vector2(-794.3,136.3),Vector2(-789.7,145.5),Vector2(-784.,158.3),
    Vector2(-779.9,171.2),Vector2(-776.9,183.3),Vector2(-775.3,196.1),
    Vector2(-775.8,205.7),Vector2(-779.3,241.1),Vector2(-781.8,263.2),
    Vector2(-781.98,266.4),Vector2(-781.4,269.1),Vector2(-779.74,271.43),
    Vector2(-777.32,272.42),Vector2(-774.28,272.25),Vector2(-771.6,270.85),
    Vector2(-768.9,267.8),Vector2(-765.9,263.5),
    Vector2(-764.4,259.2),Vector2(-761.8,249.),Vector2(-759.,228.4),
    Vector2(-758.2,202.2),Vector2(-757.8,181.),Vector2(-759.4,167.4),
    Vector2(-763.,152.4),Vector2(-768.9,133.6),Vector2(-774.,119.9),
    Vector2(-779.4,107.4),Vector2(-790.6,89.6),Vector2(-800.9,76.),
    Vector2(-812.,63.7),Vector2(-820.,56.4),Vector2(-832.7,47.),
    Vector2(-845.7,38.8),Vector2(-853.6,34.)
]
const WESER:=[
    Vector2(-691.9,-352.7),Vector2(-686.9,-357.),Vector2(-680.7,-355.7),
    Vector2(-677.7,-349.5),Vector2(-663.5,-324.),Vector2(-636.,-282.5),
    Vector2(-627.1,-269.1),Vector2(-624.1,-265.9),Vector2(-620.9,-265.3),
    Vector2(-617.4,-266.7),Vector2(-570.8,-297.1),Vector2(-519.6,-330.4),
    Vector2(-492.4,-348.),Vector2(-461.1,-366.8),Vector2(-456.7,-367.9),
    Vector2(-453.3,-366.8),Vector2(-450.2,-363.),Vector2(-430.5,-329.4),
    Vector2(-412.3,-296.2),Vector2(-392.5,-262.4),Vector2(-373.6,-231.9),
    Vector2(-369.9,-226.4),Vector2(-371.4,-220.6),Vector2(-376.5,-217.8)
]
const HBF_NORTH:=[
    Vector2(-849.2,36.1),Vector2(-852.9,39.6),Vector2(-855.6,44.1),
    Vector2(-856.6,49.5),Vector2(-856.6,54.),Vector2(-855.1,59.7),
    Vector2(-852.3,63.9),Vector2(-843.,72.3),Vector2(-833.9,81.6),
    Vector2(-821.4,96.3),Vector2(-815.85,104.1)
]
var main: Route
var short: Route
var station:=.0
var club:=.0
var start:=.0
var arrival:=.0

# Route is normally read from a pack. Use its same position, speed, blink
# and tangent caches for the one additional loop, without a new map asset.
class Samples:
    var fields: Array=[]
    func next() -> Variant:
        return fields.pop_front()

func _at(line: Route,from: Vector3) -> float:
    var k:=0
    var best:=INF
    for j in line.points.size():
        var dist:=line.points[j].distance_squared_to(from)
        if dist<best:
            k=j
            best=dist
    return k*line.spacing

func _shared(vertices: PackedVector3Array,first: int,last: int) -> void:
    for s in range(first,last+1,2):
        vertices.append(main.point(s))

func _street(vertices: PackedVector3Array,nodes: Array) -> void:
    for node: Vector2 in nodes:
        vertices.append(Vector3(node.x,.0,node.y))

# Rotlicht-Runde and Westhafen share the through lane here. The cab
# approaches at right angles, so the usual following gap only applies
# once its nose has already swept across both routes. Reserve the turn
# from ten metres before the junction until the tail has cleared it.
func _merge(line: Route) -> void:
    for gate in line.gates:
        if gate.x==MERGE_GATE: return
    var first:=_at(line,MERGE)-10.
    var span:=13.
    line.gates.append(Vector3(MERGE_GATE,first,span))
    line._mark(first+span,span+Route.GATE_LOOKAHEAD,Route.GATE)

func setup(traffic) -> void:
    if short: return
    for line in traffic.routes:
        if line.title=="Rotlicht-Runde":
            main=line
            break
    if not main: return
    start=_at(main,EXCHANGE)
    arrival=_at(main,CLUB)
    var path:=PackedVector3Array()
    _street(path,HBF_SOUTH)
    _shared(path,1238,1510)
    # A wider line at the corner keeps the rear seat out of the tight
    # 3.3 m turning circle taken by the smaller cars in this lane.
    _street(path,[Vector2(-898.6,-219.6),Vector2(-898.98,-221.8),
        Vector2(-898.3,-224.05),Vector2(-896.6,-226.3)])
    _shared(path,1524,1752)
    _street(path,WESER)
    _shared(path,704,1224)
    _street(path,HBF_NORTH)
    # Round off both tangents with a quadratic segment at each knot.
    var road:=Curve3D.new()
    road.bake_interval=.36
    for i in path.size():
        var p:=path[i-1].lerp(path[i],.5)
        var v:=(path[i]-path[i-1])/3.
        road.add_point(p,-v,v)
    road.add_point(road.get_point_position(0),road.get_point_in(0))
    var length:=road.get_baked_length()
    var n:=ceili(length/SPACING)
    var step:=length/n
    var centres:=PackedVector3Array()
    var limits:=PackedFloat32Array()
    var signals:=PackedFloat32Array()
    centres.resize(n)
    limits.resize(n)
    signals.resize(n)
    for i in n:
        centres[i]=road.sample_baked(i*step,true)
    for i in n:
        var a:=centres[i-4].direction_to(centres[i])
        var b:=centres[i].direction_to(centres[(i+4)%n])
        var angle:=a.signed_angle_to(b,Vector3.UP)
        var speed:=sqrt(2.94*4.*step/maxf(.014,absf(angle)))
        limits[i]=clampf(speed,2.95,11.67)
        if absf(angle)>.284:
            for j in range(i-16,i+2):
                signals[j%n]=signf(angle)
    # Back up the braking point to keep turns within a passenger-friendly
    # deceleration. A speed drop perceived by the pilot takes time to act on.
    for i in range(n-1,-1,-1):
        limits[i]=minf(limits[i],sqrt(limits[(i+1)%n]**2+4.14*step))
    var gates:=[]
    for gate in main.gates:
        if gate.y<704. or gate.y+gate.z>1224.: continue
        var distance:=INF
        var best:=0
        var join:=main.point(gate.y)
        for i in n:
            var gap:=centres[i].distance_squared_to(join)
            if gap<distance:
                distance=gap
                best=i
        gates.append([gate.x,best*step,gate.z])
    var data:=Samples.new()
    data.fields=[centres,limits,signals]
    short=Route.new(data,{"title":"Wagen 17","count":1,"length":length,"gates":gates})
    short.install_signals(JSON.parse_string(FileAccess.get_file_as_string(traffic.LINES)))
    _merge(short)
    for line in traffic.routes:
        if line==main or line.title=="Westhafen": _merge(line)
    short.shared_with=main
    for leg: Vector2 in [Vector2(1238.,1752.),Vector2(704.,1224.)]:
        var first:=_at(short,main.point(leg.x))
        var last:=_at(short,main.point(leg.y))
        short.shared_spans.append(Vector4(first,last,leg.x,leg.y))
    station=_at(short,STATION)
    club=_at(short,CLUB)
