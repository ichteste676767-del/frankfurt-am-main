extends RefCounted

## Five bytes per sample, shared by every voice. Only an actor actually
## delivering a recorded line owns a cursor. The director supplies the
## playback position, so seeking, stalls and interruptions never accumulate.
const SOURCE:="res://content/blickkontakt/sprache.bin"
const STRIDE:=5
static var _loaded:=false
static var _index: Dictionary={}
static var _data:=PackedByteArray()
static var _rate:=50
var _id:=""
var _start:=0
var _count:=0
var live:=false
var pose:=Vector4.ZERO
var stress:=.0

static func _load_tracks() -> void:
    _loaded=true
    if not FileAccess.file_exists(SOURCE):
        return
    var file:=FileAccess.open(SOURCE,FileAccess.READ)
    if not file or file.get_length()<12 or file.get_buffer(4).get_string_from_ascii()!="VOK1":
        return
    _rate=file.get_32()
    var length:=file.get_32()
    if _rate<=0 or length>file.get_length()-12:
        return
    var tracks: Variant=JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if tracks is Dictionary:
        _data=file.get_buffer(file.get_length()-file.get_position())
        _index=tracks

func _read(i: int) -> Vector4:
    return Vector4(_data[i],_data[i+1],_data[i+2],_data[i+3])*(1./255.)

func sample(id: String,position: float) -> bool:
    if not _loaded:
        _load_tracks()
    if id!=_id:
        _id=id
        var row: Variant=_index.get(id)
        _count=0
        if row is Array and row.size()==2:
            _start=int(row[0])
            _count=int(row[1])
            if _start<0 or _start+_count*STRIDE>_data.size():
                _count=0
    # Keep a finished take silent until the director releases its turn.
    # Otherwise the gap before the next cue would start procedural chatter.
    live=position>=.0 and position*_rate<_count
    if not live:
        pose=Vector4.ZERO
        stress=.0
        return _count>0
    # Shape the lips slightly before the sound. Give the brow a longer lead.
    var f:=minf((position+.043)*_rate,_count-1.)
    var idx:=floori(f)
    var a:=_start+idx*STRIDE
    var b:=_start+mini(idx+1,_count-1)*STRIDE
    pose=_read(a).lerp(_read(b),f-idx)
    var beat:=mini(roundi((position+.109)*_rate),_count-1)
    stress=_data[_start+beat*STRIDE+4]*(1./255.)
    return true
