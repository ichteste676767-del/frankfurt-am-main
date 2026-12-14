extends RefCounted
## Session-only. Browsing never borrows the map pin. A walk is a regular
## custom destination, so the map owns rerouting, cancellation and arrival.
const Book=preload("res://telefon/nebenan_orte.gd")
const PREFIX:="Nebenan · "
const TABS:=["Nähe","Drinnen","Passage","Spiel","Nacht"]
const FILTERS:=[0,Book.INSIDE,Book.PASSAGE,Book.PLAY,Book.NIGHT]
const COUNT:=5

var book:=Book.new()
var tab:=0
var first:=0
var entries:Array=[]
var from_north:=false
var district:=""
var _origin:=Vector3.INF
var _survey:=Vector3.INF
var _late:=false
var _person:=""
var _owner:=""
var _stop:Book.Place

static func _flat(p:Vector3) -> Vector2:
    return Vector2(p.x,p.z)

static func _night(game) -> bool:
    var hour:float=game.city.weather.hours
    return hour>=18. or hour<5.

# Same endpoint joins and small corner cuts as the walking guide. Use the
# already loaded foot graph. Don't create a second navigator, or mutate the
# live turn instructions just to find out which side of a block is closer.
static func length_on_foot(net,at:Vector2,start:Vector2,end:Vector2) -> float:
    if not start.is_finite() or not net.clearance(end): return INF
    var prev:=at
    var total:=.0
    if start.distance_squared_to(at)>.48:
        total=at.distance_to(start)
        prev=start
    if start.distance_squared_to(end)>1024. or not net.clear(start,end):
        var path:PackedInt32Array=net.route(start,end)
        if path.is_empty(): return INF
        for i in path:
            var point:Vector2=net.points[i]
            if prev.distance_squared_to(point)<.09 or end.distance_squared_to(point)<.09: continue
            total+=prev.distance_to(point)
            prev=point
    return total+prev.distance_to(end)

static func _closer(a:Book.Place,b:Book.Place) -> bool:
    if a.metres!=b.metres: return a.metres<b.metres
    if a.direct!=b.direct: return a.direct<b.direct
    return a.id<b.id

func _measure(game) -> void:
    _origin=game.player.global_position
    var passage=game.kaiser.venue
    from_north=_origin.distance_squared_to(passage.NORTH)<_origin.distance_squared_to(passage.SOUTH)
    var street:Vector3=game.markt.to_local(_origin)
    district="Kaiserstraße" if street.x> -3. and street.x<140. and absf(street.z)<14. else game.nav.district
    var at:=_flat(_origin)
    var net=game.nav.foot.net
    var start:Vector2=net.approach(at,1.53) if _origin.y<10. else Vector2.INF
    for place in book.places:
        var p:=_flat(place.point)
        place.direct=at.distance_to(p)
        place.metres=length_on_foot(net,at,start,p)
    book.places.sort_custom(_closer)

func _slice() -> void:
    entries=[]
    var filter:int=FILTERS[tab]
    for place in book.places:
        if not filter or (place.tags&filter): entries.append(place)

func open(game) -> void:
    tab=0
    first=0
    _late=_night(game)
    _person=game.player.subject
    book.collect(game,_late)
    _survey=game.player.global_position
    _measure(game)
    _slice()

func category(i:int) -> void:
    tab=wrapi(i,0,TABS.size())
    first=0
    _slice()

func show(i:int) -> void:
    first=clampi(first,i-COUNT+1,i)
    first=clampi(first,0,maxi(0,entries.size()-COUNT))

func refresh(game,selected:int) -> int:
    var at:Vector3=game.player.global_position
    var clock_changed:=_late!=_night(game)
    if _person!=game.player.subject:
        open(game)
        return 0
    if not clock_changed and _origin.distance_squared_to(at)<1.9*1.9 and (_origin.y<10.)==(at.y<10.):
        return selected
    var current:String=entries[selected].id if selected<entries.size() else ""
    # A long walk with the screen still open can bring a different
    # bike into reach, or a street regular can move along the frontage.
    if clock_changed or _survey.distance_squared_to(at)>24.*24.:
        _late=_night(game)
        book.collect(game,_late)
        _survey=at
    _measure(game)
    _slice()
    for i in entries.size():
        if entries[i].id==current:
            show(i)
            return i
    first=0
    return 0

