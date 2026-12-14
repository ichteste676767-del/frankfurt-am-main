extends MultiMeshInstance3D
## A bounded pair of tread trails follows the rear tyres, including when
## travelling sideways. One instanced draw, no per-segment scene nodes.
const Drive=preload("res://play/fahren_physik.gd")
const CAPACITY:=256
var _next:=0
var _age:=.0
var _sound: AudioStreamPlayer
var _last:=Transform3D.IDENTITY
var _writing:=false

func setup(mix) -> void:
    var rubber:=StandardMaterial3D.new()
    rubber.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    rubber.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    rubber.cull_mode=BaseMaterial3D.CULL_DISABLED
    rubber.vertex_color_use_as_albedo=true
    var pattern:=Image.create(32,32,false,Image.FORMAT_RGBA8)
    var rng:=RandomNumberGenerator.new()
    rng.seed=60311
    for x in 32:
        var edge:=smoothstep(.0,4.,minf(x,31.-x))
        var groove:=.47 if x%7<2 else 1.
        for y in 32:
            pattern.set_pixel(x,y,Color(.018,.014,.013,edge*groove*rng.randf_range(.66,.93)))
    pattern.generate_mipmaps()
    rubber.albedo_texture=ImageTexture.create_from_image(pattern)
    var plane:=PlaneMesh.new()
    plane.size=Vector2.ONE
    plane.material=rubber
    multimesh=MultiMesh.new()
    multimesh.mesh=plane
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_colors=true
    multimesh.instance_count=CAPACITY
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if mix and mix.exterior!=&"":
        _sound=AudioStreamPlayer.new()
        _sound.bus=mix.exterior
        _sound.stream=_squeal(rng)
        mix.add_child(_sound)
    reset()

# Two gently modulated resonances over a band of tread noise. The layer
# belongs to the street bus so master volume, pause and travel all apply.
func _squeal(rng: RandomNumberGenerator) -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=22050
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
    stream.loop_end=11025
    var pcm:=PackedByteArray()
    pcm.resize(stream.loop_end*2)
    var low:=.0
    var high:=.0
    for i in stream.loop_end:
        var noise:=rng.randf_range(-1.,1.)
        low=lerpf(low,noise,.14)
        high=lerpf(high,noise,.61)
        var phase:=TAU*i/stream.loop_end
        var pitch:=2.8*sin(phase*4.)+.7*sin(phase*17.)
        var value:=(high-low)+.28*sin(phase*339.+pitch)+.17*sin(phase*488.-pitch)
        var fade:=smoothstep(.0,36.,mini(i,stream.loop_end-1-i))
        pcm.encode_s16(i*2,roundi(clampf(value,-1.,1.)*28000.*fade))
    stream.data=pcm
    return stream

func reset() -> void:
    _next=0
    _writing=false
    multimesh.visible_instance_count=0
    hide()
    if _sound:
        _sound.stop()
        _sound.volume_db=-80.

func tick(dt: float,motion: Drive) -> void:
    var w:=motion.car
    var weight:=smoothstep(1.05,4.2,absf(sin(motion.slip)*w.speed))
    if _sound:
        var gain:=lerpf(_sound.volume_linear,.19*weight,1.-exp(-dt*13.))
        _sound.volume_linear=maxf(.0001,gain)
        _sound.pitch_scale=.82+.29*weight+.10*smoothstep(8.,25.,w.speed)
        if weight>.03 and not _sound.playing:
            _sound.play()
        elif gain<.001 and _sound.playing:
            _sound.stop()
    if weight<.07:
        _writing=false
        if visible:
            _age+=dt
            transparency=smoothstep(5.,8.,_age)
            if _age>8.:
                reset()
        return
    if not _writing:
        _last=w.pose
        _writing=true
        return
    if _last.origin.distance_squared_to(w.position)<.035:
        return
    _age=.0
    transparency=.0
    show()
    for i in 2:
        var tyre: Vector3=motion._wheels[i]+Vector3.UP*.012
        var a:=_last*tyre
        var b:=w.pose*tyre
        var along:=b-a
        var normal:=w.pose.basis.y
        var across:=normal.cross(along).normalized()*.238
        var pose:=Transform3D(Basis(across,normal,along*1.04),(a+b)*.5)
        multimesh.set_instance_transform(_next,pose)
        multimesh.set_instance_color(_next,Color(1.,1.,1.,weight*.58))
        _next=(_next+1)%CAPACITY
    multimesh.visible_instance_count=mini(CAPACITY,multimesh.visible_instance_count+2)
    _last=w.pose
