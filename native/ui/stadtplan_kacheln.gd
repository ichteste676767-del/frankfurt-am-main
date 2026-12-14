extends RefCounted
## Quellkoordinaten relativ zum Nordwestrand, eine Einheit pro Meter.
## Drei maßstabsabhängige Übersichten und ein Satz Vektordaten. Größere
## Maßstäbe zerlegen dieselben 256-m-Blöcke in kleinere Ansichtsfenster.
const SPAN:=[4096,2048,1024,256,256,128,64]
const SCALE:=[.125,.25,.5,1.,2.,4.,8.]
const VECTOR:=3
const PAD:=2
const MIB:=1024*1024
const BUDGET:=44*MIB
const MINI_BUDGET:=14*MIB
const BATCH:=8*MIB
var origin: Vector2
var size: Vector2
var streets: Array
var sectors: Array[Rect2]=[]
var resident:=0
var level:=0
var _path: String
var _file: FileAccess
var _index: Dictionary[Vector3i,Vector3i]={}
var _cache: Dictionary[Vector3i,ImageTexture]={}
var _job:=-1
var _incoming: Dictionary={}
var _unavailable:=false

func open(path: String) -> bool:
    _file=FileAccess.open(path,FileAccess.READ)
    if not _file or _file.get_length()<4:
        return false
    var n:=_file.get_32()
    if n<=0 or n>512*1024 or n+4>=_file.get_length():
        return false
    var data: Variant=JSON.parse_string(_file.get_buffer(n).get_string_from_utf8())
    if not data is Dictionary or data.get("version")!=1 or data.get("bounds",[]).size()!=4:
        return false
    var b: Array=data.bounds
    origin=Vector2(b[0],b[1])
    size=Vector2(b[2],b[3])
    for s: Array in data.sectors:
        sectors.append(Rect2(Vector2(s[0],s[1])-origin,Vector2(s[2],s[3])))
    var offset:=n+4
    for row: Array in data.index:
        if row.size()!=6 or row[3]+n+4!=offset or row[4]<=0 or row[5]<=0 or row[5]>4*MIB:
            return false
        _index[Vector3i(row[1],row[2],row[0])]=Vector3i(offset,row[4],row[5])
        offset+=int(row[4])
    streets=data.labels
    _path=path
    return offset==_file.get_length() and not _index.is_empty() and not sectors.is_empty()

static func frame(key: Vector3i) -> Rect2:
    var span: float=SPAN[key.z]
    return Rect2(Vector2(key.x,key.y)*span,Vector2.ONE*span)

static func _parent(key: Vector3i,at: int) -> Vector3i:
    var ratio:=int(SPAN[at])/int(SPAN[key.z])
    return Vector3i(key.x/ratio,key.y/ratio,at)

static func _pixels(at: int) -> int:
    return 260 if at==VECTOR else 516

static func cost(at: int) -> int:
    var side:=_pixels(at)
    return 4*side*side

# Der einzelne Hintergrundauftrag erhält einen eigenen Dateizeiger und nur
# seine Ausschnitte. Er berührt weder den Szenenbaum noch den Texturcache.
static func image(file: FileAccess,record: Vector3i,key: Vector3i,start: Vector2) -> Image:
    file.seek(record.x)
    var raw:=file.get_buffer(record.y).decompress(record.z,FileAccess.COMPRESSION_ZSTD)
    if raw.size()!=record.z:
        return null
    var n:=_pixels(key.z)
    if key.z<VECTOR:
        if raw.size()!=cost(key.z):
            return null
        return Image.create_from_data(n,n,false,Image.FORMAT_RGBA8,raw)
    var scale: float=SCALE[key.z]
    var p:=start+frame(key).position-Vector2.ONE*(PAD/scale)
    var side:=n/scale
    var svg:=('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%f %f %f %f">'%[n,n,p.x,p.y,side,side]).to_utf8_buffer()
    svg.append_array(raw)
    var pic:=Image.new()
    if pic.load_svg_from_buffer(svg)!=OK or pic.get_size()!=Vector2i(n,n):
        return null
    return pic

static func _read(path: String,requests: Dictionary,start: Vector2,out: Dictionary) -> void:
    var file:=FileAccess.open(path,FileAccess.READ)
    for key: Vector3i in requests:
        out[key]=image(file,requests[key],key,start) if file else null

func _store(key: Vector3i,pic: Image) -> void:
    if pic and not _cache.has(key):
        _cache[key]=ImageTexture.create_from_image(pic)
        resident+=cost(key.z)

