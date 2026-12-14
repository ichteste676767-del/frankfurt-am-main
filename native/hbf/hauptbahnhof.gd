extends Node3D
## Frankfurt's terminus shares the street world, clock and physical space.
## Only the passenger's moving reference frame changes during an arrival.
const Plan=preload("res://hbf/lage.gd")
const View=preload("res://hbf/durchblick.gd")
const Seat=preload("res://hbf/sitzfahrt.gd")
const START:=-212.
const SECONDS:=22.
const ENTRY_SPEED:=10.1
const BRAKING:=2.*(SECONDS-(Plan.STOP-START)/ENTRY_SPEED)
const DELAY:=.67
const OPEN_TIME:=1.52
var game
var tor:=preload("res://hbf/tor.gd").new()
var hall:=preload("res://hbf/empfang.gd").new()
var tracks:=preload("res://hbf/gleishalle.gd").new()
var train:=preload("res://hbf/mainstern.gd").new()
var people:=preload("res://hbf/reisende.gd").new()
var echo:=preload("res://hbf/durchsage.gd").new()
var schalter:=preload("res://hbf/schalter.gd").new()
var ride:=Seat.new()
var cabin_open:=true
var speed:=.0
var opening:=1.
var travelled:=Plan.STOP-START
var inside:=false
var _moving:=false
var _clock:=.0
var _cue:=false
var _gates: Array[StaticBody3D]=[]
var _warmed:=false
var _walk:=false
var _shown:=false
var _outside:=false
var _sheltered:=false

func setup(owner_) -> void:
    name="Hauptbahnhof"
    game=owner_
    global_transform=Plan.FRAME
    ride.setup(game,self)
    game.departing.connect(reset)
    train.position=Vector3(Plan.STOP,.0,Plan.RAIL)
    if View.compatible():
        hall.forecourt=View.new()
        tracks.forecourt=View.new()
    for part in [tor,hall,tracks,train,people,echo,schalter]:
        part.name=part.get_script().resource_path.get_file().get_basename().capitalize()
        add_child(part)
        part.setup(game)
    for x: float in [-86.,-99.]:
        _guard(x)
    train.pose(1.,.0,travelled)
    _warmed=true
    refresh()

func _guard(x: float) -> void:
    var block:=StaticBody3D.new()
    var collider:=CollisionShape3D.new()
    var shape:=BoxShape3D.new()
    shape.size=Vector3(1.48,2.52,.083)
    collider.shape=shape
    block.add_child(collider)
    block.position=Vector3(x,2.13,2.117)
    block.collision_layer=0
    block.collision_mask=0
    _gates.append(block)
    add_child(block)

func _lock(on: bool) -> void:
    if cabin_open!=on:
        return
    cabin_open=not on
    for gate in _gates:
        gate.collision_layer=1 if on else 0

func refresh() -> void:
    if not _warmed: return
    # Warp resets the camera after this call. Start with the unabridged
    # room until the next live camera transform is available.
    _view(false)
    _shed(true)
    var q:=to_local(game.player.global_position)
    var near:=q.x<126. and q.x> -265. and absf(q.z)<106. and q.y<57.
    visible=near
    inside=Plan.covered(game.player.global_position)
    tor.tick(.0,q,game.city.weather.daylight,game.city.weather.rain)

func _view(outside: bool,sheltered:=false) -> void:
    if (_outside==outside and _sheltered==sheltered) or not hall.forecourt:
        return
    _outside=outside
    if sheltered!=_sheltered:
        _sheltered=sheltered
        people.shelter(sheltered)
        train.shelter(sheltered)
    hall.forecourt.select(outside,sheltered)
    tracks.forecourt.select(outside)

func _shed(shown: bool) -> void:
    if tracks.visible==shown:
        return
    tracks.visible=shown
    train.visible=shown

func reset() -> void:
    ride.stop()
    _moving=false
    _walk=false
    _cue=false
    _advance(SECONDS+DELAY+OPEN_TIME)
    train.reset_physics_interpolation()
    people.reset()
    echo.reset()
    schalter.reset()
    _shown=false

