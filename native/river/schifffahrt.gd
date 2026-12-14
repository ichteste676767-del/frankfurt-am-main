extends Node3D
## Nine named craft share four original hulls, the Main's incident waves
## and a surveyed, closed two-way fairway. +Z points toward the stem.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const River=preload("res://river/main.gd")
const Mixer=preload("res://klang/mischung.gd")
const Contact=preload("res://river/schifffahrt_kontakt.gd")
const Signals=preload("res://river/schifffahrt_klang.gd")
const FINE=preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT:="res://content/schifffahrt/"
const WASH_SLOTS:=4
const HISTORY_STEP:=.2
const HISTORY:=23

class Ship:
    var hull: AnimatableBody3D
    var model: Node3D
    var length: float
    var beam: float
    var station: float
    var rate: float
    var speed: float
    var power: float
    var target: float
    var yield_now:=false
    var centre:=Vector2.ZERO
    var heading:=Vector2.RIGHT
    var trim:=Vector3.ZERO
    var trace:=PackedFloat64Array()
    var cursor:=0
    var elapsed:=.0
    var outline: PackedVector2Array
    var passengers: MeshInstance3D
    var look:=Vector4.ZERO
    var recoil:=Vector3.ZERO
    var rate_recoil:=Vector3.ZERO
    var hold:=.0
    var warning:=.0
    var attention:=.0

var _ships: Array[Ship]=[]
var bodies: Array[RID]=[]
var _moored: Array[Contact.Mooring]=[]
# The passenger launch occupies either berth. Its landing, ramp and rails
# remain ordinary shore colliders. Only the rub rail joins MONA's sweep.
var visitor: Contact.Mooring
var _mona:=PackedVector2Array(Contact.MONA)
var motor_axis:=Vector2.ZERO
var _river: River
var _paint:=ShaderMaterial.new()
var _glass:=ShaderMaterial.new()
var _frames:=PackedVector4Array()
var _limits:=PackedFloat32Array()
var _length: float
var _spacing: float
var _time:=.0
var _last:=Vector2.INF
var _velocity:=Vector2.ZERO
var _poses:=PackedVector4Array()
var _powers:=PackedVector4Array()
var _trails:=PackedVector4Array()
var _near: Array[Ship]=[]
var _distances:=PackedFloat32Array()
var _active:=0
var _climate:=Vector3.INF
var _mix: Mixer
var _signals: Signals
var _calling: Ship
var _audible: Ship
var _listener:=Vector3.INF
var _pitch:=1.
const DIESEL:="binnenschiff"

func setup() -> void:
    if not _ships.is_empty():
        return
    _river=get_node_or_null("../river") as River
    var data:=Pack.new(River.EAST_TRACK if River.extended_course else ROOT+"kurs.bin")
    _frames=data.next()
    _limits=data.next()
    _length=data.header.length
    _spacing=data.header.step
    assert(data.done() and _frames.size()==_limits.size())
    _poses.resize(WASH_SLOTS)
    _powers.resize(WASH_SLOTS)
    _trails.resize(WASH_SLOTS)
    _near.resize(WASH_SLOTS)
    _distances.resize(WASH_SLOTS)
    _paint.shader=preload("res://river/schifffahrt.gdshader")
    _glass.shader=preload("res://river/schifffahrt_glas.gdshader")
    _paint.set_shader_parameter("register_map",Pack.texture(ROOT+"register.png"))
    _paint.set_shader_parameter("passengers",Pack.texture(ROOT+"reisende.webp"))
    var grain: Texture2D=_river._water.get_shader_parameter("froth") if _river and _river._water else Pack.texture("res://content/river/foam.png")
    _paint.set_shader_parameter("grain",grain)
    _glass.set_shader_parameter("grain",grain)
    var models: Dictionary={}
    for record: Dictionary in data.header.ships:
        if not models.has(record.model):
            models[record.model]=_build(record.model)
        _launch(record,models[record.model])
    _climate=Vector3(.0,1.,.0)

