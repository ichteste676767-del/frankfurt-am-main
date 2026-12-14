extends RefCounted
## A short shot from above the right shoulder. The console renders the same
## session onto the real tilted screen. Only this angle needs a render target.
## The operator stays on the same skeleton even outside this framing.
const Hand=preload("res://play/marktleute_hand.gd")
var tube: MeshInstance3D
var glow: OmniLight3D
var viewport: SubViewport
var surface: Control
var left: Hand
var right: Hand
var model:=Transform3D.IDENTITY
var _warmth:=.0
var _phosphor: MeshInstance3D
var _tail:=.0
var _charge:=.0

func mount(parent: Node,centre: Vector3,basis: Basis,draw: Callable) -> void:
    model=Transform3D(basis,centre)
    viewport=SubViewport.new()
    viewport.name="Roehre"
    viewport.size=Vector2i(960,720)
    viewport.disable_3d=true
    viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
    parent.add_child(viewport)
    surface=Control.new()
    surface.size=Vector2(960,720)
    viewport.add_child(surface)
    surface.draw.connect(draw.bind(surface))
    var material:=StandardMaterial3D.new()
    material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_texture=viewport.get_texture()
    material.albedo_color=Color(1.38,1.38,1.38)
    # The viewport has a single mip level. Share the standard unshaded
    # sampler with the other live screens already loaded at the station.
    var plate:=QuadMesh.new()
    plate.material=material
    plate.size=Vector2(.608,.456)
    tube=MeshInstance3D.new()
    tube.mesh=plate
    tube.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    tube.visible=false
    tube.transparency=1.
    parent.add_child(tube)
    tube.global_transform=model*Transform3D(Basis(Vector3.RIGHT,-.2),Vector3(0,1.430795,-.77408))
    glow=OmniLight3D.new()
    glow.visible=false
    glow.omni_range=1.28
    glow.light_size=.21
    glow.light_energy=.0
    glow.light_cull_mask=(1<<10)|(1<<11)
    glow.light_volumetric_fog_energy=.0
    glow.light_bake_mode=Light3D.BAKE_DISABLED
    parent.add_child(glow)
    glow.global_position=model*Vector3(0,1.464,-.692)

func live(show: bool) -> void:
    if tube.visible==show: return
    tube.visible=show
    glow.visible=show
    viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED

func operate(tint: Color,pulse: float,dt: float) -> void:
    if not tube.visible: return
    _warmth=minf(1.,_warmth+dt*6.4)
    tube.transparency=1.-smoothstep(.0,1.,_warmth)
    glow.light_color=tint.lerp(Color.WHITE,.25)
    glow.light_energy=(.34+pulse*.77)*_warmth

func close(linger:=false,last_round=null) -> void:
    var wide:=tube.visible
    live(false)
    if linger:
        # Keep the last phosphor image on the glass as the controls release.
        # Reuse the existing texture. An already projected frame needs no
        # new draw. A HUD-only game gets one final draw on its actual plane.
        _phosphor=MeshInstance3D.new()
        _phosphor.mesh=tube.mesh
        _phosphor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _phosphor.transparency=tube.transparency
        _charge=1.-tube.transparency
        _tail=1.
        tube.get_parent().add_child(_phosphor)
        _phosphor.global_transform=tube.global_transform
        if not wide and last_round and last_round.playing:
            surface.draw.connect(_freeze.bind(last_round),CONNECT_ONE_SHOT)
            surface.queue_redraw()
            viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
    else:
        viewport.queue_free()
    glow.queue_free()
    tube.queue_free()

func _freeze(last_round) -> void:
    var ink:=preload("res://play/daddel_bild.gd").new()
    ink.d=surface
    ink.shift()
    last_round.paint(ink)
    ink.glass()

func fade(dt: float) -> bool:
    _tail=maxf(.0,_tail-dt*2.15)
    _phosphor.transparency=1.-_charge*smoothstep(.0,.83,_tail)
    if _tail>.0: return true
    _phosphor.queue_free()
    viewport.queue_free()
    return false
