extends Node3D

## Pedestrians for the native city. The game clock is supplied by the
## caller. All target objects live in people. Never keep one after it exits.
const Person = preload("res://street/leben_person.gd")
const Indoor = preload("res://world/innenraum.gd")
const Ways = preload("res://street/leben_wege.gd")
const Everyday = preload("res://street/leben_alltag.gd")
const COATS := [
    Vector3(.69,.77,1.08), Vector3(1.13,.77,.65), Vector3(.72,1.04,.89),
    Vector3(.82,.71,.86), Vector3(.48,.57,.67), Vector3(1.21,1.06,.87),
    Vector3(.94,1.02,1.13), Vector3(.89,.59,.57), Vector3(.55,.74,.72),
    Vector3(1.09,.92,.82), Vector3(.76,.72,.69), Vector3(.98,.98,.98)
]
const TROUSERS := [
    Vector3(.79,.81,.94), Vector3(.57,.62,.68), Vector3(.98,.89,.76),
    Vector3(.69,.87,1.19), Vector3(.89,.92,.93), Vector3(.67,.69,.76)
]
const SEATED := {"frau":"studentin","hipster":"hoodie","business":"buero","horst":"brille"}
const NIGHT_COATS := [
    Vector3(.35,.39,.57),Vector3(1.33,.41,.49),Vector3(.32,.54,.52),
    Vector3(.76,.38,.76),Vector3(1.41,.94,.46),Vector3(.54,.44,.47)
]
const SECTOR := 6.
const FAR := 68.
var people: Array[Person] = []
# Keep only the immutable, on-demand parts of this city's finite catalogue.
# Individual colours, poses, materials, nodes and rigs never enter the pool.
var _wardrobe_pool: Dictionary[String,Resource]={}
var _keep_clothes:=not OS.has_environment("ASTRA_NO_OUTFIT_POOL")

func keep_clothes(path: String,item: Resource) -> void:
    if not _keep_clothes or _wardrobe_pool.has(path) or _wardrobe_pool.size()>=320:
        return
    # Without BPTC the expanded RGBA copies would cost four times as much.
    if item is Texture2D and DisplayServer.get_name()!="headless" and not OS.has_feature("bptc"):
        return
    _wardrobe_pool[path]=item

# Shared roster, owned by the police director. Removed officers never
# remain in a pedestrian's cached neighbour list.
var patrols: Array = []
var tram: Node3D
var reisende:=preload("res://street/reisende.gd").new()
var ways := Ways.new()
var everyday: Everyday
var random_seed := 213508
var _rng := RandomNumberGenerator.new()
var _district
var _player: Node3D
var _camera: Camera3D
var _cast: Array[String] = []
var _guests: Array = []
var _next := 1
var _centre := Vector2.ZERO
var _camera_at := Vector2.ZERO
var _front := Vector2.UP
var _refresh := .0
var _stream := .0
var _last := Vector2.INF
var _sky := 1.
var _ring := 0
var _density := 0.

func setup(district,player: Node3D,camera: Camera3D) -> void:
    _district=district
    _player=player
    _camera=camera
    _rng.seed=random_seed
    ways.setup()
    if district!=null and "sectors" in district and district.sectors.has("kaiserstrasse"):
        district.sectors.kaiserstrasse.stamp_footprints(ways.field,ways._origin,ways._stride,ways._scale)
    everyday=Everyday.new(ways,_rng)
    var ids: Array=JSON.parse_string(FileAccess.get_file_as_string("res://content/people/cast.json"))
    for id: String in ids:
        if id not in ["kaan","jessi","bouncer"] and not id.begins_with("cop") and not id.begins_with("pa_"):
            _cast.append(id)
    var market: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/markt/market.json"))
    for group in market.social:
        for actor in group.people:
            _guests.append([Vector2(actor.x,actor.z),SEATED.get(actor.name,actor.name)])
    if FileAccess.file_exists("res://content/platz/platz.json"):
        var square: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/platz/platz.json"))
        for group in square.social:
            for actor in group.people:
                _guests.append([Vector2(actor.x,actor.z),SEATED.get(actor.name,actor.name)])
    _observer()
    _populate()

func nearby(at: Vector3,radius := 3.) -> Array[Person]:
    var local: Array[Person] = []
    for p in people:
        if p.global_position.distance_squared_to(at)<=radius*radius:
            local.append(p)
    local.sort_custom(func(a: Person,b: Person) -> bool:
        return a.global_position.distance_squared_to(at)<b.global_position.distance_squared_to(at))
    return local

