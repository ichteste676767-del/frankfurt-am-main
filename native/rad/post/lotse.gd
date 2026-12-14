extends RefCounted
## Reuse the city's existing north-up map and clipped line. The user's
## pin survives the shift and a newly selected pin always takes priority.
const Roads=preload("res://rad/post/wege.gd")
const Ways=preload("res://street/leben_wege.gd")
var _ways:Ways
var _away:=false
var line:=PackedVector2Array()
var aim:=Vector2.ZERO
var metres:=.0
var _nav
var _leased:=false
var _old_pin:=Vector3.INF
var _old_title:=""
var _was_custom:=false
var _old_walk
var _pin:=Vector3.INF
var _label:=""
var _previous:=Vector2.INF
var _index:=-99
var _near:=false

func _owned() -> bool:
    if not _leased: return false
    return (_nav.mark==_pin and _nav.title==_label) or (_near and not _nav.mark.is_finite())

func begin(game) -> void:
    _nav=game.nav
    _ways=game.leben.ways
    if game.jobs.active>=0 or _nav.promenade: return
    _leased=true
    _pin=_nav.mark
    _label=_nav.title
    _old_pin=_pin
    _old_title=_label
    _was_custom=_nav.custom_pin
    _old_walk=_nav._network

func finish() -> void:
    if _owned():
        _nav.set_pin(_old_pin,_old_title,_was_custom)
        if _old_walk and _old_pin.is_finite():
            _nav.ask_way(_old_walk)
    _leased=false
    _old_walk=null
    _near=false
    _away=false
    _index=-99
    _previous=Vector2.INF
    line.clear()

# A long voluntary detour may put a whole building between the rider and
# the strip. Use the existing pedestrian survey to find a way back. Do
# not replace the player's pin or change the city's walking network.
func _rejoin(p:Vector2,dest:Vector2) -> PackedVector2Array:
    var node:=_ways.nearest(dest,12.,true)
    if node<0: return PackedVector2Array()
    var stop:=Ways.Stop.new([node,dest.x,dest.y,0.,0.,"walk","Stadtpost"])
    var route:=_ways.route(p,stop,.0)
    if route.is_empty(): return PackedVector2Array()
    route.insert(0,p)
    return route

func guide(p:Vector2,road:Roads,site:int,target:Vector3,label:String) -> void:
    var change:=site!=_index
    if _leased and not _owned():
        _leased=false
    # Navigation clears a pin inside 4.25 m, even on a missed fly-by.
    # Reinstate just our own target once the rider rolls past the stop.
    if _leased and _near and not _nav.mark.is_finite() and p.distance_squared_to(Roads.flat(target))>5.4*5.4:
        change=true
    if change:
        _pin=target
        _label=label
        if _leased: _nav.set_pin(_pin,_label,false)
        _index=site
        _near=false
    var dest:=Roads.flat(target)
    _near=p.distance_squared_to(dest)<5.5*5.5
    if change or p.distance_squared_to(_previous)>(42. if _away else 1.25):
        _previous=p
        _away=site<0 or p.distance_squared_to(road.at(road.nearest(p)))>26.*26.
        line=_rejoin(p,dest) if _away else PackedVector2Array()
        if line.size()<2:
            line=road.path(p,site) if site>=0 else PackedVector2Array([p,dest])
        if _leased and _nav.mark.is_finite():
            _nav.walk_path=line
    # Compute the suggestion relative to the actual wheel every frame.
    # It is never a mandatory checkpoint, and skips the path on arrival.
    var a:=p
    aim=dest
    metres=.0
    var look:=11.
    for j in range(1,line.size()):
        var b:=line[j]
        var gap:=a.distance_to(b)
        if metres<look and metres+gap>=look and gap>.01:
            aim=a.move_toward(b,look-metres)
        metres+=gap
        a=b
    if p.distance_to(dest)<15.:
        aim=dest
        metres=p.distance_to(dest)
