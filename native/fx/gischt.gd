extends MultiMeshInstance3D
## Each instance holds one short section of a tyre path in world coordinates.
## Its mesh spreads the emissions over that section. Old droplets keep their
## own trajectory through a turn, brake application or change of direction.
const Wagen=preload("res://verkehr/wagen.gd")
const Water=preload("res://klang/fahrt.gd")
const RATE:=[30.,30.,60.,60.]
const OTHER_RATE:=[15.,20.,30.,30.]
const OTHERS:=[1,2,4,6]
const REACH:=[17.,24.,32.,41.]
const LIFE:=.38
const PERIOD:=32.
const PHASE:=.41421356237
const LIMIT:=416 # Four wheels x .38 s x (60 + 6 x 30 Hz), including partial steps.
const MIST:=7
const DROPS:=21

class Track:
    var last: Transform3D
    var contacts:=PackedVector3Array()
    var wheels:=PackedVector3Array()
    var sampled:=PackedVector3Array()
    var ground:=Vector4.ONE
    var carry:=.0
    var seed:=.0
    func _init(car: Wagen) -> void:
        seed=fposmod(car.id*.61803398875,1.)
        for tyre: Array in car.meta.wheels:
            wheels.append(Vector3(tyre[0],.0,tyre[2]))
            sampled.append(Vector3.INF)
        contacts.resize(4)
        restart(car.pose)
    func restart(pose: Transform3D) -> void:
        last=pose
        carry=.0
        for i in 4:
            contacts[i]=pose*wheels[i]

# Retain a small CPU copy for compaction. Reading the GPU transforms back
# to close a hole in the draw would stall the render thread.
class Section:
    var pose:=Transform3D.IDENTITY
    var water:=Color.WHITE
    var motion:=Color.WHITE
    var end:=.0

var count:=0
var _sections: Array[Section]=[]
var _tracks: Dictionary={}
var _cars: Array[Wagen]=[]
var _sample:=Water.new()
var _driver: Wagen
var _quality:=-1
var _reach:=.0
var _clock:=.0
var _scan:=.0
var _eye:=Vector3.INF
var _velocity:=Vector3.ZERO
var _paint:=ShaderMaterial.new()
var _lamps:=PackedVector4Array()
var _axes:=PackedVector3Array()
var _disabled:=OS.get_environment("ASTRA_NO_SPRAY")=="1"

func _ready() -> void:
    hide()
    if _disabled:
        return
    _paint.shader=preload("res://fx/gischt.gdshader")
    _paint.render_priority=1
    _paint.set_shader_parameter("lifetime",LIFE)
    _paint.set_shader_parameter("period",PERIOD)
    _lamps.resize(3)
    _axes.resize(3)
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.use_colors=true
    multimesh.mesh=_bundle()
    multimesh.instance_count=LIMIT
    multimesh.visible_instance_count=0
    for i in LIMIT:
        _sections.append(Section.new())
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    # Exclude the street mirror and local reflection probe, as for rainfall.
    layers=1<<17
    extra_cull_margin=6.
    ignore_occlusion_culling=true

func _bundle() -> ArrayMesh:
    var vertices:=PackedVector3Array()
    var uv:=PackedVector2Array()
    var index:=PackedInt32Array()
    for i in MIST+DROPS:
        var mist:=i<MIST
        var span:=float(MIST if mist else DROPS)
        var slot:=float(i if mist else i-MIST)
        var start:=vertices.size()
        # UV.x is a stable per-drop seed, UV.y its stratum within the
        # swept segment. VERTEX.xy holds the corners of a single billboard.
        for p: Vector2 in [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.)]:
            vertices.append(Vector3(p.x,p.y,(1. if mist else -1.)/span))
            uv.append(Vector2(float(i+1),(slot+.5)/span))
        for k in [0,1,2,0,2,3]:
            index.append(start+k)
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=vertices
    arrays[Mesh.ARRAY_TEX_UV]=uv
    arrays[Mesh.ARRAY_INDEX]=index
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,_paint)
    return mesh