func _observer() -> void:
    var player := _player.global_position
    var camera := _camera.global_position
    var ahead := -_camera.global_basis.z
    _front=Vector2(ahead.x,ahead.z).normalized()
    _centre=Vector2(player.x,player.z)
    _camera_at=Vector2(camera.x,camera.z)
    everyday.player=_centre if absf(player.y)<1.9 else Vector2.INF
    everyday.intent=Vector2.ZERO
    everyday.on_foot=true
    everyday.by_bike=false
    if _player is CharacterBody3D:
        var speed: Vector3=_player.velocity
        everyday.player_speed=Vector2(speed.x,speed.z)
        if "_intent" in _player:
            everyday.on_foot=_player.state=="foot"
            everyday.by_bike=_player.state=="rad"
            if everyday.on_foot and _player.social_lock<=.0:
                var stick: Vector3=_player._intent
                everyday.intent=Vector2(stick.x,stick.z)
    if _district and _district.weather:
        everyday.rain=_district.weather.rain
        _sky=_district.weather.daylight
        var hours: Variant=_district.weather.get("hours")
        everyday.night=(hours>=18. or hours<5.) if hours!=null else _sky<.52

func _activity() -> float:
    var centre := .0
    var x := _centre.x
    var z := _centre.y
    if z>500.:
        # A match-day approach gets small groups. Leave space between
        # walkers along the suburban roads, particularly after midnight.
        var suburb:=.38 if z>3840. else .22
        return suburb*(.72+.28*_sky)*(1.-.23*everyday.rain)
    if z< -530. and z> -770.:
        centre=1.-smoothstep(41.,123.,absf(z+564.+(x-200.)*.211))
    for corner in [Vector2(436.,-211.),Vector2(566.,-256.),Vector2(201.,-569.),Vector2(629.,-252.),Vector2(330.,-311.)]:
        centre=maxf(centre,1.-smoothstep(32.,118.,_centre.distance_to(corner)))
    var river := 1.-smoothstep(30.,130.,absf(z-5.))
    var density := maxf(.74+.26*centre,.83*river)
    if (ways.cell(_centre)&192)>=Ways.STEG:
        density=.51
    if _square():
        density=1.
    return density*(.93+.07*_sky)*(1.-.14*everyday.rain)

func _square() -> bool:
    var p := _centre
    if quarter(p) or p.distance_squared_to(Vector2(-305.,-750.))<4300.:
        return true
    return (p.y< -521. and p.y> -754. and p.x>153. and p.x<853.) or p.distance_squared_to(Vector2(442.,-220.))<2601. or p.distance_squared_to(Vector2(209.,-548.))<4225.

static func quarter(at: Vector2) -> bool:
    return at.x>= -900. and at.x<= -390. and at.y>= -240. and at.y<=200.

func _level(d: float,prev := -1) -> int:
    if d<(8.9 if prev==0 else 7.72):
        return 0
    if d<(21.7 if prev==1 else 19.8):
        return 1
    return 2 if d<FAR+.7 else 3

func _in_view(point: Vector2) -> bool:
    var offset := point-_camera_at
    return offset.length_squared()<24. or offset.dot(_front)>offset.length()*.13

func _space(at: Vector2,except: Person=null,limit := 1.57) -> bool:
    if tram and tram.visible and tram.blocks(at,.54,1.25):
        return false
    for officer: Person in patrols:
        if officer!=except and officer.pos.distance_squared_to(at)<limit*limit:
            return false
    for p in people:
        if p!=except and p.pos.distance_squared_to(at)<limit*limit:
            return false
    return true

func _identity(at: Vector2,friend: Person=null) -> String:
    var best := -INF
    var choice := ""
    var minimum: Dictionary
    for p in people:
        var distance := minf(56.,at.distance_to(p.pos))
        if p.motion.length_squared()>.1:
            distance=minf(distance,at.distance_to(p.pos+p.motion*5.7)+1.4)
        minimum[p.person_id]=minf(minimum.get(p.person_id,56.),distance)
    for guest in _guests:
        var gap := at.distance_to(guest[0])
        if gap<15.:
            minimum[guest[1]]=minf(minimum.get(guest[1],26.),gap)
    var night:=everyday.night and quarter(at)
    for id in _cast:
        if friend and (friend.person_id==id or id=="jogger"):
            continue
        var distance: float=minimum.get(id,56.)
        if distance<9.5:
            continue
        if id in ["bau","fan"] and distance<33.:
            continue
        if id in ["jogger","oma","tourist"] and distance<18.:
            continue
        var score := .039*minf(26.,distance)+_rng.randf()*.56
        if night:
            if id in ["pulli","studentin","gruen","buero","leder","tuch"]:
                score+=.28
            elif id in ["bau","jogger","tourist"]:
                score-=.48
        elif id=="jogger":
            score+=.31 if at.y> -67. and at.y<190. else -.17
        if id=="tourist" and at.distance_squared_to(Vector2(433.,-214.))<4300.:
            score+=.17
        if id in ["banker","buero"] and at.y< -411.:
            score+=.085
        if friend and friend.style=="elder" and id in ["oma","rentner"]:
            score+=.2
        if score>best:
            best=score
            choice=id
    return choice