# The city's existing exterior bus owns pause, master volume and underwater
# filtering. One spatial voice serves the nearest passing boat.
func bind_audio(mix: Mixer) -> void:
    if not is_instance_valid(mix) or not mix.sounds.has("motor"):
        return
    if _mix!=mix:
        if _signals:
            _signals.release()
        _signals=Signals.new(mix)
    _mix=mix
    if _mix.layers.has(DIESEL):
        return
    var engine:=AudioStreamWAV.new()
    engine.format=AudioStreamWAV.FORMAT_16_BITS
    engine.mix_rate=16000
    engine.data=FileAccess.get_file_as_bytes(ROOT+"diesel.pcm")
    engine.loop_mode=AudioStreamWAV.LOOP_FORWARD
    engine.loop_end=engine.data.size()>>1
    _mix.stream_layer(DIESEL,engine,true)

func _engine(dt: float,cam: Vector3,rain: float) -> void:
    if dt<=.0 or not is_instance_valid(_mix):
        return
    if _calling and _signals.horn.playing:
        _signals.horn.global_position=_calling.hull.position+Vector3.UP*1.7
    else:
        _calling=null
    var move:=cam-_listener
    _listener=cam
    var nearest: Ship
    var best:=92.*92.
    for s in _ships:
        var dist:=s.hull.position.distance_squared_to(cam)
        if s==_audible:
            dist*=.77
        if dist<best:
            best=dist
            nearest=s
    if _audible!=nearest:
        if _audible and _mix.layers[DIESEL].playing:
            _mix.fade(DIESEL,.0,1.-exp(-dt*15.),_pitch)
            return
        _audible=nearest
    if not _audible:
        return
    var z:=nearest.hull.basis.z
    var position:=nearest.hull.position-z*(nearest.length*.28)+Vector3.UP*.46
    var offset:=position-cam
    var distance:=offset.length()
    var ear:=move/dt if move.length_squared()<1160.*dt*dt else Vector3.ZERO
    var radial:=offset.normalized().dot(z*nearest.speed-ear)
    var doppler:=343./(343.+radial)
    # A skipper backing the screw after a strike loads the diesel even
    # as speed over ground falls. The prop wash uses the same order.
    var load:=maxf(smoothstep(.0,5.6,nearest.speed),_astern(nearest))
    var rpm:=lerpf(1.13,.77,smoothstep(8.,18.,nearest.length))+.207*load
    var fade:=(1.-smoothstep(54.,92.,distance))/(1.+.037*distance+.0011*distance*distance)
    var gain:=fade*(.031+.072*load)*(1.-rain*.18)
    _pitch=lerpf(_pitch,rpm*doppler,1.-exp(-dt*7.))
    _mix.fade(DIESEL,gain,1.-exp(-dt*6.4),_pitch,position)

func _build(key: String) -> Dictionary:
    var data:=Pack.new(ROOT+key+".area")
    var info:=data.header
    for part: Dictionary in info.surfaces:
        var mesh:=Props.mesh(data,part)
        mesh.surface_set_material(0,_glass if part.key=="Scheiben" else _paint)
        part.mesh=mesh
    assert(data.done())
    # A tapered convex hull, deep enough for the swimming capsule. The roof
    # sits well below the bridge surface. No lane or wake gets a collider.
    var p:=PackedVector3Array()
    var outline:=Contact.polygon(info.waterline)
    for rim in outline:
        p.append(Vector3(rim.x,-1.34,rim.y))
        p.append(Vector3(rim.x,info.deck,rim.y))
        p.append(Vector3(rim.x*.74,2.026,rim.y*.63))
    var shape:=ConvexPolygonShape3D.new()
    shape.points=p
    info.shape=shape
    info.outline=outline
    return info