func reset() -> void:
    count=0
    _clock=.0
    _scan=.0
    _tracks.clear()
    _cars.clear()
    _driver=null
    _eye=Vector3.INF
    _velocity=Vector3.ZERO
    if multimesh:
        multimesh.visible_instance_count=0
    hide()

func _candidate(w: Wagen,forward: Vector3) -> void:
    if not w or w==_driver or absf(w.speed)<.85:
        return
    var delta:=w.position-_eye
    if delta.length_squared()<_reach*_reach and forward.dot(delta)>-4.:
        _cars.append(w)

func _nearer(a: Wagen,b: Wagen) -> bool:
    # Let existing emitters finish near the cut-off instead of switching
    # two cars back and forth every time their distances intersect.
    var da:=a.position.distance_squared_to(_eye)*(.81 if _tracks.has(a) else 1.)
    var db:=b.position.distance_squared_to(_eye)*(.81 if _tracks.has(b) else 1.)
    return da<db

func _select(game) -> void:
    _quality=game.quality
    _driver=game.fahren.car
    _reach=REACH[_quality]
    _cars.clear()
    var forward: Vector3=-game.camera.global_basis.z
    for w: Wagen in game.verkehr._visible:
        if w.route:
            _candidate(w,forward)
    _candidate(game.verkehr.patrol,forward)
    if _cars.size()>OTHERS[_quality]:
        _cars.sort_custom(_nearer)
        _cars.resize(OTHERS[_quality])
    if _driver:
        _cars.push_front(_driver)
    for w: Wagen in _tracks.keys():
        if not _cars.has(w):
            _tracks.erase(w)
    for w in _cars:
        if not _tracks.has(w):
            _tracks[w]=Track.new(w)
    _scan=.096

func _publish(i: int) -> void:
    var row:=_sections[i]
    multimesh.set_instance_transform(i,row.pose)
    multimesh.set_instance_color(i,row.water)
    multimesh.set_instance_custom_data(i,row.motion)

func _expire() -> void:
    var i:=count-1
    while i>=0:
        if _sections[i].end<=_clock:
            count-=1
            if count!=i:
                var empty:=_sections[i]
                _sections[i]=_sections[count]
                _sections[count]=empty
                _publish(i)
        i-=1

func _launch(a: Vector3,b: Vector3,outward: Vector3,up: Vector3,span: float,age: float,
        power: float,pool: float,tail: float,seed: float,leading: bool) -> void:
    var path:=b-a
    var speed:=path.length()/span
    if speed<.82 or speed>52. or count>=LIMIT:
        return
    var heading:=path.normalized()
    var across:=up.cross(heading).normalized()
    if across.length_squared()<.9:
        return
    var side:=signf(across.dot(outward))
    var slip:=clampf(heading.dot(outward),-.67,.67)
    var flow:=power*smoothstep(.82,7.8,speed)*(.66+.34*smoothstep(7.,28.,speed))
    flow*=1.+.42*absf(slip)+.55*maxf(.0,slip)
    if flow<.009:
        return
    var row:=_sections[count]
    row.pose=Transform3D(Basis(across,heading.cross(across),heading),a)
    row.water=Color(.5+.5*slip,tail,seed,pool)
    # Signs encode leading/trailing axle and the outward side even in reverse.
    row.motion=Color(fposmod(_clock-age,PERIOD),-span if leading else span,side*speed,flow)
    row.end=_clock-age+LIFE
    _publish(count)
    count+=1

func _surface(kind: String) -> float:
    match kind:
        "grass","gravel": return .0
        "cobble": return .64
        "sidewalk": return .76
    # The surface query returns "water" for the Main beneath a bridge.
    return 1.

