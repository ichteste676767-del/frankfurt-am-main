extends Node3D
## Stadtpost. Two people, two panniers, one connected story. Deliver in
## either order, call ahead for a rolling catch or wait for a written reply.
const Book=preload("res://rad/post/briefe.gd")
const Road=preload("res://rad/post/wege.gd")
const Shift=preload("res://rad/post/schicht.gd")
const Guest=preload("res://rad/post/empfang.gd")
const Bag=preload("res://rad/post/tasche.gd")
const Note=preload("res://rad/post/zettel.gd")
const Foley=preload("res://rad/post/klang.gd")
const Depots=preload("res://rad/depots.gd")
const HOLD:=1.45
const DISTRICTS:=["Hauptbahnhof","Taunusstraße","Zeil","Römer","Museumsufer","Waldstadion","Hauptwache"]
var game
var rad
var active:=false
var collect:=false
var shift:Shift
var book:Book
var lane:Road
var pilot:=preload("res://rad/post/lotse.gd").new()
var crossing:=preload("res://rad/post/querung.gd").new()
var ticket:=preload("res://rad/post/bon.gd").new()
var order:=-1
var age:=.0
var places:Array[Vector3]=[]
var gap:=PackedFloat32Array([INF,INF])
var people:Array[Guest]=[null,null]
var parcels:Array[Bag]=[null,null]
var seen:Dictionary={}
var next_tip:=""
var result:=.0
var post_time:=.0
var _reply:=""
var pen:Note
var foley:=Foley.new()
var _street:=preload("res://rad/post/platz.gd").new()
var _answer:=.0
var _sound_wait:=.0
var _routes:Array[Road]=[]
var _rack:Node3D
var _depot:=-1
var _recent:Dictionary={}
var _last_line:=""
var _last_tap:=.0
var _released:=false
var _ray:=PhysicsRayQueryParameters3D.new()

func setup(app,bike) -> void:
    game=app
    add_child(foley)
    rad=bike
    _ray.collision_mask=1
    for i in Road.STREETS.size():
        _routes.append(Road.new(i))

func book_count() -> int:
    return Book.BOOK.size()

func _next_tip(p:Vector3) -> String:
    # Suggest an unexplored story before asking for a better score.
    # The next district is a hint, never a compulsory return trip.
    var neighbour:=order^1
    if not seen.has(neighbour):
        return "Im selben Viertel   ·   "+Book.BOOK[neighbour][0]
    var complete:=seen.size()==book_count()
    var best:=INF
    var zone:=-1
    for stop in Depots.HOME.size():
        var z:int=Road.FROM_DEPOT[stop]
        var target:=3 if complete else 0
        if mini(seen.get(z*2,-1),seen.get(z*2+1,-1))>=target: continue
        var gap2:=p.distance_squared_to(Depots.HOME[stop][0])
        if gap2<best:
            best=gap2
            zone=z
    if zone<0: return "Alle 42 Stempel   ·   Frankfurt sagt Danke!"
    return ("Stempel fehlen   ·   " if complete else "Neue Post   ·   ")+DISTRICTS[zone]

func site(i:int) -> int:
    return (order%2)*2+i

func _say(who:String,what:String,duration:=4.) -> void:
    _last_line=what
    game.hud.caption(who,what,maxf(duration,what.length()*.054))

func reset() -> void:
    if _last_line!="" and game.hud._words==_last_line:
        game.hud._caption_left=.0
    _last_line=""
    active=false
    collect=false
    result=.0
    post_time=.0
    _reply=""
    age=.0
    _released=false
    _last_tap=.0
    _rack=null
    if pen:
        pen.hide()
        pen.queue_free()
        pen=null
    _street.reset()
    foley.stop()
    _answer=.0
    _sound_wait=.0
    shift=null
    pilot.finish()
    crossing.reset()
    for i in 2:
        if people[i]:
            people[i].remove()
            people[i]=null
        if parcels[i]:
            parcels[i].hide()
            parcels[i].queue_free()
            parcels[i]=null

