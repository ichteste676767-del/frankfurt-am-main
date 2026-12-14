extends RefCounted

# A little-endian payload of typed Godot arrays produced at build time.
# FileAccess works identically with a loose project and in a signed PCK.
var header: Dictionary
var stream: FileAccess
var path: String

func _init(file_path: String, packed := true) -> void:
    path = file_path
    var source := FileAccess.open(path, FileAccess.READ)
    if not source:
        push_error("Datei nicht verfügbar: " + path)
        return
    if packed:
        var size := source.get_32()
        var raw := source.get_buffer(source.get_length()-4).decompress(size,FileAccess.COMPRESSION_ZSTD)
        if raw.size() != size:
            push_error("Unvollständige Spieldaten in " + path)
            return
        _raw = raw
        var n := raw.decode_u32(0)
        header = JSON.parse_string(raw.slice(4,4+n).get_string_from_utf8())
        _at = 4+n
    else:
        stream = source
        header = JSON.parse_string(stream.get_buffer(stream.get_32()).get_string_from_utf8())

var _raw: PackedByteArray
var _at: int

# Advance over an unused packed array without allocating the decoded variant.
func skip(count:=1) -> void:
    assert(not stream)
    for i in count:
        _at+=4+_raw.decode_u32(_at)
        assert(_at<=_raw.size())

func next() -> Variant:
    if stream:
        return stream.get_var(false)
    var length := _raw.decode_u32(_at)
    var value: Variant = _raw.decode_var(_at+4,false)
    _at += 4+length
    return value

func done() -> bool:
    return stream.get_position() == stream.get_length() if stream else _at == _raw.size()

static func image(file_path: String) -> Image:
    var pic := Image.new()
    var bytes := FileAccess.get_file_as_bytes(file_path) if not file_path.ends_with(".hdr") else PackedByteArray()
    var err := ERR_FILE_UNRECOGNIZED
    match file_path.get_extension().to_lower():
        "jpg","jpeg": err = pic.load_jpg_from_buffer(bytes)
        "png": err = pic.load_png_from_buffer(bytes)
        "webp": err = pic.load_webp_from_buffer(bytes)
        "hdr": err = pic.load(file_path)
        "exr": err = pic.load_exr_from_buffer(bytes)
    if err != OK:
        push_error("Textur fehlt oder ist unlesbar: " + file_path)
        return Image.create_empty(1,1,false,Image.FORMAT_RGB8)
    return pic

# All callers here use unmodified source textures. Keep only weak references:
# unloading a district must also drop its last upload. A worker decoding an
# image doesn't touch this dictionary or any renderer resources.
static var _resident: Dictionary = {}
static var _gpu_upload := OS.get_name()=="macOS" and DisplayServer.get_name()!="headless"

static func prepare(pic: Image, mip := true, expand: bool = _gpu_upload) -> void:
    if mip:
        pic.generate_mipmaps()
    # Metal expands RGB8 to RGBA8 on upload anyway. Do this after building
    # the exact original mip chain, in the loader where one is available.
    if expand and pic.get_format()==Image.FORMAT_RGB8:
        pic.convert(Image.FORMAT_RGBA8)

static func texture(file_path: String, limit := 0, mip := true) -> ImageTexture:
    var share := file_path.begins_with("res://content/") and OS.get_thread_caller_id()==OS.get_main_thread_id()
    var key := ""
    if share:
        key = "%s|%d|%d" % [file_path,limit,int(mip)]
        var old: WeakRef = _resident.get(key)
        if old:
            var live: ImageTexture = old.get_ref()
            if live:
                return live
    var pic := image(file_path)
    if limit > 0:
        while maxi(pic.get_width(),pic.get_height()) > limit:
            pic.shrink_x2()
    prepare(pic,mip)
    var result := ImageTexture.create_from_image(pic)
    if share and result:
        _resident[key]=weakref(result)
    return result