func _launch(record: Dictionary,info: Dictionary) -> void:
    var s:=Ship.new()
    s.beam=info.beam
    s.length=info.length
    s.outline=info.outline
    s.rate=record.rate
    s.station=record.station
    s.speed=_limit(s.station)*s.rate
    s.target=s.speed
    s.power=clampf(s.speed*.19,.0,1.)
    s.trace.resize(HISTORY)
    for k in HISTORY:
        s.trace[k]=s.station-s.speed*HISTORY_STEP*k
    s.hull=AnimatableBody3D.new()
    s.hull.name=record.name
    s.hull.sync_to_physics=false
    s.hull.collision_layer=1
    s.hull.collision_mask=0
    var collision:=CollisionShape3D.new()
    collision.shape=info.shape
    s.hull.add_child(collision)
    s.model=Node3D.new()
    s.model.name="Schiff"
    s.hull.add_child(s.model)
    var col:=Color.hex((int(record.color)<<8)|255).srgb_to_linear()
    var mark:=Vector4(col.r,col.g,col.b,record.row)
    for part: Dictionary in info.surfaces:
        var item:=MeshInstance3D.new()
        item.name=part.key
        item.mesh=part.mesh
        if part.key=="Aufbauten":
            s.passengers=item
        if part.key!="Scheiben":
            item.set_instance_shader_parameter("ship",mark)
        if part.distance>0.:
            var far: float=part.distance*.86
            item.set_instance_shader_parameter("detail_range",Vector2(far*.68,far))
            item.visibility_range_end=part.distance
            item.visibility_range_end_margin=part.distance*.067
            item.layers=FINE
        if not part.shadow:
            item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        s.model.add_child(item)
    _ships.append(s)
    bodies.append(s.hull.get_rid())
    _move(s)
    add_child(s.hull)

func _frame(at: float) -> Vector4:
    var slot:=fposmod(at,_length)/_spacing
    var i:=floori(slot)%_frames.size()
    return _frames[i].lerp(_frames[(i+1)%_frames.size()],slot-floorf(slot))

func _limit(at: float) -> float:
    return _limits[floori(fposmod(at,_length)/_spacing)%_limits.size()]

func _move(s: Ship) -> void:
    var f:=_frame(s.station)
    s.centre=Vector2(f.x,f.y)
    s.heading=Vector2(f.z,f.w).normalized()
    var z:=Vector3(s.heading.x,.0,s.heading.y)
    var x:=Vector3(z.z,.0,-z.x)
    s.hull.transform=Transform3D(Basis(x,Vector3.UP,z),Vector3(f.x,River.LEVEL,f.y))

func bind_quay(park: Node3D) -> void:
    if not park or not _moored.is_empty():
        return
    for key in ["mainperle","hafen","ruderclub"]:
        var area:=park.get_node_or_null(key)
        if not area:
            continue
        for body in area.get_children():
            if not body is StaticBody3D or body.get_child_count()!=1:
                continue
            var shape:=body.get_child(0) as CollisionShape3D
            if not shape or not shape.shape is ConcavePolygonShape3D:
                continue
            var cruise: bool=key=="mainperle"
            var boats:=Contact.moorings(shape,"Mainperle" if cruise else "Beiboot")
            if boats.size()==(1 if cruise else 2):
                bodies.append(body.get_rid())
                _moored.append_array(boats)

func sweep(start: Vector3,dest: Vector3,yaw: float,dt: float) -> Contact.Hit:
    var p:=Vector2(start.x,start.z)
    var travel:=Vector2(dest.x,dest.z)-p
    var reach:=travel.length()+3.4
    var axis:=Vector2(sin(yaw),cos(yaw))
    var nearest: Contact.Hit
    for i in _ships.size():
        var s:=_ships[i]
        var max_reach:=.5*s.length+.6+reach+s.speed*dt
        if s.centre.distance_squared_to(p)>max_reach*max_reach:
            continue
        var ship:=Contact.frame(s.heading)*s.outline
        var boat:=Contact.frame(axis,p-s.centre)*_mona
        var velocity:=s.heading*s.speed
        var hit:=Contact.sweep(ship,boat,travel-velocity*dt)
        if not hit or (nearest and hit.fraction>=nearest.fraction):
            continue
        hit.velocity=velocity
        hit.point+=s.centre+velocity*dt*hit.fraction
        hit.index=i
        hit.title=s.hull.name
        nearest=hit
    for j in _moored.size()+(1 if visitor else 0):
        var m:=_moored[j] if j<_moored.size() else visitor
        var max_reach:=m.radius+reach
        if m.centre.distance_squared_to(p)>max_reach*max_reach:
            continue
        var boat:=Contact.frame(axis,p-m.centre)*_mona
        var hit:=Contact.sweep(m.outline,boat,travel)
        if not hit or (nearest and hit.fraction>=nearest.fraction):
            continue
        hit.point+=m.centre
        hit.title=m.title
        nearest=hit
    return nearest