func _resident(at: Vector2,id: String) -> Person:
    var p := Person.new()
    p.patrols=patrols
    add_child(p)
    var d := at.distance_to(_camera_at)
    p.setup(_next,id,at,ways,_level(d),_rng)
    _next+=1
    p.facing=Vector2.from_angle(_rng.randf()*TAU)
    p.distance=at.distance_to(_centre)
    p.camera_distance=d
    var night:=everyday.night and quarter(at)
    var colors:=NIGHT_COATS if night and p.uid%3!=0 else COATS
    p.dress(colors[_rng.randi_range(0,colors.size()-1)]*_rng.randf_range(.85,1.17),
        TROUSERS[_rng.randi_range(0,TROUSERS.size()-1)])
    p.avatar.wetness=everyday.rain
    everyday.character(p)
    p.next_outing=everyday.time+.58+5.73*fposmod(p.phase*.86,1.)
    if not night and p.style in ["local","office"] and p.gait in ["walk","quickwalk","stroll","phonewalk","confident"] and p.person_id not in ["bau","fan","jogger"]:
        var chance := .46 if at.y< -530. else .22 if at.y< -158. else .0
        if fposmod(p.phase*2.35,1.)<chance:
            p.shopping()
    people.append(p)
    return p

func _rest_stop(at: Vector2,radius: float) -> Ways.Stop:
    var start := Vector2i((at/48.).floor())
    var goal: Ways.Stop
    var best := radius*radius
    for i in range(-1,2):
        for j in range(-1,2):
            var list: Variant=ways.local_stops.get(start+Vector2i(i,j))
            if list==null:
                continue
            for s: Ways.Stop in list:
                var d := s.at.distance_squared_to(at)
                if d>=best or s.owner!=0 or not ways.clear(at,s.at,5,false):
                    continue
                goal=s
                best=d
    return goal

func _couple(p: Person,initial: bool) -> void:
    if p.style=="sport" or p.gait in ["phonewalk","textwalk"]:
        return
    var across := Vector2(-p.facing.y,p.facing.x)
    var sign_x := -1. if _rng.randf()<.5 else 1.
    for sign_y in [sign_x,-sign_x]:
        var at := p.pos+across*float(sign_y)*_rng.randf_range(1.04,1.29)+p.facing*_rng.randf_range(-.26,.32)
        if not initial and at.distance_to(_camera_at)<FAR and _in_view(at):
            continue
        if (ways.cell(at)&63)<9 or not ways.clear(p.pos,at,6,false) or not _space(at,p):
            continue
        if at.distance_to(_centre)<2.78:
            continue
        var identity := _identity(at,p)
        if identity.is_empty():
            continue
        var q := _resident(at,identity)
        everyday.pair(p,q)
        q.initial_pose()
        q.think_time=_rng.randf_range(.032,.128)
        return

# Give luggage to travellers already making a station journey. A walker
# crossing this corridor on an errand has no reason to carry a case.
func _traveller(p: Person) -> void:
    if not p.target or p.partner or p._bag or p.style=="sport" or p.person_id in ["bau","jogger","fan"]:
        return
    if p.gait in ["textwalk","phonewalk","g_pockets"] or p.idle in Person.Phone.HOLD:
        return
    var away:=p.pos-Vector2(-828.,119.)
    var axis:=Vector2(.911,-.412)
    var along:=away.dot(axis)
    if along< -41. or along>191. or absf(away.cross(axis))>38.:
        return
    var station:=p.target.kind=="station"
    if not station and (p.rest>.0 or absf(p.pos.direction_to(p.target.at).dot(axis))<.69):
        return
    var chance:=.76 if station else .43 if p.style=="visit" else .28
    if fposmod(p.phase*.84,1.)>chance:
        return
    for other in people:
        if other._bag is Person.Roller and other.pos.distance_squared_to(p.pos)<58.:
            return
    p.luggage()