func arrive() -> bool:
    _clock=.0
    _moving=true
    _walk=true
    _advance(.0)
    train.reset_physics_interpolation()
    ride.take(11,true)
    echo.arrival()
    people.arrival()
    refresh()
    return true

func leave_train() -> void:
    if not _walk: return
    _walk=false
    _cue=true

func _advance(t: float) -> void:
    var left:=maxf(.0,SECONDS-t)
    speed=ENTRY_SPEED*clampf(left/BRAKING,.0,1.)
    var distance:=left*ENTRY_SPEED-ENTRY_SPEED*minf(BRAKING,left)*(.5 if left>BRAKING else 1.-.5*left/BRAKING)
    travelled=Plan.STOP-START-distance
    train.position.x=Plan.STOP-distance
    opening=smoothstep(SECONDS+DELAY,SECONDS+DELAY+OPEN_TIME,t)
    _lock(opening<.96)
    train.pose(opening,speed,travelled)
    _moving=t<SECONDS+DELAY+OPEN_TIME

func at_counter() -> bool:
    return schalter.active

func key(k: Key) -> bool:
    if schalter.active and k not in [KEY_F3,KEY_F11] and schalter.key(k):
        return true
    return ride.key(k)

func seat_requested() -> bool:
    if not inside or ride.active or at_counter() or game.player.state!="foot":
        return false
    var near:=ride.nearest()
    if near<0: return false
    ride.take(near,false)
    return true

func use() -> bool:
    if not inside or ride.active or game.player.state!="foot":
        return false
    return schalter.use() or seat_requested() or people.use()

func drive(dt: float,move: Vector2) -> void:
    if _moving:
        _clock+=dt
        _advance(_clock)
    ride.step(dt,move)

func tick(dt: float) -> void:
    var world: Vector3=game.player.global_position
    var p:=to_local(world)
    var near:=p.x<135. and p.x> -270. and absf(p.z)<110. and p.y<63.
    inside=Plan.covered(world)
    if not near:
        if _shown:
            people.reset()
            echo.reset()
            schalter.reset()
            _shown=false
        visible=false
        return
    if not _shown:
        visible=true
        _shown=true
    var eye:=to_local(game.camera.global_position)
    # Always return to the complete meshes *before* reaching a doorway.
    # The inset absorbs interpolation and provides hysteresis at each edge.
    var inset:=.0 if _outside else 1.
    var across:=eye.x>8.+inset and eye.x<90.-inset and absf(eye.z)<20.-inset \
            and eye.y>.59+.1*inset and eye.y<3.96-.1*inset
    # From behind the terminus the key light first hits the opaque city
    # shell. Keep every caster when the light can enter through the glass,
    # the player's light is on or the shoulder camera is near the doors.
    var covered: bool=across and not game.handlight.visible and game.city.weather.sun.global_basis.z.dot(global_basis.x)<-.03
    _view(across,covered)
    # A ray from the street has to pass both the outermost pane
    # (|z| < 12.42) and the far end of the ramp (|z| < 17 at x=-56).
    # Extend their common tangent by over a metre for interpolation.
    # The wet street's virtual camera has the same horizontal position.
    var past_corner:=eye.x>1.5 and eye.y<6. and absf(eye.z)>13.85+.54*eye.x
    _shed(not past_corner)
    var sun: float=game.city.weather.daylight
    var rain: float=game.city.weather.rain
    people.tick(dt,p,sun,rain)
    tor.tick(dt,p,sun,rain)
    echo.tick(dt,p,train.position.x,speed,opening,ride.active)
    hall.tick(dt,p,sun,rain)
    tracks.tick(dt,p,sun,rain)
    schalter.tick(dt,p,sun,rain)
    train.tick(dt,p-train.position,sun,rain)
    if _walk and not ride.active and p.z<1.53 and p.x> -235.:
        leave_train()
    if _cue:
        _cue=false
        if game.jobs.active<0 and game.nav.offer_stroll():
            game.nav.start_stroll()
            game.hud.notice("Zur Kaiserpassage und ins Gleis 13     I   Route aus",4.2)
    if inside and not ride.active:
        var seat:=ride.nearest()
        if seat>=0: game.prompt="Fensterplatz "+str(seat)+" · Hinsetzen"

func draw(d) -> void:
    ride.draw(d)
