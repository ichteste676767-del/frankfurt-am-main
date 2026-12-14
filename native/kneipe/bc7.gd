extends RefCounted
## tools/native/kneipe-bc7.mjs. A single uniform gives a Texture2D. If
## repeated, its ordered layers are uploaded together as a Texture2DArray.
const MAGIC:=0x374d4646 # FFM7

static func mip_bytes(w: int,h: int) -> int:
    var n:=0
    while true:
        n+=((w+3)>>2)*((h+3)>>2)*16
        if w==1 and h==1:
            break
        w=maxi(1,w>>1)
        h=maxi(1,h>>1)
    return n

static func _problem(file: String,info: String) -> Dictionary:
    push_error("Materialarchiv %s · %s"%[file,info])
    return {}

static func read(path: String) -> Dictionary:
    var file:=FileAccess.open(path,FileAccess.READ)
    if not file or file.get_length()<10 or file.get_32()!=MAGIC:
        return _problem(path,"Dateikopf fehlt")
    var length:=file.get_32()
    if length>file.get_length()-8:
        return _problem(path,"Verzeichnis abgeschnitten")
    var maps=JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if not maps is Array or maps.is_empty():
        return _problem(path,"Verzeichnis ungültig")
    var cpu:=DisplayServer.get_name()!="headless" and not OS.has_feature("bptc")
    var result: Dictionary
    for row in maps:
        if not row is Dictionary or not row.has_all(["name","w","h","layers"]):
            return _problem(path,"Texturname oder Abmessungen fehlen")
        var label:=str(row.name)
        var w:=int(row.w)
        var h:=int(row.h)
        if label.is_empty() or result.has(label) or w<1 or h<1 or maxi(w,h)>8192 or not row.layers is Array or row.layers.is_empty():
            return _problem(path,label+" · Format ungültig")
        var images: Array[Image]=[]
        var size:=mip_bytes(w,h)
        for block in row.layers:
            var count:=int(block)
            if count<=0 or count>file.get_length()-file.get_position():
                return _problem(path,label+" · Block abgeschnitten")
            var raw:=file.get_buffer(count).decompress(size,FileAccess.COMPRESSION_ZSTD)
            if raw.size()!=size:
                return _problem(path,label+" · Mip-Kette unvollständig")
            var pic:=Image.create_from_data(w,h,true,Image.FORMAT_BPTC_RGBA,raw)
            if not pic or pic.is_empty() or (cpu and pic.decompress()!=OK):
                return _problem(path,label+" · BC7 nicht lesbar")
            images.append(pic)
        if images.size()==1:
            result[label]=ImageTexture.create_from_image(images[0])
        else:
            var array:=Texture2DArray.new()
            if array.create_from_images(images)!=OK:
                return _problem(path,label+" · Texturgruppe nicht lesbar")
            result[label]=array
    if file.get_position()!=file.get_length():
        return _problem(path,"Unerwartete Daten am Ende")
    return result