# An incoming pedestrian can join behind a masonry wall. Require both the
# head and lower body to be occluded well in front of the destination.
func _hidden(at: Vector2) -> bool:
    if not _district or _camera_at.distance_squared_to(at)<196.:
        return false
    var space := get_world_3d().direct_space_state
    var base := ways.floor_at(at)
    var across := _camera.global_basis.x
    for offset in [Vector3.UP*2.+across*.34,Vector3.UP*1.52-across*.34,Vector3.UP*.15]:
        var destination: Vector3=base+offset
        var ray := PhysicsRayQueryParameters3D.create(_camera.global_position,destination,1)
        var hit := space.intersect_ray(ray)
        if hit.is_empty() or hit.position.distance_squared_to(destination)<3.24 or absf(hit.normal.y)>.68:
            return false
    return true

func _spawn(inner: float,outer: float,initial: bool,preferred := false) -> bool:
    var passing := not initial and outer<25.
    var wants_rest := _rng.randf()<(.14 if passing else .36)
    var direction := _front.rotated(_rng.randf_range(-.63,.63)) if preferred else Vector2.from_angle(_rng.randf()*TAU)
    var road_ahead:=preferred and not initial and inner>=FAR and everyday.player_speed.length_squared()>16.
    for attempt in 14:
        if road_ahead and attempt<9:
            # Start on either pavement beyond the fade band. Travel
            # direction and the free-look camera may point opposite ways.
            var turn:=_rng.randf_range(.063,.265) if attempt<5 else _rng.randf_range(.02,.48)
            direction=everyday.player_speed.normalized().rotated(turn if attempt%2 else -turn)
        elif attempt>0:
            direction=direction.rotated(_rng.randf_range(-.41,.41)) if preferred and attempt<4 else Vector2.from_angle(_rng.randf()*TAU)
        # Try a hidden corner first, then let walkers enter from either side.
        if passing and attempt>=3 and attempt<10:
            direction=_front.rotated((1. if attempt%2 else -1.)*_rng.randf_range(1.47,1.98))
        var at := _centre+direction*_rng.randf_range(inner,outer)
        var k := ways.nearest(at,4.78 if outer<20. else 9.16,false,true)
        if k<0:
            continue
        var anchor := ways.points[k]
        if (ways.cell(at)&63)<10 or (ways.cell(at)&192)==Ways.ROAD or not ways.clear(at,anchor,5,false):
            at=anchor
        var s: Ways.Stop
        if wants_rest:
            s=_rest_stop(at,5.63 if outer<18. else 9.48)
            if s: at=s.at
        var d := at.distance_to(_centre)
        if d<maxf(3.42,inner-.86) or d>outer+2.7 or at.distance_to(_camera_at)<3.05:
            continue
        if not initial and at.distance_to(_camera_at)<FAR+1. and _in_view(at):
            if attempt>2 or not _hidden(at):
                continue
        if preferred and d<12. and (ways.cell(_centre)&63)>=4 and not ways.clear(_centre,at,4):
            continue
        if not _space(at,null,2.52 if d<18. else 2.08):
            continue
        var id := _identity(at)
        if id.is_empty():
            continue
        var p := _resident(at,id)
        if not initial and _rng.randf()<.71:
            var towards := _centre+_front*12. if passing else _centre
            p.facing=(towards-at).normalized().rotated(_rng.randf_range(-.51,.51))
        if s and p.style!="sport":
            everyday.visit(p,s,true)
        everyday.think(p,.01)
        var pair_chance:=.475 if p.rest>.0 else .196
        if everyday.night and quarter(at):
            pair_chance=.68 if p.rest>.0 else .29
        if _rng.randf()<pair_chance:
            _couple(p,initial)
        _traveller(p)
        p.initial_pose()
        p.think_time=_rng.randf_range(.018,.141)
        return true
    return false

