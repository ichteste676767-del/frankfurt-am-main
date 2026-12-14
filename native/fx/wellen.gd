extends RefCounted
## Short disturbances of existing rainwater on the pavement. Contacts are
## measured at shoe bones, not a timer at the centre of a character.
const CAPACITY:=8
const MAX_AGE:=.614
var pulses:=PackedVector4Array()
var rows:=PackedVector4Array()
var occupied:={}
var previous:=Vector3.INF
var active:=false
var count:=0
var _head:=0
var _cleanup:=.0
var _seen:={}
var _tire_delay:=.0

func _init() -> void:
    pulses.resize(CAPACITY)
    rows.resize(CAPACITY)

func _hit(at: Vector3,speed: float) -> void:
    pulses[_head]=Vector4(at.x,at.z,.008,clampf(speed*.29,.37,1.52))
    _head=(_head+1)%CAPACITY
    count+=1

func _feet(avatar,point: Vector3,speed: float) -> void:
    if speed<.53 or not avatar.visible or absf(point.y)>.108:
        return
    var uid: int=avatar.get_instance_id()
    _seen[uid]=true
    var old: Vector2=occupied.get(uid,Vector2.ONE)
    var now:=Vector2.ZERO
    if avatar.hold and avatar.hold.weight>.45:
        now=avatar.hold.contacts
    else:
        for i in 2:
            var toe: Vector3=avatar.joint("LeftToeBase" if i==0 else "RightToeBase")
            now[i]=1.-smoothstep(.019,.084,toe.y-point.y)
    occupied[uid]=now
    for i in 2:
        if now[i]<.56 or old[i]>=.56:
            continue
        var ankle: Vector3=avatar.joint("LeftFoot" if i==0 else "RightFoot")
        var toe: Vector3=avatar.joint("LeftToeBase" if i==0 else "RightToeBase")
        if minf(ankle.y-.081,toe.y-.04)-point.y<.103:
            _hit(ankle.lerp(toe,.46),speed)

func _tires(w,dt: float) -> void:
    if not w or absf(w.speed)<1.9 or absf(w.position.y)>.17:
        _tire_delay=.0
        return
    _tire_delay-=dt
    if _tire_delay>.0:
        return
    _tire_delay=clampf(.827/absf(w.speed),.088,.21)
    for sign_ in [-1.,1.]:
        var at: Vector3=w.position-w.forward*(.51*w.wheelbase)+w.left*(sign_*(w.half_width-.153))
        _hit(at,absf(w.speed)*.74)

func update(dt: float,game) -> void:
    var g=game.city.sectors.boden
    var p: Vector3=game.player.global_position
    var enabled: bool=g.reflection_needed() and absf(p.y)<.81 and game.quality>0
    if not enabled or previous.distance_squared_to(p)>22.:
        occupied.clear()
        _seen.clear()
        if active:
            pulses.fill(Vector4.ZERO)
            rows.fill(Vector4.ZERO)
            g.set_ripples(rows)
        active=false
    previous=p
    if not enabled:
        return
    _cleanup+=dt
    if _cleanup>.37:
        for id in occupied.keys():
            if not _seen.has(id):
                occupied.erase(id)
        _seen.clear()
        _cleanup=.0
    for person in game.leben.people:
        if not person.down and person.global_position.distance_squared_to(p)<69.:
            _feet(person.avatar,person.global_position,person.velocity.length())
    if game.player.state=="foot" and game.player.is_on_floor():
        _feet(game.player.avatar,p,game.player.pace)
    _tires(game.fahren.car,dt)
    var any:=false
    for i in CAPACITY:
        var v:=pulses[i]
        if v.w<=.0:
            continue
        v.z+=dt
        if v.z>MAX_AGE:
            v.w=.0
            rows[i]=Vector4.ZERO
        else:
            any=true
            var fade:=1.-smoothstep(.052,MAX_AGE,v.z)
            rows[i]=Vector4(v.x,v.y,.036+v.z*(.68+.21*v.w),fade*v.w)
        pulses[i]=v
    if any or active:
        g.set_ripples(rows)
    active=any