func _matches(nav) -> bool:
    return _stop!=null and nav.custom_pin and nav.mark==_stop.point and nav.title==PREFIX+_stop.name

func owns(game) -> bool:
    return _owner==game.player.subject and _matches(game.nav)

func follows(game,row:Book.Place) -> bool:
    return owns(game) and _stop.id==row.id and _stop.point==row.point

static func advice(game,row:Book.Place) -> String:
    if game.hide_hud: return "H blendet den Weg ein"
    if not game.show_map: return "Tab zeigt die Minikarte"
    if game.ordnung.level()>0 and row.id in ["Hakan","Wolle","Nela","Rana","Livia","rita","riedhof","bolz","taxi"]:
        return "Erst die Fahndung loswerden"
    return row.action

func block(game,row:Book.Place) -> String:
    var nav=game.nav
    if game.jobs.active>=0: return "Auftrag läuft"
    if game.rad.kurier.active: return "Kurierfahrt läuft"
    if game.taxi._leased: return "Taxifahrt läuft"
    if nav.promenade: return "Spaziergang · F1, dann I"
    if nav.mark.is_finite() and not owns(game):
        # Quick travel to the arcade leaves the last six metres through
        # the doors selected. Here a shop is a refinement of that route.
        var arcade: bool=not nav.custom_pin and nav.index==nav.arcade_index \
                and nav.mark==nav.point(nav.arcade_index) and bool(row.tags&Book.PASSAGE) \
                and game.player.global_position.distance_squared_to(nav.mark)<16.*16.
        if not arcade: return "Ziel belegt · Karte mit M"
    if game.wohnung.home or game.player.global_position.y>=10.: return "Erst mit dem Aufzug runter"
    if row.night_only and not _night(game): return "Erst ab 18 Uhr wieder da"
    if not is_finite(row.metres):
        if game.kaiser.venue.inside(game.player.global_position): return "Erst in den Mittelgang"
        return "Kein Fußweg ab hier"
    return ""

func choose(game,row:Book.Place) -> String:
    var nav=game.nav
    var blocked:=block(game,row)
    if blocked!="": return blocked
    if follows(game,row):
        nav.set_pin(Vector3.INF,"")
        _stop=null
        game.hud.notice("Fußweg ausgeblendet",1.65)
        return ""
    # The world keeps moving while the phone is up. Recheck the last few
    # steps before committing, including a change of floor or a narrow kerb.
    var at:=_flat(game.player.global_position)
    var net=nav.foot.net
    var distance:=length_on_foot(net,at,net.approach(at,1.53),_flat(row.point))
    if not is_finite(distance): return "Zurück auf den Gehweg"
    if distance<.46:
        game.hud.notice(_arrival(row),3.7)
        return ""
    _stop=row
    _owner=game.player.subject
    nav.set_pin(row.point,PREFIX+row.name)
    game.hud.notice(row.name+"   ·   "+metres(distance)+" zu Fuß",2.05)
    return ""

static func metres(n:float) -> String:
    if not is_finite(n): return "–"
    if n<.46: return "Hier"
    if n<1000.: return str(maxi(1,roundi(n)))+" m"
    return ("%.2f km"%(n*.001)).replace(".",",")

static func _arrival(row:Book.Place) -> String:
    return row.name+"   ·   "+row.action

func tick(game) -> void:
    if not _stop or _matches(game.nav): return
    var row:=_stop
    _stop=null
    if _owner!=game.player.subject or game.nav.mark.is_finite() or not game.nav.foot_allowed: return
    if game.screen!="play" or game.handy.active or game.linse.active or game.hide_hud: return
    if game.player.global_position.distance_squared_to(row.point)<.7*.7:
        game.hud.notice(_arrival(row),4.)