func _start() -> void:
    reset()
    var p:Vector3=game.player.global_position
    var here:=Road.flat(p)
    var dist:=INF
    # Prefer the nearest physical bike station over the adjacent street.
    for i in Depots.HOME.size():
        var d:=p.distance_to(Depots.HOME[i][0])
        if d<dist:
            _depot=i
            dist=d
    lane=_routes[Road.FROM_DEPOT[_depot]]
    if dist>22.:
        # Continuations can start from either recipient's doorstep.
        for road in _routes:
            var road_gap:=here.distance_to(road.at(road.nearest(here)))
            if road_gap<dist:
                dist=road_gap
                lane=road
    pilot.begin(game)
    active=true
    if dist>62.:
        collect=true
        pilot.guide(here,lane,-1,Depots.HOME[_depot][0],"Stadtpost")
        return
    _dispatch(here)

func _dispatch(here:Vector2) -> void:
    collect=false
    var page:int=1-_recent.get(lane.zone,1)
    # Avoid a job whose recipients are already within reach.
    for i in 2:
        if here.distance_to(lane.stations[page*2+i])<21.:
            page=1-page
            break
    order=lane.zone*2+page
    book=Book.new(order)
    _rack=rad.source.node
    var length:=.0
    places.resize(2)
    for i in 2:
        places[i]=Road.world(lane.stations[site(i)])
        var bag:=Bag.new(i)
        add_child(bag)
        parcels[i]=bag
        bag.global_transform=_rack.global_transform*Transform3D(Basis.IDENTITY,Bag.rack(i))
        bag.reset_physics_interpolation()
        if i==0:
            var path:=lane.path(here,site(i))
            for j in range(1,path.size()): length+=path[j-1].distance_to(path[j])
    shift=Shift.new(length,rad.motion.travel)
    foley.cue(game,Foley.CLIP,_rack.global_position)
    _last_tap=.10
    _update_people(.0,game.player.global_position)
    _guide(here)
    _say("Stadtpost",book.again if seen.has(order) else book.intro,4.7)

func _guide(here:Vector2) -> void:
    var i:=shift.priority
    pilot.guide(here,lane,site(i),places[i],book.people[i].who+" · "+lane.title(site(i)))

func _nearest() -> int:
    if not shift.pending[0]: return 1
    if not shift.pending[1]: return 0
    return 0 if gap[0]<gap[1] else 1

func _call(i:int) -> void:
    if shift.armed!=i and _sound_wait<=.0:
        _answer=.34
        _sound_wait=3.
    shift.signal_hand(i)
    _guide(Road.flat(game.player.global_position))

func bell() -> void:
    if not active or collect or not rad.riding(): return
    var i:=_nearest()
    if gap[i]<=Shift.CALL:
        _call(i)

func key(k:Key) -> bool:
    if k!=KEY_I or not rad.riding(): return false
    if not active:
        _start()
        return true
    if collect:
        reset()
        game.hud.notice("Stadtpost   ·   Abholung abgesagt",1.9)
        return true
    if _last_tap>.0: return true
    _last_tap=.14
    var i:=_nearest()
    if gap[i]<=Shift.MAX_REACH:
        if not _handover(i): _call(i)
    elif gap[i]<=12.:
        _call(i)
    elif shift.first<0:
        shift.priority=1-shift.priority
        shift.armed=-1
        shift.feedback=.0
        _guide(Road.flat(game.player.global_position))
    else:
        shift.tell("I halten   ·   Tour beenden",2.5)
    return true