# Push the ship away from contact, then let its skipper brake on course.
func impact(hit: Contact.Hit,closing: float,slip: float) -> void:
    if is_instance_valid(_mix):
        _signals.impact(Vector3(hit.point.x,River.LEVEL+.48,hit.point.y),closing,slip)
    if hit.index<0:
        return
    var s:=_ships[hit.index]
    var scale:=clampf(12./s.length,.6,1.3)
    var severity:=smoothstep(2.,16.,closing)
    var impulse:=-hit.normal*scale*(.18+.82*severity)
    var push:=impulse.dot(s.heading)
    var side:=impulse.cross(s.heading)
    s.rate_recoil+=Vector3(side*.34,push*.38,side*.43)
    s.rate_recoil=s.rate_recoil.limit_length(1.35)
    s.speed=clampf(s.speed+push*1.14-.46*severity,.0,6.65)
    s.hold=maxf(s.hold,.16+3.34*severity)
    s.attention=3.1
    s.look.w=maxf(s.look.w,.35+.65*severity)
    if s.warning<=.0:
        _warn(s)

func _astern(s: Ship) -> float:
    return .84*smoothstep(.91,2.44,s.hold)

func _buoyancy(s: Ship,distance2: float,dt: float) -> void:
    if distance2>12544. or not _river:
        if s.trim!=Vector3.ZERO:
            s.trim=Vector3.ZERO
            s.model.transform=Transform3D.IDENTITY
        return
    var forward:=s.hull.basis.z
    var plane:=_river.hull_plane(s.hull.position,forward,s.length,s.beam)
    var normal:=Vector3(plane.x,plane.y,plane.z)
    # Bound the vertical excursion at the bow and rail as well as amidships.
    # This leaves a measured gap under the three low bridges in all weather.
    var factor:=1.-smoothstep(57.,108.,sqrt(distance2))
    var lift:=clampf(plane.w-River.LEVEL,-.064,.064)
    var rise:=.00088*s.speed
    var pitch:=clampf(rise-normal.dot(forward),-.116/s.length,.116/s.length)
    var roll:=clampf(-normal.dot(s.hull.basis.x),-.087/s.beam,.087/s.beam)
    s.trim=s.trim.lerp(Vector3(pitch,lift,roll)*factor,1.-exp(-dt*5.72))
    # Keep recoil *inside* the same surveyed roll/pitch envelope. The
    # 2.53 m air draft and the horizontal reserves in schifffahrt-pruefung
    # include flags and interpolation. A raised antenna also moves sideways.
    var heel:=clampf(s.trim.z-s.recoil.z,-.087/s.beam,.087/s.beam)
    var sway:=.091-2.4*absf(heel)
    var surge:=.075-2.4*absf(s.trim.x)
    var shift:=Vector3(clampf(s.recoil.x,-sway,sway),s.trim.y,clampf(s.recoil.y,-surge,surge))
    var rotation:=Basis(Vector3.RIGHT,-s.trim.x)*Basis(Vector3.BACK,heel)
    s.model.transform=Transform3D(rotation,shift)