# Seed the exposed fronts of a market square before filling side streets.
# Move through the space as well as linger at the displays. This runs only
# on initial load and instant map transfers, never during a camera pan.
func _frontages() -> void:
    var candidates: Array[Ways.Stop]=[]
    var start := Vector2i((_centre/48.).floor())
    for i in range(-1,2):
        for j in range(-1,2):
            var list: Variant=ways.local_stops.get(start+Vector2i(i,j))
            if list==null:
                continue
            for s: Ways.Stop in list:
                var ray := s.at-_camera_at
                var d := ray.length()
                if d<10. or d>39. or ray.dot(_front)<.723*d or s.owner!=0:
                    continue
                if s.at.distance_squared_to(_centre)<37.:
                    continue
                if ((ways.cell(_centre)&63)>=4 and not ways.clear(_centre,s.at,3)) and _rng.randf()<.67:
                    continue
                candidates.append(s)
    var limit := roundi(_density*8.)
    var first := people.size()
    while not candidates.is_empty() and people.size()-first<limit:
        var k := _rng.randi_range(0,candidates.size()-1)
        var s := candidates[k]
        candidates.remove_at(k)
        if s.owner!=0 or not _space(s.at,null,2.77):
            continue
        var id := _identity(s.at)
        if id.is_empty():
            continue
        var p := _resident(s.at,id)
        if p.style!="sport" and _rng.randf()<.59:
            everyday.visit(p,s,true)
        everyday.think(p,.01)
        if people.size()==first+1 or _rng.randf()<.44:
            _couple(p,true)
        _traveller(p)
        p.initial_pose()
        p.think_time=_rng.randf_range(.017,.122)

func _populate() -> void:
    _last=_centre
    _density=_activity()
    var total := 0
    var plaza := _square()
    for tier in [[3.65,9.45,6],[9.55,18.3,14 if plaza else 9],[18.6,35.,23 if plaza else 16],[35.,54.,21 if plaza else 16],[54.,72.,15 if plaza else 12]]:
        if plaza and tier[0]==9.55:
            var before := people.size()
            _frontages()
            total+=people.size()-before
        total+=roundi(tier[2]*_density)
        var prefer := true
        for attempt in range(tier[2]+2):
            if people.size()>=total:
                break
            if _spawn(tier[0],tier[1],true,prefer):
                prefer=plaza and attempt<2 and tier[0]>9.
    _neighbours()
    _refresh=.083
    _stream=.31

func _remove(p: Person) -> void:
    # Refresh proximity lists before the next AI step, even when a
    # mission removes an actor between two normal streaming updates.
    _refresh=.0
    if p.absicht:
        p.absicht.cancel()
    if p.partner:
        everyday.split(p)
    everyday.unreserve(p)
    people.erase(p)
    p.visible=false
    p._physical(false)
    p.queue_free()

func _replenish() -> void:
    var near_count := 0
    var walking := everyday.player_speed.length_squared()>1.
    for i in range(people.size()-1,-1,-1):
        var p := people[i]
        if p.distance>89. or p.distance>(49. if walking else 76.) and not p.in_view:
            _remove(p)
        elif p.distance<23.:
            near_count+=1
    var density := _activity()
    var plaza := _square()
    var count := roundi((85. if plaza else 63.)*density)
    var lack := near_count<roundi(density*(22. if plaza else 17.))
    if people.size()>=count+(10 if lack else 0)+(8 if walking else 0):
        return
    _ring+=1
    if everyday.player_speed.length_squared()>16.:
        _spawn(FAR,77.,false,true)
    elif lack and (not walking or _ring%3!=0):
        _spawn(8.7,19.,false,true)
    elif walking and (lack or _ring%2==1):
        _spawn(68.,78.,false,true)
    elif _ring%3==0:
        _spawn(29.,53.,false)
    else:
        _spawn(65.,76.,false,_ring%2==0)

func _neighbours() -> void:
    # Preserve the apparent portrait size of the default third-person
    # camera through a shoulder zoom. Keep the simulation tiers unchanged.
    var projection:=tan(deg_to_rad(_camera.fov*.5))/tan(deg_to_rad(29.8)) if _camera else 1.
    var grid: Dictionary
    var residents: Dictionary
    for p in people:
        if not residents.has(p.person_id):
            residents[p.person_id]=[]
        for other: Person in residents[p.person_id]:
            if other.pos.distance_squared_to(p.pos)<135.:
                everyday.separate(other,p)
        residents[p.person_id].append(p)
        p.neighbours.clear()
        var tile := Vector2i((p.pos/SECTOR).floor())
        if not grid.has(tile):
            grid[tile]=[]
        grid[tile].append(p)
        p.distance=p.pos.distance_to(_centre)
        p.camera_distance=p.pos.distance_to(_camera_at)
        var level := _level(p.camera_distance,p.quality)
        var onscreen:=_in_view(p.pos)
        var portrait_range:=8.9 if p.avatar.street_close or p.quality==0 else 7.72
        var focus:=level==1 and onscreen and p.avatar.street_actor and projection<1. and p.camera_distance*projection<portrait_range
        p.detail(level,onscreen,p.distance<10.5,focus)
        if level==2 and p.avatar.parts.has("far"):
            var mesh: MeshInstance3D=p.avatar.parts.far
            if mesh.visibility_range_end==.0:
                mesh.visibility_range_end=FAR
                mesh.visibility_range_end_margin=7.
                mesh.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
    for p in people:
        var tile := Vector2i((p.pos/SECTOR).floor())
        for i in range(-1,2):
            for j in range(-1,2):
                var local: Variant=grid.get(tile+Vector2i(i,j))
                if local==null:
                    continue
                for q: Person in local:
                    if q.uid<=p.uid or q.pos.distance_squared_to(p.pos)>35.:
                        continue
                    p.neighbours.append(q)
                    q.neighbours.append(p)
    for officer: Person in patrols:
        officer.neighbours.clear()
        officer.patrols=patrols
        for p in people:
            if p.pos.distance_squared_to(officer.pos)<49.:
                officer.neighbours.append(p)