func _handover(i:int) -> bool:
    var p:Vector3=game.player.global_position
    if not shift.pending[i] or not people[i] or p.distance_to(places[i])>Shift.MAX_REACH: return false
    if rad.motion.airborne>.045 or absf(p.y-places[i].y)>.57:
        shift.tell("Erst landen, dann übergeben")
        return false
    if absf(rad.motion.speed)>Shift.MAX_PASS:
        shift.tell("S bremsen   ·   bis 26 km/h",1.8)
        return false
    # Never post through a wall or from the other side of a shop window.
    _ray.from=parcels[i].global_position+Vector3.UP*.21
    _ray.to=places[i]+Vector3.UP*1.14
    if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
        shift.tell("Weg versperrt · näher ran")
        return false
    var last:=shift.first>=0
    var amount:=shift.give(i,rad.motion.speed)
    if amount==0: return false
    var guest:=book.people[i]
    var bad:=not shift.on_time if i==0 else shift.intact<.55
    people[i].take(parcels[i],bad)
    _answer=.0
    var text:=guest.trouble if bad else guest.first
    if last:
        if shift.letter:
            post_time=6.7
            if bad:
                _reply=guest.answer
            else:
                text=guest.answer
        elif not bad:
            text=guest.last
        _recent[lane.zone]=order%2
        seen[order]=maxi(seen.get(order,0),shift.stamped)
        next_tip=_next_tip(p)
        pilot.finish()
        result=8.6
        active=false
    else:
        _guide(Road.flat(p))
    var reason:=guest.who+"  ·  "+("Im Rollen" if shift.passed[i] else "Zugestellt")
    if last and shift.letter: reason=guest.who+"  ·  Mit Gruß"
    game.earn(amount*100,reason)
    _say(guest.who,text,4.7 if last else 3.65)
    return true

func _update_people(dt:float,p:Vector3) -> void:
    for i in 2:
        var bag:=parcels[i]
        gap[i]=p.distance_to(places[i])
        if shift.pending[i]:
            var cargo:=Bag.rack(i)
            # Attached to the physical parked bike even while on foot.
            bag.visible=_rack.visible
            var swing:=.0
            if rad.riding():
                swing=clampf(rad.motion.lean*.10+rad.motion.shock*.07,-.085,.085)
            bag.global_transform=_rack.global_transform*Transform3D(Basis(Vector3.BACK,swing),cargo)
        var guest:=people[i]
        if gap[i]>81.:
            if guest:
                guest.remove()
                people[i]=null
                if not shift.pending[i]: bag.hide()
            continue
        if not guest:
            if not shift.pending[i] or gap[i]>69.: continue
            guest=Guest.new()
            add_child(guest)
            _ray.from=places[i]+Vector3.UP*.30
            _ray.to=places[i]-Vector3.UP*.37
            var floor_hit:=get_world_3d().direct_space_state.intersect_ray(_ray)
            if not floor_hit.is_empty(): places[i].y=floor_hit.position.y+.008
            guest.cast_at(book.people[i].face,places[i],p,i)
            people[i]=guest
        guest.writing=shift.can_write and i==shift.first and shift.writing>.04
        guest.tick(dt,p,shift.armed==i,game.city.weather.rain)

