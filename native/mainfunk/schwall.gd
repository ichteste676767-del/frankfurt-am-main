extends MultiMeshInstance3D
## A pailful, not a homing effect. Six staggered sheets separate into
## pearls along a single free arc. Splash on the deck OR the water.
const COUNT:=288
const G:=Vector3(.0,-9.81,.0)
const Guest=preload("res://mainfunk/gast.gd")
var wet:=.0
var active:=false
var _hit:=false
var _on_deck:=false
var source: Guest
var _age:=.0
var _time:=.0
var _start:=Vector3.ZERO
var _velocity:=Vector3.ZERO
var _side:=Vector3.ZERO
var _spray:=PackedVector3Array()
var _drop:=PackedFloat32Array()

func setup() -> void:
    hide()
    name="Abkühlung"
    var water:=StandardMaterial3D.new()
    water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    water.albedo_color=Color(.69,.904,.997,.43)
    water.roughness=.14
    water.rim_enabled=true
    water.rim=.28
    water.emission_enabled=true
    water.emission=Color(.43,.64,.76)
    water.emission_energy_multiplier=.112
    var pearl:=SphereMesh.new()
    pearl.radial_segments=6
    pearl.rings=2
    pearl.material=water
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.mesh=pearl
    multimesh.instance_count=COUNT
    multimesh.visible_instance_count=0
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var dice:=RandomNumberGenerator.new()
    dice.seed=60314
    for i in COUNT:
        _spray.append(Vector3(dice.randfn(.0,.38),dice.randfn(.0,.415),dice.randfn(.0,.38)))
        _drop.append(dice.randf_range(.037,.116))

func clear() -> void:
    active=false
    wet=.0
    hide()

func launch(guest: Guest,boat) -> void:
    source=guest
    _start=guest.lip()
    global_position=_start
    _time=clampf(.435+.026*_start.distance_to(boat._centre),.55,.89)
    var target: Vector3=boat._centre+boat._velocity.limit_length(6.)*_time+Vector3.UP*1.03
    _velocity=(target-_start)/_time-G*(.5*_time)
    _side=_velocity.cross(Vector3.UP).normalized()
    _age=.0
    _hit=false
    _on_deck=false
    active=true
    visible=true

func tick(dt: float,boat) -> void:
    wet=maxf(.0,wet-dt*.17)
    if not active:
        return
    _age+=dt
    if not _hit and _age>=_time:
        _hit=true
        var at:=_start+_time*(_velocity+G*(.5*_time))
        var local: Vector3=boat.hull.to_local(at)
        _on_deck=absf(local.x)<1.76 and absf(local.z)<3.54
        if _on_deck:
            wet=1.
            boat.river._spray.burst(at,Vector3.DOWN*5.6,.64)
        else:
            boat.river.splash(at,Vector3.DOWN*4.9)
        if boat.mix and boat.mix.sounds.has("nass1"):
            boat.mix.play("nass1",.62,1.22,at)
    var count:=0
    var axis:=_side.cross(Vector3.UP)
    for i in COUNT:
        var t:=_age-.23*(float(i)/COUNT)
        if t<.0:
            break
        var offset:=_spray[i]
        var run:=_velocity+(_side*offset.x+Vector3.UP*offset.y+axis*offset.z)*(.53 if i%4 else 2.45)
        var v:=run+G*t
        var p:=t*(run+G*(.5*t))
        var size:=_drop[i]*(.52 if i%4==0 else 1.)
        if _on_deck and t>_time:
            # Secondary drops rebound in the frame of the wet deck.
            # Don't continue the unbroken stream through the cockpit.
            var elapsed:=t-_time
            var spray:=Vector3(offset.x*4.,1.24+absf(offset.y)*2.46,offset.z*4.)
            p=boat.hull.global_position-_start+Vector3.UP*1.03+elapsed*(spray+G*.5*elapsed)
            if p.y+_start.y<boat.hull.global_position.y+.76:
                continue
            v=spray+elapsed*G
            size*=.385
        elif _start.y+p.y< -4.11:
            continue
        var z:=v.normalized()
        var y:=z.cross(_side).normalized()
        var frame:=Basis(y.cross(z)*size,y*size,z*size*2.85)
        multimesh.set_instance_transform(count,Transform3D(frame,p))
        count+=1
    multimesh.visible_instance_count=count
    if count==0 or _age>1.72:
        hide()
        active=false
