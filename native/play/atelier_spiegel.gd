extends Node3D
## Add just the wearer to the room probe already in the glass. The
## subviewport shares the lit skeleton and sees only layers 11 and 12.
## Its asymmetric near plane is the actual rectangle of the mirror.
const FINISH:="""
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D wearer : source_color, filter_nearest, repeat_disable;
uniform bool arch;
// Mask *before* filtering. Transparent render targets switch off skin
// scattering in Forward+. Only the unlit, pure green clear value is empty.
vec4 sample_layer(ivec2 p) {
    vec3 c = texelFetch(wearer, p, 0).rgb;
    return c.g > .97 && c.r+c.b < .002 ? vec4(0.) : vec4(c,1.);
}
void fragment() {
    vec2 p = vec2(UV.x - .5, min(UV.y - .353, .0) * 1.418);
    if (arch && dot(p, p) > .248) discard;
    vec2 span = vec2(textureSize(wearer,0));
    vec2 uv = clamp(vec2(1. - UV.x, UV.y)*span - .5, vec2(0.), span - 1.001);
    ivec2 at = ivec2(uv);
    vec2 f = fract(uv);
    vec4 c = mix(mix(sample_layer(at), sample_layer(at+ivec2(1,0)), f.x),
                 mix(sample_layer(at+ivec2(0,1)), sample_layer(at+ivec2(1)), f.x), f.y);
    ALBEDO = vec3(.82,.86,.89) * c.rgb / max(c.a,.01);
    ALPHA = c.a * .94;
}
"""
var _view: SubViewport
var _eye: Camera3D
var _pane: MeshInstance3D
var _size:=Vector2.ZERO

func setup(host: Camera3D,axis: Transform3D,seated: bool,quality: int) -> void:
    # Stage +Z faces the wall at Welle and the passage at Nachtfalter.
    # The pane normal always points out into the shop.
    _size=Vector2(1.119,1.59) if seated else Vector2(1.41,2.676)
    if seated:
        global_transform=axis*Transform3D(Basis(Vector3.UP,PI),Vector3(.0,1.395,1.643))
    else:
        global_transform=axis.translated_local(Vector3(.115,1.473,-1.471))
    _view=SubViewport.new()
    _view.name="Spiegelbild"
    _view.world_3d=host.get_world_3d()
    _view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    _view.transparent_bg=false
    _view.use_taa=false
    _view.positional_shadow_atlas_size=0
    var width: int=[224,320,416,512][clampi(quality,0,3)]
    _view.size=Vector2i(width,roundi(width*_size.y/_size.x))
    add_child(_view)
    _eye=Camera3D.new()
    _view.add_child(_eye)
    _eye.cull_mask=(1<<10)|(1<<11)
    _eye.current=true
    var env:=host.environment if host.environment else host.get_world_3d().environment
    var ambient: Environment=env.duplicate() if env else Environment.new()
    ambient.background_mode=Environment.BG_COLOR
    ambient.background_color=Color(.0,1.,.0)
    ambient.background_energy_multiplier=1.
    ambient.tonemap_mode=Environment.TONE_MAPPER_LINEAR
    ambient.tonemap_exposure=1.
    ambient.adjustment_enabled=false
    ambient.ssao_enabled=false
    ambient.ssr_enabled=false
    ambient.ssil_enabled=false
    ambient.glow_enabled=false
    ambient.fog_enabled=false
    ambient.volumetric_fog_enabled=false
    _eye.environment=ambient
    _pane=MeshInstance3D.new()
    _pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _pane.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    var quad:=QuadMesh.new()
    quad.size=_size
    var film:=ShaderMaterial.new()
    film.shader=Shader.new()
    film.shader.code=FINISH
    film.set_shader_parameter("wearer",_view.get_texture())
    film.set_shader_parameter("arch",seated)
    quad.material=film
    _pane.mesh=quad
    add_child(_pane)
    _pane.hide()

func reflect(host: Camera3D,head: Vector3) -> void:
    var p:=to_local(host.global_position)
    var h:=to_local(head)
    var axis:=global_basis.z
    var useful:=p.z>.12 and host.global_basis.z.dot(axis)>-.22
    if useful:
        var at:=lerpf(p.x,h.x,p.z/(h.z+p.z))
        useful=absf(at)<_size.x*.5+.42
    if not useful:
        _pane.hide()
        _view.render_target_update_mode=SubViewport.UPDATE_DISABLED
        return
    _eye.global_transform=global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(p.x,p.y,-p.z))
    _eye.set_frustum(_size.y,Vector2(p.x,-p.y),p.z,p.z+2.6)
    _pane.show()
    _view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE

func stop() -> void:
    _view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    _pane.hide()
    queue_free()