func tick(dt:float) -> void:
    if not active and shift==null: return
    var p:Vector3=game.player.global_position
    var here:=Road.flat(p)
    var riding:bool=rad.riding()
    if collect:
        if riding:
            pilot.guide(here,lane,-1,Depots.HOME[_depot][0],"Stadtpost")
            if p.distance_to(Depots.HOME[_depot][0])<13.:
                lane=_routes[Road.FROM_DEPOT[_depot]]
                _dispatch(here)
        return
    age+=dt
    post_time=maxf(.0,post_time-dt)
    _last_tap=maxf(.0,_last_tap-dt)
    _update_people(dt,p)
    _street.tick(self)
    _sound_wait=maxf(.0,_sound_wait-dt)
    if _answer>.0:
        _answer-=dt
        if _answer<=.0 and shift.armed>=0:
            foley.cue(game,Foley.ANSWER,places[shift.armed]+Vector3.UP*1.52,1.08 if shift.armed==0 else .86)
    if pen:
        var remaining:=parcels[1-shift.first]
        pen.visible=remaining.visible and (shift.letter or (shift.writing>.04 and is_instance_valid(people[shift.first])))
        if pen.visible:
            pen.trace(people[shift.first],dt,shift.writing/Shift.WRITE_TIME,remaining,shift.letter)
    if not active:
        # Keep a close recipient in the scene after the ticket folds up.
        # Riding away, starting another shift or travelling ends the visit.
        result=maxf(.0,result-dt)
        if _reply!="" and result<=4.45:
            _say(book.people[1-shift.first].who,_reply,4.1)
            _reply=""
        if result<=.0 and gap[1-shift.first]>33.: reset()
        return
    if riding and _rack!=rad.source.node:
        reset()
        game.hud.notice("Rad gewechselt   ·   Stadtpost zurückgegeben",2.4)
        return
    shift.ride(dt,rad.motion,riding)
    if not riding: return
    if not Input.is_key_pressed(KEY_I):
        _released=true
        shift.hold=.0
    elif _released:
        shift.hold+=dt
        if shift.hold>=HOLD:
            reset()
            game.hud.notice("Stadtpost   ·   Tour beendet",1.8)
            return
    var i:=shift.armed
    if i>=0:
        if gap[i]>Shift.CALL+4.: shift.armed=-1
        elif gap[i]<=4. and _handover(i): return
    if shift.can_write and shift.write(dt,absf(rad.motion.speed),gap[shift.first]):
        foley.cue(game,Foley.STAMP,places[shift.first]+Vector3.UP)
        post_time=6.7
        shift.tell("Gruß dabei   ·   +5 € am Ziel",3.)
    if shift.can_write and shift.writing>.1 and not pen:
        pen=Note.new()
        add_child(pen)
        pen.hide()
        foley.cue(game,Foley.PAPER,places[shift.first]+Vector3.UP)
    _guide(here)
    if gap[shift.priority]>15.:
        crossing.tick(game,dt,rad.motion,pilot.aim)
    else:
        crossing.reset()

func hint() -> String:
    if shift.hold>.22: return "Zum Beenden weiter halten …"
    if crossing.message!="": return crossing.message
    if shift.can_write:
        return "Kurz halten   ·   Gruß mitnehmen" if shift.writing<.15 else "Schreibt dir einen Gruß …"
    var i:=_nearest()
    if shift.feedback>.0: return shift.message
    if shift.armed==i:
        if absf(rad.motion.speed)>Shift.MAX_PASS: return "S   Bremsen auf 26 km/h"
        return "Vorbeifahren oder für Gruß halten" if shift.first<0 else "Bereit   ·   Dicht vorbeifahren"
    if gap[i]<=Shift.MAX_REACH: return "I   An "+book.people[i].who+" übergeben"
    if gap[i]<=Shift.CALL:
        if absf(rad.motion.speed)>Shift.MAX_PASS: return "E   Klingeln   ·   S auf 26 km/h"
        return "E   "+book.people[i].who+" rufen   ·   I am Ziel"
    if shift.first<0:
        if age<4.2: return "I   Ziel wechseln   ·   Reihenfolge frei"
        if fmod(age,10.)<5.: return "Orange eilt   ·   Türkis ist fragil"
        return "I   Ziel wechseln   ·   Halten für Ende"
    var ahead:=Vector2(sin(rad.motion.yaw),cos(rad.motion.yaw))
    var guide:=Road.flat(game.player.global_position).direction_to(pilot.aim)
    if ahead.dot(guide)<-.48 and rad.motion.speed<2.8:
        return "Wenden   ·   Im Stand A oder D"
    if shift.letter: return "Gruß dabei   ·   +5 € am Ziel"
    if shift.passed[shift.first] and fmod(age,9.)<4.5:
        return "Noch ein Pass im Rollen   ·   +5 €"
    if shift.pending[1]: return "Zerbrechlich   ·   Sprünge meiden"
    return "Eilbonus   ·   I halten für Ende"

func draw(d) -> void:
    if active or result>.0:
        ticket.draw(d,self)