func _reaction(s: Ship,person: Vector2,dt: float) -> void:
    s.warning=maxf(.0,s.warning-dt)
    s.hold=maxf(.0,s.hold-dt)
    if s.recoil!=Vector3.ZERO or s.rate_recoil!=Vector3.ZERO:
        s.rate_recoil-=(s.recoil*23.+s.rate_recoil*3.13)*dt
        s.recoil+=s.rate_recoil*dt
        if s.recoil.length_squared()+s.rate_recoil.length_squared()<.000001:
            s.recoil=Vector3.ZERO
            s.rate_recoil=Vector3.ZERO
    if s.attention<=.0:
        return
    s.attention=maxf(.0,s.attention-dt)
    var local:=person-s.centre
    var weight:=smoothstep(.0,.82,s.attention)*(1.-smoothstep(15.,36.,local.length()))
    s.look.x=local.cross(s.heading)
    s.look.y=local.dot(s.heading)
    s.look.z=lerpf(s.look.z,weight,1.-exp(-dt*7.5))
    s.look.w*=exp(-dt*3.3)
    if s.attention==.0:
        s.look=Vector4.ZERO
    s.passengers.set_instance_shader_parameter("incident",s.look)

# MONA can run gunwale-to-gunwale or slip past the stern. Only brake for
# a closing course. Check long enough ahead to stop for a stalled engine.
func _watch(s: Ship,delta: Vector2) -> void:
    if delta.length_squared()>3025.:
        return
    var ship:=Contact.frame(s.heading)*s.outline
    var boat:=Contact.frame(motor_axis,delta)*_mona
    var relative:=_velocity-s.heading*s.speed
    if delta.length_squared()<529. and relative.length_squared()>64.:
        # A fast but safe pass catches a few passengers' eyes too. Reserve
        # the full turn, evasive action and horn for a closing course.
        s.attention=maxf(s.attention,.45)
    var time:=2.15 if _velocity.length_squared()>4. else 4.65
    var hit:=Contact.sweep(ship,boat,relative*time)
    if hit:
        var eta:=hit.fraction*time
        if eta<1.6 and relative.length_squared()>10.:
            s.attention=maxf(s.attention,1.9)
            if s.warning<=.0:
                _warn(s)
        if delta.dot(s.heading)>-.32*s.length:
            s.target=.0
    # A stationary obstruction needs extra allowance on a bend. A boat
    # drifting clear beside us must not hold up an entire convoy.
    if _velocity.length_squared()<4. and delta.dot(s.heading)>.0:
        var ahead:=_frame(s.station+s.speed*1.75)
        var gap:=delta+s.centre-Vector2(ahead.x,ahead.y)
        if absf(gap.cross(Vector2(ahead.z,ahead.w)))<s.beam*.5+3.46 and gap.length()<s.length*.5+5.:
            s.target=.0
    if delta.length_squared()<210. and s.speed>.0:
        # Last guard before the traffic update, including reboarding.
        var next:=Contact.sweep(ship,boat,-s.heading*(s.speed*.1+.09))
        if next and next.normal.dot(s.heading)>.23 and next.normal.dot(relative)<.0:
            s.yield_now=true
            s.target=.0

func _warn(s: Ship) -> void:
    s.warning=6.5
    if is_instance_valid(_mix):
        _signals.warn(s.hull.position+Vector3.UP*1.7,s.length)
        _calling=s

func _give_way(s: Ship,person: Vector2,radius: float) -> void:
    var delta:=person-s.centre
    if delta.length_squared()>16384.:
        return
    if radius>2. and motor_axis!=Vector2.ZERO:
        _watch(s,delta)
        return
    var along:=delta.dot(s.heading)
    var across:=absf(delta.cross(s.heading))
    var end:=s.length*.5+radius+1.62
    var edge:=s.beam*.5+radius+.93
    # No vessel may advance into the immediate safety margin, even when the
    # player stops or boards beside it. Leave an overtaking boat a clear exit.
    if along< -end:
        return
    if along<end and across<edge:
        s.yield_now=true
        s.target=.0
        return
    if across<edge+.72 and along>0.:
        s.target=minf(s.target,sqrt(2.31*maxf(.0,along-end-1.34)))
    # Relative closest approach. Evaluate at the curved future position on
    # the channel, so the end loops also give way to a stationary swimmer.
    var relative:=_velocity-s.heading*s.speed
    var time:=clampf(-delta.dot(relative)/maxf(relative.length_squared(),.01),.0,4.37)
    if time<.035:
        return
    var future:=_frame(s.station+s.speed*time)
    var apart:=person+_velocity*time-Vector2(future.x,future.y)
    var direction:=Vector2(future.z,future.w)
    if absf(apart.dot(direction))<end+.74 and absf(apart.cross(direction))<edge+.65:
        s.target=.0

