extends CanvasLayer
## Screen resolve before UI. Base keeps a clean frame, handheld is opt-in.
const NAMES:=["Neutral","Natürlich","Weitwinkel"]
var style:=1
var rect: ColorRect
var optics: ShaderMaterial
var _key:=-1

func setup() -> void:
    if DisplayServer.get_name()=="headless":
        return
    layer=2
    rect=ColorRect.new()
    rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(rect)
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    optics=ShaderMaterial.new()
    optics.shader=preload("res://fx/optik.gdshader")
    rect.material=optics
    rect.visible=false

func sync(camera,quality: int,shopping: bool) -> void:
    var eye: bool=camera.mode==2 and not shopping
    var key:=style*16+quality*2+int(eye)
    if _key==key:
        return
    _key=key
    camera.movement_amount=[.0,.76,1.08][style]
    camera.wide_angle=eye and style==2
    if not rect:
        return
    rect.visible=style!=0 and quality>=1
    if not rect.visible:
        return
    var wide: bool=camera.wide_angle
    optics.set_shader_parameter("lens",.073 if wide else (.016 if eye else .0038))
    optics.set_shader_parameter("falloff",.254 if wide else (.153 if eye else .142))
    optics.set_shader_parameter("edge_amount",.766 if eye else .732)

func title() -> String:
    return NAMES[style]