func _sweep(dt: float,w: Wagen,ground,wet: float,rain: float,beam: float) -> void:
    var track: Track=_tracks[w]
    var speed:=absf(w.speed)
    if speed<.82 or w.position.y< -1.4 or w.position.distance_to(track.last.origin)>.38+dt*52.:
        track.restart(w.pose)
        return
    var driver:=w==_driver
    var span: float=1./(RATE[_quality] if driver else OTHER_RATE[_quality])
    var elapsed:=track.carry+dt
    var n:=floori((elapsed+.000001)/span)
    track.carry=maxf(.0,elapsed-n*span)
    if n==0:
        track.last=w.pose
        return
    var fade:=1.-smoothstep(.64*_reach,_reach,_eye.distance_to(w.position))
    var film: float=(.48*wet+.22*rain)*fade
    var stop:=.27*beam+(.73 if w.braking else .0)
    var up:=w.pose.basis.y
    for i in 4:
        var tyre:=track.wheels[i]
        var angle:=w.wheel_angle(tyre.x<.0) if i>=2 else .0
        var outward:=(w.left*cos(angle)-w.forward*sin(angle))*signf(tyre.x)
        var point:=w.pose*tyre
        var prior:=track.last*tyre
        # The player can straddle a kerb, with only one wheel on grass.
        # Traffic follows paved lanes. Avoid map queries for the entire fleet.
        if w.controlled and track.sampled[i].distance_squared_to(point)>.49:
            track.sampled[i]=point
            track.ground[i]=_surface(ground.surface_at(point))
        var a:=track.contacts[i]
        for j in n:
            var age:=maxf(.0,elapsed-(j+1)*span)
            var b:=prior.lerp(point,clampf(1.-age/dt,.0,1.))
            if track.ground[i]>.0 and fade>.0:
                var mid:=(a+b)*.5
                # Follow the same broad depressions as the tyre hiss.
                var pool:=_sample.depth(Vector2(mid.x,mid.z),wet)
                var power: float=(film+pool*.94*fade)*track.ground[i]
                var leading: bool=(i>=2)==(w.speed>.0)
                # Time, then wheel. A 30 Hz pair of steps must scatter the
                # same grains as two 60 Hz ticks, even on a split surface.
                var seed:=fposmod(track.seed+(1+i+4*j)*PHASE,1.)
                _launch(a,b,outward,up,span,age,power*(.71 if leading else 1.),
                    pool,stop if i<2 else .0,seed,leading)
            a=b
        track.contacts[i]=a
    track.seed=fposmod(track.seed+4*n*PHASE,1.)
    track.last=w.pose

func _lighting(weather,lights) -> void:
    var sun: DirectionalLight3D=weather.sun
    var axis:=sun.global_basis.z
    _paint.set_shader_parameter("daylight",weather.daylight)
    _paint.set_shader_parameter("sun",Vector4(axis.x,axis.y,axis.z,sun.light_energy))
    var n:=0
    for light: SpotLight3D in lights:
        if not light.visible or n>=3:
            continue
        var p:=light.global_position
        _lamps[n]=Vector4(p.x,p.y,p.z,light.light_energy)
        _axes[n]=-light.global_basis.z
        n+=1
    _paint.set_shader_parameter("light_count",n)
    if n>0:
        _paint.set_shader_parameter("lamps",_lamps)
        _paint.set_shader_parameter("axes",_axes)

func tick(dt: float,game) -> void:
    if _disabled or dt<=.0:
        return
    var ground=game.city.sectors.boden
    var wet: float=ground.retained_water()
    if wet<.035 or dt>.125:
        if _quality>=0 and _eye.is_finite():
            reset()
        return
    var eye: Vector3=game.camera.global_position
    if _eye.distance_squared_to(eye)>100. or game.quality!=_quality:
        reset()
    if _eye.is_finite():
        _velocity=_velocity.lerp(((eye-_eye)/dt).limit_length(48.),1.-exp(-dt*23.))
    _eye=eye
    _clock+=dt
    _scan-=dt
    if _scan<=.0 or _driver!=game.fahren.car:
        _select(game)
    _expire()
    var fleet=game.verkehr.fleet
    var weather=game.city.weather
    for w in _cars:
        _sweep(dt,w,ground,wet,weather.rain,fleet.low_beam)
    if visible!=(count>0):
        visible=count>0
    multimesh.visible_instance_count=count
    if count>0:
        _paint.set_shader_parameter("time_s",fposmod(_clock,PERIOD))
        _paint.set_shader_parameter("eye_motion",_velocity)
        _lighting(weather,fleet.lamps)