func _take(source: Rect2) -> void:
    if _job<0 or not WorkerThreadPool.is_task_completed(_job):
        return
    WorkerThreadPool.wait_for_task_completion(_job)
    _job=-1
    for key: Vector3i in _incoming:
        if not _incoming[key]:
            _unavailable=true
        elif key.z==level and source.intersects(frame(key)):
            _store(key,_incoming[key])
    _incoming.clear()

func _notification(what: int) -> void:
    if what==NOTIFICATION_PREDELETE and _job>=0:
        WorkerThreadPool.wait_for_task_completion(_job)
        _job=-1

func _trim(limit: int) -> void:
    if resident<=limit:
        return
    for key: Vector3i in _cache.keys():
        _cache.erase(key)
        resident-=cost(key.z)
        if resident<=limit:
            break

# Godot erhält nur passende Ausschnitte bis zur letzten bzw. ersten
# begehbaren Kante. Das schließt die Aussparungen der L-förmigen Welt aus.
func _coverage(view: Rect2,at: int) -> Array:
    var out: Array=[]
    var span: float=SPAN[at]
    for sector in sectors:
        var cut:=view.intersection(sector)
        if not cut.has_area():
            continue
        for y in range(floori(cut.position.y/span),ceili(cut.end.y/span)):
            for x in range(floori(cut.position.x/span),ceili(cut.end.x/span)):
                var key:=Vector3i(x,y,at)
                out.append([key,cut.intersection(frame(key))])
    return out

func _choose(source: Rect2,density: float,mini: bool) -> int:
    if _unavailable:
        return VECTOR-1
    var at:=clampi(roundi(log(maxf(density,.125))/log(2.))+3,0,SCALE.size()-1)
    # Der größte sichtbare Satz muss einschließlich der Randkacheln in den
    # Cache passen. So verdrängt eine hohe Fensterauflösung nie sich selbst.
    var budget:=MINI_BUDGET-2*MIB if mini else BUDGET-BATCH
    while at>VECTOR-1:
        var span: float=SPAN[at]
        if (ceili(source.size.x/span)+1)*(ceili(source.size.y/span)+1)*cost(at)<=budget:
            break
        at-=1
    return at

func _request(wanted: Array) -> void:
    if _job>=0 or level<VECTOR or _unavailable:
        return
    var requests: Dictionary={}
    for pair: Array in wanted:
        var key: Vector3i=pair[0]
        if not _cache.has(key):
            requests[key]=_index[_parent(key,VECTOR)]
            if (requests.size()+1)*cost(level)>BATCH:
                break
    if not requests.is_empty():
        _job=WorkerThreadPool.add_task(_read.bind(_path,requests,origin,_incoming),false,"Stadtplan")

func visible(source: Rect2,density: float,mini: bool) -> Array:
    level=_choose(source,density,mini)
    var view:=source.grow(34.) if mini else source
    _take(view)
    var parts:=_coverage(source,level)
    if level>=VECTOR and _job<0:
        # Die sichtbaren Kacheln haben Vorrang. Beim Fahren laden wir bis
        # 34 m über den Rand, bevor die Karte die nächste Kachel erreicht.
        _request(parts)
        if mini and _job<0:
            _request(_coverage(view,level))
    for part: Array in parts:
        var key: Vector3i=part[0]
        if level>=VECTOR and not _cache.has(key):
            key=_parent(key,VECTOR-1)
        if _cache.has(key):
            var texture:=_cache[key]
            _cache.erase(key)
            _cache[key]=texture
        elif _index.has(key):
            _store(key,image(_file,_index[key],key,origin))
        part[0]=key
    _trim(MINI_BUDGET if mini else BUDGET)
    return parts

func draw(canvas: Control,box: Rect2,source: Rect2,mini: bool) -> void:
    var ratio:=box.size/source.size
    var density:=ratio.x*canvas.get_screen_transform().x.length()
    var tint:=Color(1.,1.,1.,.884 if mini else 1.)
    for part: Array in visible(source,density,mini):
        var key: Vector3i=part[0]
        var cut: Rect2=part[1]
        var scale: float=SCALE[key.z]
        var a:=box.position+(cut.position-source.position)*ratio
        var b:=box.position+(cut.end-source.position)*ratio
        var uv:=Rect2(Vector2.ONE*PAD+(cut.position-frame(key).position)*scale,cut.size*scale)
        if _cache.has(key):
            canvas.draw_texture_rect_region(_cache[key],Rect2(a,b-a),uv,tint,false,false)
