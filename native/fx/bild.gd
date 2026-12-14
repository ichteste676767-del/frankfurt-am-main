extends RefCounted

# In the default profile only the 3D surface scales, keeping text and the
# map on the original Retina canvas. For recording, bound the much larger
# post-processing and presentation surfaces as well. Never upscale twice.
const DISPLAY:=0
const FILM:=1
const PLAY:=2
const OUTPUT_NAMES:=["Display","Film · 30 FPS","Flüssig · 60 FPS"]
const BASE:=Vector2i(1440,900)
const VIDEO:=Vector2i(1728,1080)
const PIXELS := [950000.,1344000.,2240000.,4680000.]
const NAMES := ["Schnell","Ausgewogen","Hoch","Sehr hoch"]
const FILTERS := ["Standard","MetalFX Spatial","MetalFX Temporal"]
var metal:=false
var choice:=2
var _ready:=false
var _minimum:=.5
var draw_size:=Vector2i.ZERO
var output_size:=Vector2i.ZERO
var output:=DISPLAY
var _scaled:=false
var _resizing:=false

func fps_limit() -> int:
    return 30 if output==FILM else 60

func _output_dimensions(vp: Viewport) -> Vector2i:
    if not vp is Window:
        return vp.size
    var win:=vp as Window
    var target:=VIDEO if output==FILM else BASE
    var reduced:=output!=DISPLAY and win.size.x>target.x and win.size.y>target.y
    if reduced or _scaled:
        # Keep the actual desktop resolution and aspect ratio, including
        # the notch and ultrawide displays. A small window gains nothing
        # from a second scaling step. Changing this can emit size_changed.
        var mode:=Window.CONTENT_SCALE_MODE_VIEWPORT if reduced else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
        var logical:=target if reduced else BASE
        if win.content_scale_size!=logical: win.content_scale_size=logical
        if win.content_scale_mode!=mode: win.content_scale_mode=mode
    _scaled=reduced
    if reduced: return Vector2i(win.get_visible_rect().size)
    return win.size

func configure() -> void:
    if _ready:
        return
    _ready=true
    var device:=RenderingServer.get_rendering_device()
    if not device:
        return
    metal=RenderingServer.get_current_rendering_driver_name().to_lower()=="metal"
    if metal:
        var value:=device.limit_get(RenderingDevice.LIMIT_METALFX_TEMPORAL_SCALER_MIN_SCALE)
        _minimum=clampf(value*.000001,.3334,1.) if value>0 else .5

func update(vp: Viewport,level: int) -> void:
    configure()
    if _resizing: return
    _resizing=true
    var dims:=_output_dimensions(vp)
    _resizing=false
    if dims.x*dims.y<100: return
    output_size=dims
    var setting:=choice if metal else 0
    var scale:=clampf(sqrt(PIXELS[level]/(dims.x*dims.y)),_minimum if setting==2 else .5,1.)
    var mode: Viewport.Scaling3DMode=Viewport.SCALING_3D_MODE_BILINEAR
    if setting==2:
        mode=Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
    elif setting==1:
        mode=Viewport.SCALING_3D_MODE_METALFX_SPATIAL
    if vp.scaling_3d_mode!=mode:
        vp.use_taa=false
        vp.scaling_3d_mode=mode
    vp.scaling_3d_scale=scale
    # Godot normalises LOD by presentation width. Use one actual 3D pixel
    # for the cloth silhouette, also when a Retina target is upscaled.
    vp.mesh_lod_threshold=1./scale
    vp.use_taa=setting!=2
    draw_size=Vector2i(roundi(dims.x*scale),roundi(dims.y*scale))

func name() -> String:
    return FILTERS[choice] if metal else FILTERS[0]