func _navigate(dt: float,person: Vector2,radius: float) -> void:
    for i in _ships.size():
        var s:=_ships[i]
        var next:=_ships[(i+1)%_ships.size()]
        var prev:=_ships[i-1]
        var ahead:=fposmod(next.station-s.station,_length)
        var astern:=fposmod(s.station-prev.station,_length)
        # Gently spread a queue after a hold. Faster launches do not bunch
        # up behind a lighter after the first circuit.
        var balance:=clampf((ahead-astern)*.00153,-.85,.85)
        s.target=(_limit(s.station)*s.rate+balance)*smoothstep(32.,136.,ahead)
        s.yield_now=false
        if radius>0.:
            _give_way(s,person,radius)
        if s.hold>.0:
            s.target=.0
        _reaction(s,person,dt)
    for s in _ships:
        var braking:=2.46 if s.target<.1 else 1.27
        s.speed=.0 if s.yield_now else move_toward(s.speed,s.target,dt*(braking if s.speed>s.target else .61))
        s.station+=s.speed*dt
        _move(s)
        # Keep a time history in arc metres, not transform copies. Stations
        # remain unwrapped so even the stern clears the start of the loop.
        s.elapsed+=dt
        while s.elapsed>=HISTORY_STEP:
            s.elapsed-=HISTORY_STEP
            s.cursor=(s.cursor+HISTORY-1)%HISTORY
            s.trace[s.cursor]=s.station-s.speed*s.elapsed
        var propeller:=maxf(_astern(s),clampf(s.speed*.19,.0,1.))
        s.power=lerpf(s.power,propeller,1.-exp(-dt*1.12))

func _stern(s: Ship,age: float) -> Vector2:
    var slot:=(age-s.elapsed)/HISTORY_STEP
    var i:=floori(slot)
    var at:=lerpf(s.trace[(s.cursor+i)%HISTORY],s.trace[(s.cursor+i+1)%HISTORY],slot-i)
    var f:=_frame(at)
    var axis:=Vector2(f.z,f.w)
    var stern:=Vector2(f.x,f.y)-axis*(s.length*.445)
    var current:=_river.current_at(Vector3(stern.x,River.LEVEL,stern.y)) if _river else Vector3.ZERO
    return stern+Vector2(current.x,current.z)*age

func _wash(s: Ship,k: int) -> void:
    var a:=_stern(s,1.8)
    var b:=_stern(s,4.2)
    _poses[k]=Vector4(s.centre.x,s.centre.y,s.heading.x,s.heading.y)
    _powers[k]=Vector4(s.length*.5,s.beam*.5,clampf(s.speed*.18,.0,1.),s.power)
    _trails[k]=Vector4(a.x,a.y,b.x,b.y)

# Ride the two advected sections already sent to schifffahrt_wasser. The
# closest point can be on the older leg when the ship is turning or braking.
func _wash_height(p: Vector2,k: int) -> float:
    var ship:=_poses[k]
    var drive:=_powers[k]
    var axis:=Vector2(ship.z,ship.w)
    var centre:=Vector2(ship.x,ship.y)
    var delta:=p-centre
    var along:=delta.dot(axis)
    if along>-.48*drive.x:
        var bow:=drive.x-along
        var side:=absf(delta.cross(axis))
        if side>drive.y+4. or bow<-.41 or bow>1.37*drive.x:
            return .0
        var width:=drive.y*(.14+.87*smoothstep(.0,.82*drive.x,bow+.28))
        var off:=side-width-.087*bow
        var envelope:=smoothstep(-.41,.4,bow)*(1.-smoothstep(.34*drive.x,1.37*drive.x,bow))
        return .084*drive.z*exp(-off*off*6.51)*envelope
    if drive.w<.002:
        return .0
    var trail:=_trails[k]
    var stern:=centre-axis*(drive.x*.89)
    var middle:=Vector2(trail.x,trail.y)
    var first:=middle-stern
    var last:=Vector2(trail.z,trail.w)-middle
    var s:=clampf(first.dot(p-stern)/maxf(.001,first.length_squared()),.0,1.)
    var t:=clampf(last.dot(p-middle)/maxf(.001,last.length_squared()),.0,1.)
    var a:=(p-stern-s*first).length_squared()
    var b:=(p-middle-t*last).length_squared()
    var age:=.43*s if a<b else .43+.57*t
    var edge:=sqrt(minf(a,b))-drive.y*(1.07+.45*age)-4.32*age
    if absf(edge)>3. or age>=1.:
        return .0
    var energy:=drive.w*(1.-smoothstep(.15,1.,age))*smoothstep(-.44,1.4,-along-.9*drive.x)
    return .176*energy*exp(-.82*edge*edge)*cos(3.*edge)*smoothstep(.0,.13,age)

