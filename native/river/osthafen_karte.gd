extends RefCounted
## Small georeferenced chart, on the same UV grid as plan.mjs. Only upload
## when a minimap or the large map actually overlaps the eastern district.
const Port=preload("res://river/osthafen.gd")
const Pack=preload("res://packed.gd")
const FILE:=Port.ROOT+"plan.png"
const AREA:=Rect2(4336.,688.,752.,632.)
var sheet: ImageTexture
var enabled:=Port.active and FileAccess.file_exists(FILE)

func extent(size: Vector2) -> Vector2:
    return size.max(AREA.end) if enabled else size

func draw(canvas: Control,box: Rect2,source: Rect2) -> void:
    if not enabled or not source.intersects(AREA):
        return
    if not sheet:
        sheet=Pack.texture(FILE)
    var cut:=source.intersection(AREA)
    var scale:=box.size/source.size
    var dest:=Rect2(box.position+(cut.position-source.position)*scale,cut.size*scale)
    canvas.draw_texture_rect_region(sheet,dest,Rect2(cut.position-AREA.position,cut.size))
