extends Node3D
## Public host interface. Step once after pedestrians and traffic. No
## reference to the player bike, its inputs, audio bus or any save data.
signal bell(at:Vector3)
const Path=preload("res://rad/stadt/weg.gd")
const Ride=preload("res://rad/stadt/fahrt.gd")
const Rider=preload("res://rad/stadt/fahrer.gd")
const Care=preload("res://rad/stadt/ruecksicht.gd")
# [initial distance along route, free speed in m/s]. The station crossing
# is single file. The longer, broader river approaches have faster traffic.
const JOURNEYS:=[
    [[91,4.35],[196,4.79],[341,4.13],[466,5.21]],
    [[46,5.71],[214,4.49],[331,4.32],[531,5.17],[732,5.84],[841,4.78],[1061,5.13],[1213,5.82],[1394,4.44]],
    [[33,3.98],[138,3.42],[336,3.79],[536,4.34],[702,3.46],[895,4.09],[1038,3.64]],
    [[3,3.74],[127,3.19],[266,3.33],[409,3.57]],
    [[-12,3.81],[157,3.12]],
    [[69,3.04],[337,3.31]]]
var paths:Array[Path]=[]
var rides:Array[Ride]=[]
var actors:Array[Rider]=[]
var care:=Care.new()
var visuals:=true
var _camera:Camera3D
var _player:Node3D
var _sky
var _cooldown:=.0
var _near:Array[Ride]=[]
var _frame:=0
var _last:=Vector2.INF

func setup(game) -> void:
    if not rides.is_empty(): return
    _camera=game.camera
    _player=game.player
    _sky=game.city.weather
    care.setup(game)
    for i in JOURNEYS.size():
        var path:=Path.new(i,game.leben.ways)
        paths.append(path)
        for journey in JOURNEYS[i]:
            var r:=Ride.new(rides.size()+1,path,journey[0],journey[1])
            rides.append(r)
            actors.append(null)

## Keep references to the public stand handles, including relocated bikes.
func parking(stands:Array) -> void:
    care.stands=stands

## Optional signal from the player's own bell. An approaching cyclist
## acknowledges the sound, slows the pass and keeps right if there is room.
func ring(at:Vector3) -> void:
    var source:=Vector2(at.x,at.z)
    for r in rides:
        if r.at.distance_squared_to(source)<15.*15.:
            r.heard=2.58
            r.attention(source,.87)
            r.interval=.0
    _cooldown=maxf(_cooldown,3.)

func tick(dt:float,eye:Vector3,player:Vector3) -> void:
    if rides.is_empty(): return
    var cam:=Vector2(eye.x,eye.z)
    var forward:Vector3=-_camera.global_basis.z
    var f:=Vector2(forward.x,forward.z)
    var movement:Vector3=_player.velocity if _player is CharacterBody3D else Vector3.ZERO
    var night:float=_sky.street_lights
    var rain:float=_sky.rain
    dt=minf(.25,dt)
    care.observe(dt,cam,player,movement)
    _cooldown=maxf(.0,_cooldown-dt)
    _near.clear()
    _frame+=1
    for r in rides:
        var d:=r.at.distance_squared_to(cam)+eye.y*eye.y
        if d<117.*117.:
            r.distance=sqrt(d)
            _near.append(r)
        else:
            if r.on_stage:
                r.on_stage=false
                actors[r.uid-1].park()
            # Distant riders keep travelling at reduced frequency. Return
            # to the middle of the surveyed path before the next bend.
            r.pose_time+=dt
            if r.pose_time>=.22 or ((_frame+r.uid)%12==0 and r.pose_time>.0):
                r.want=.0
                r.limit=INF
                r.interval=.0
                if r.route.id>=Path.WACHE:
                    care.crossing(r,rides)
                while r.pose_time>.25:
                    r.ride(.15)
                    r.pose_time-=.15
                r.ride(r.pose_time)
                r.pose_time=.0
    if cam.distance_squared_to(_last)>56.*56.:
        for r in _near:
            if not r.on_stage and r.distance<80.:
                care.arrival(r,_near)
    _last=cam
    for r in _near:
        r.wet=rain
        r.interval-=dt
        if r.interval<=.0:
            var warning:=care.plan(r,_near)
            if warning and _cooldown<=.0 and dt>.0:
                bell.emit(Vector3(r.at.x,1.06,r.at.y))
                _cooldown=4.78
            r.interval=(.081 if r.distance<26. else .14 if r.distance<60. else .23)+.0023*(r.uid%6)
        var remaining:=dt+r.pose_time
        r.pose_time=.0
        while remaining>.000001:
            var step:=minf(.042,remaining)
            r.ride(step)
            remaining-=step
        if not visuals:
            continue
        var near:=r.at.distance_squared_to(care.player)<5.4*5.4
        var seen:=r.distance<106. and (r.distance<10. or f.dot(r.at-cam)>-.12*r.distance)
        var actor:=actors[r.uid-1]
        if not actor:
            if not (near or seen): continue
            actor=Rider.new()
            add_child(actor)
            actor.setup(r)
            actors[r.uid-1]=actor
        r.on_stage=true
        actor.proximity.share(r,care.crowd.people)
        actor.present(r,dt,night,seen,near)
