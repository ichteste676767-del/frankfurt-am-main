extends RefCounted
## While flying over the pinball table, a screen-space playfield would
## float above the player. Keep its one live canvas on the tilted glass
## for the approach only. At the normal, hand it back at HUD resolution.
const SIZE:=Vector2i(384,720)
const HEIGHT:=1.214
var _display: Control
var _panel: Control
var _view: SubViewport
var _glass: MeshInstance3D

func mount(salon,cam: Camera3D) -> void:
    _panel=salon.canvas
    _display=_panel.get_parent()
    _view=SubViewport.new()
    _view.size=SIZE
    _view.disable_3d=true
    _view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    salon.add_child(_view)
    _panel.reparent(_view,false)
    _panel.size=SIZE
    align()
    var paint:=StandardMaterial3D.new()
    paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.albedo_texture=_view.get_texture()
    var sheet:=QuadMesh.new()
    sheet.size=Vector2(SIZE)*HEIGHT/SIZE.y
    sheet.material=paint
    _glass=MeshInstance3D.new()
    _glass.mesh=sheet
    _glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    salon.add_child(_glass)
    # The activity's own projection supplies the normal and the centre.
    # Stay a few mm above the baked glass to avoid coplanar reflections.
    var depth: float=HEIGHT*.5/salon._unit/tan(deg_to_rad(cam.fov*.5))
    _glass.global_transform=cam.global_transform.translated_local(Vector3.FORWARD*(depth-.006))

func align() -> void:
    _panel.position=Vector2.ZERO
    _panel.scale=Vector2.ONE

func release() -> void:
    _panel.reparent(_display,false)
    _glass.hide()
    _view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    _glass.queue_free()
    _view.queue_free()
