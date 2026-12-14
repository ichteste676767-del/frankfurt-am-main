extends RefCounted
## Gemeinsamer Hintergrund für Stadtplan und Minikarte. Nach prepare() gilt
## für beide Datenformate source = (Weltposition in x/z - origin) * factor.
const Pack=preload("res://packed.gd")
const Tiles=preload("res://ui/stadtplan_kacheln.gd")
const Names=preload("res://ui/stadtplan_namen.gd")
const FILE:="res://content/stadtplan/main.atlas"
var ready:=false
var factor:=1.
var origin:=Vector2.ZERO
var size:=Vector2.ZERO
var port_chart:=preload("res://river/osthafen_karte.gd").new()
var tiles: Tiles
var _labels: Names
var _legacy: ImageTexture

func prepare() -> void:
    if ready:
        return
    # Die neue Kontur setzt den gebauten Osthafen voraus. Ohne ihn bleibt
    # auch der Fluss auf der Karte auf den ursprünglichen Verlauf begrenzt.
    if port_chart.enabled and OS.get_environment("ASTRA_NO_STADTPLAN")!="1" and FileAccess.file_exists(FILE):
        var archive:=Tiles.new()
        if archive.open(FILE):
            tiles=archive
            origin=tiles.origin
            size=tiles.size
            _labels=Names.new(tiles.streets)
            ready=true
            return
    if not FileAccess.file_exists("res://content/ui/map.png"):
        return
    var metrics: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/ui/bounds.json"))
    factor=metrics.scale
    origin=Vector2(metrics.bounds[0],metrics.bounds[1])
    _legacy=Pack.texture("res://content/ui/map.png")
    size=port_chart.extent(_legacy.get_size())
    ready=true

func draw(canvas: Control,box: Rect2,source: Rect2,mini:=false) -> void:
    if not ready or not source.has_area() or not box.has_area():
        return
    if tiles:
        tiles.draw(canvas,box,source,mini)
        if not mini:
            _labels.draw(canvas,box,Rect2(source.position+origin,source.size))
        return
    var crop:=source.intersection(Rect2(Vector2.ZERO,_legacy.get_size()))
    if crop.has_area():
        var scale:=box.size/source.size
        var dest:=Rect2(box.position+(crop.position-source.position)*scale,crop.size*scale)
        canvas.draw_texture_rect_region(_legacy,dest,crop,Color(1.,1.,1.,.884 if mini else 1.))
    port_chart.draw(canvas,box,source)