# Five points on MONA's waterplane, yielding bow slope, height and heel.
func wash_plane(centre: Vector3,forward: Vector3) -> Vector3:
    var p:=Vector2(centre.x,centre.z)
    var f:=Vector2(forward.x,forward.z)
    var right:=f.orthogonal()*.86
    var change:=Vector3.ZERO
    for k in _active:
        var ship:=_poses[k]
        var delta:=p-Vector2(ship.x,ship.y)
        if delta.length_squared()>1764. or delta.dot(Vector2(ship.z,ship.w))>_powers[k].x+2.5:
            continue
        var a:=_wash_height(p+f*1.94,k)
        var b:=_wash_height(p-f*1.94,k)
        var c:=_wash_height(p+right,k)
        var d:=_wash_height(p-right,k)
        var h:=(a+b+c+d+_wash_height(p,k)*2.)/6.
        change+=Vector3((a-b)/3.88,h,(c-d)/1.72)
    return change

func tick(dt: float,cam: Vector3,player: Vector3,rain: float,daylight: float) -> void:
    if _ships.is_empty():
        return
    var delta:=maxf(.0,dt)
    var person:=Vector2(player.x,player.z)
    var radius:=.0
    if player.y< -1.46 and player.y> -8.:
        radius=3.37 if player.y> -4.63 else .51
    if delta>.0:
        var change:=person-_last
        if change.length_squared()<835.*delta*delta:
            _velocity=_velocity.lerp(change/delta,1.-exp(-delta*12.))
        else:
            _velocity=Vector2.ZERO
        _last=person
        _time+=delta
        while delta>.0:
            var step:=minf(delta,.1)
            _navigate(step,person,radius)
            delta-=step
    var view:=Vector2(cam.x,cam.z)
    var count:=0
    for s in _ships:
        var d:=view.distance_squared_to(s.centre)
        _buoyancy(s,d,maxf(.0,dt))
        if d>=65025.:
            continue
        # A long stop can produce a queue. Always keep the closest hulls,
        # independent of the order in which the boats entered the bend.
        var k:=count
        if count<WASH_SLOTS:
            count+=1
        else:
            k=0
            for j in range(1,WASH_SLOTS):
                if _distances[j]>_distances[k]:
                    k=j
            if d>=_distances[k]:
                continue
        _near[k]=s
        _distances[k]=d
    if _river and _river._water:
        if count>0:
            for i in count:
                _wash(_near[i],i)
            _river._water.set_shader_parameter("service_hulls",_poses)
            _river._water.set_shader_parameter("service_drive",_powers)
            _river._water.set_shader_parameter("service_trails",_trails)
        if count!=_active:
            _river._water.set_shader_parameter("service_count",count)
            _active=count
    var state:=Vector3(rain,daylight,_time)
    if state!=_climate:
        _paint.set_shader_parameter("weather",state)
        _glass.set_shader_parameter("weather",state)
        _climate=state
    _engine(dt,cam,rain)

func _exit_tree() -> void:
    if _signals:
        _signals.release()
    if is_instance_valid(_mix) and _mix.layers.has(DIESEL):
        _mix.fade(DIESEL,.0,1.)
    if is_instance_valid(_river) and _river._water and _active>0:
        _river._water.set_shader_parameter("service_count",0)

