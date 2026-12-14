extends RefCounted
## Forecast the swept crossing using the traffic's actual footprint and
## the Line 16 director. Advisory only. A dispatch rider keeps the bars.
const Roads=preload("res://rad/post/wege.gd")
var message:=""
var gap:=INF
var _refresh:=.0
var _linger:=.0

func reset() -> void:
    message=""
    gap=INF
    _refresh=.0
    _linger=.0

func _car(game,p:Vector3,f:Vector3,v:float) -> float:
    var stop:=INF
    for car in game.verkehr.nearby(p,32.):
        if not car.route or absf(car.position.y-p.y)>1.45: continue
        if absf(f.dot(car.forward))>.79: continue
        var distance:Vector3=p-car.position
        var nose:float=absf(distance.dot(car.forward))-car.half_length
        if nose>maxf(.0,car.speed)*2.1+1.6: continue
        if distance.dot(car.forward)<-car.half_length-.58: continue
        var across:=f.dot(car.left)
        var centre:float=-distance.dot(car.left)/across
        var enter:float=centre-(car.half_width+.36)/absf(across)
        if centre<.0 or enter>15.5: continue
        var predicted:float=distance.dot(car.forward)+f.dot(car.forward)*centre
        var early:=maxf(.0,(enter-.8)/maxf(2.6,v))
        var late:=maxf(early+.38,(2.*centre-enter)/maxf(4.,v))
        if predicted-car.speed*early < -car.half_length-.42: continue
        if predicted-car.speed*late > car.half_length+.69: continue
        stop=minf(stop,enter)
    return stop

func tick(game,dt:float,motion,aim:Vector2) -> void:
    _refresh-=dt
    if _refresh>.0: return
    _refresh=.092
    var p:Vector3=game.player.global_position
    var v:float=motion.speed
    var f:=Vector3(sin(motion.yaw),.0,cos(motion.yaw))
    var forward:=Roads.flat(f)
    if v<-.05 or forward.dot(Roads.flat(p).direction_to(aim))<.43:
        reset()
        return
    gap=_car(game,p,f,v)
    var tram=game.city.sectors.tram
    var rail:=false
    if tram.visible and p.x< -718. and p.x> -1080.:
        for i in range(1,16):
            if i>=gap: break
            if tram.blocks(Roads.flat(p)+forward*i,.46,clampf(i/maxf(v,3.),.0,1.56)):
                rail=true
                gap=i
                break
    if is_finite(gap):
        message="Linie 16   ·   S bremsen" if rail else "Querverkehr   ·   S bremsen"
        if v<.4:
            message="Linie 16   ·   Gleis freihalten" if rail else "Querverkehr   ·   Lücke abwarten"
        _linger=.32
    elif _linger>.0:
        _linger-=_refresh
    else:
        message=""
