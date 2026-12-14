extends Node3D
## The strips next to the glass catch the fabric and the hairline.
## Restrict their contribution to the player. The shop is already baked.
const Contact=preload("res://fx/kontakt.gd")
var _shadow:=Contact.new()
var _seat:=false

func setup(stage: Transform3D,seated: bool,booth: bool,quality: int) -> void:
    global_transform=stage
    _seat=seated
    add_child(_shadow)
    if seated:
        _strip(Vector3(-.57,1.14,1.52),Color("ffead5"),.74)
        if quality>0:
            _strip(Vector3(.81,1.37,-.43),Color("d9f9ff"),.49)
    else:
        _strip(Vector3(-.64,1.93,1.22),Color("ffefdc"),.69 if booth else .58)
        if quality>0:
            _strip(Vector3(.67,1.95,-.91 if booth else -1.36),Color("ffdefa"),.69)

func _strip(at: Vector3,tint: Color,power: float) -> void:
    var lamp:=OmniLight3D.new()
    lamp.position=at
    lamp.light_cull_mask=(1<<10)|(1<<11)
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.light_color=tint
    lamp.light_energy=power
    lamp.light_size=.207
    lamp.omni_range=2.6
    lamp.omni_attenuation=1.29
    lamp.light_specular=.44
    lamp.light_volumetric_fog_energy=.0
    add_child(lamp)

func contact(actor) -> void:
    if not actor.hold:
        return
    # The scene's general contact pass lives at capsule height. These
    # small, tighter lobes sit on the velvet rug or raised chrome step.
    var h: float=-.39 if _seat else .0
    var frame: Transform3D=global_transform.affine_inverse()*actor.global_transform
    _shadow.count=0
    if not _seat:
        _shadow._stamp(Vector3(.0,.004,.0),.0,.91,.72,.26,1.)
    for i in 2:
        var heel: Vector3=frame*actor.hold.heel_at(actor.matrices,i)
        var toe: Vector3=frame*actor.hold.toe_at(actor.matrices,i)
        var p:=heel.lerp(toe,.47)
        var yaw:=atan2(toe.x-heel.x,toe.z-heel.z)
        var weight:=1.-smoothstep(.017,.095,minf(heel.y,toe.y)-h)
        p.y=h+.004
        _shadow._stamp(p,yaw,.184,.353,.59*weight,.0)
    _shadow.multimesh.visible_instance_count=_shadow.count