# An einer Wagenecke kann der tangentiale Anteil eines Ausweichschritts
# immer noch knapp in den Bug zeigen. Vor dem Anlaufen eine tatsächlich
# freie Richtung suchen, statt dieselbe gesperrte Position zu wiederholen.
func _platform_walk(p: Person) -> Vector2:
    var course: Vector2=tram.avoid(p.pos,p.course)
    if course.length_squared()<.005:
        return course
    var aim:=course.normalized()
    if not tram.blocks(p.pos+aim*.19,.39) and not tram.blocks(p.pos+aim*.68,.39):
        return course
    for angle in [.39,-.39,.79,-.79,1.18,-1.18,1.57,-1.57,2.,-2.,2.56,-2.56]:
        var test:=aim.rotated(angle)
        var candidate:=p.pos+test*.70
        if (ways.cell(candidate)&63)<5 or tram.blocks(candidate,.43):
            continue
        if not tram.blocks(p.pos+test*.15,.38):
            return test*minf(1.48,course.length())
    return Vector2.ZERO

func tick(dt: float,defer_poses:=false) -> void:
    if dt<=.0:
        return
    _observer()
    if _last.distance_squared_to(_centre)>30.*30.:
        for i in range(people.size()-1,-1,-1):
            _remove(people[i])
        _populate()
    _last=_centre
    _stream-=dt
    _refresh-=dt
    if _stream<=.0:
        _replenish()
        # Meter incoming walkers by distance travelled. At 65 km/h a
        # fixed 205 ms interval used to leave most of the next block empty.
        var speed:=everyday.player_speed.length()
        _stream=clampf(2.48/speed,.069,.188) if speed>1. else .30
        if speed<=4.:
            _refresh=.0
    if _refresh<=.0:
        _neighbours()
        _refresh=.085 if everyday.player_speed.length_squared()>64. else .143
    var active_tram:=tram if tram and tram.visible else null
    reisende.tick(dt,active_tram,people,everyday)
    var left := minf(dt,.24)
    while left>.00001:
        var step := minf(left,.04167)
        left-=step
        everyday.time+=step
        for p in people:
            p.think_time-=step
            if p.think_time<=.0:
                var period := .088 if p.distance<17. else .143 if p.distance<36. else .225
                if not (active_tram and reisende.guide(p,everyday,period-p.think_time)):
                    everyday.think(p,period-p.think_time)
                # Nur am Gleis in die lokale Zielgeschwindigkeit eingreifen.
                # Der eigentliche Weg bleibt nach Abfahrt der Bahn erhalten.
                if active_tram and not p.busy and not p.down:
                    p.course=_platform_walk(p)
                p.think_time=period
        for p in people:
            p.tram=active_tram
            p.integrate(step,everyday.player)
    if not defer_poses:
        present(dt)

# Paths, collision bodies and event timers run at the fixed physics rate.
# Present each skeleton once after the last tick of a displayed frame.
func present(dt: float) -> void:
    var eye:=_camera.global_position
    var trailing:bool=everyday.on_foot and _camera.get("mode")!=2
    var wet: bool=everyday.rain>.01 and _district is Node and "sectors" in _district
    for p in people:
        var drops:=Indoor.rain(_district.sectors,p.global_position,everyday.rain) if wet else everyday.rain
        p.sheltered=wet and drops<everyday.rain*.13
        p.animate(dt,drops)
        p.clear_lens(eye,trailing)
