extends RefCounted
## Same low roofs for the actors and the particles. Low canopies are
## resolved in 2.5 cm height increments, high buildings in whole metres.
## Origins and sizes match tools/native/regenlicht.mjs.
const SIZE:=Vector2i(2048,2560)
const WEST:=Vector4(-864.,-80.,.0,.0)
const BAKERY:=Vector4(424.,-272.,.0,2048.)
const STORE:=Vector4(232.,-656.,512.,2048.)
const PLATFORM:=Vector4(-1080.,-104.,1024.,2048.)
const PATH:="res://content/regenlicht/traufen.zst"
const OUTLETS:="res://content/regenlicht/tropfen.pack"
static var _pixels:=PackedByteArray()
static var _loaded:=false

static func data() -> PackedByteArray:
    if not _loaded:
        _loaded=true
        if FileAccess.file_exists(PATH):
            _pixels=FileAccess.get_file_as_bytes(PATH).decompress(SIZE.x*SIZE.y,FileAccess.COMPRESSION_ZSTD)
    return _pixels

static func block(p: Vector3,pad:=.0) -> Vector4:
    if absf(p.x+736.)<128.+pad and absf(p.z-48.)<128.+pad:
        return WEST
    if absf(p.x-456.)<32.+pad and absf(p.z+240.)<32.+pad:
        return BAKERY
    if absf(p.x-264.)<32.+pad and absf(p.z+624.)<32.+pad:
        return STORE
    if absf(p.x+1048.)<32.+pad and absf(p.z+72.)<32.+pad:
        return PLATFORM
    return Vector4.ZERO

static func _canopy(k: int) -> float:
    var code:=_pixels[k]
    return 1. if code>=78 and code<180 else .0

# Shelter from above is independent of acoustics and floor material. A
# passer-by on a kerb still hears the street. Sample both shoulders so
# a pole or the rim of a single lamp can't make an umbrella fold.
static func exposure(p: Vector3) -> float:
    if p.y<-.29 or p.y>1.82:
        return 1.
    var tile:=block(p,-.42)
    if tile==Vector4.ZERO or (not _loaded and data().is_empty()) or _pixels.is_empty():
        return 1.
    var u:=floori((p.x-tile.x)*8.+tile.z)
    var v:=floori((p.z-tile.y)*8.+tile.w)
    var i:=u+SIZE.x*v
    var covered:=_canopy(i)+_canopy(i-2)+_canopy(i+2)+_canopy(i-2*SIZE.x)+_canopy(i+2*SIZE.x)
    return 1.-smoothstep(1.,4.7,covered)
