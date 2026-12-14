extends RefCounted

## NACHTFALTER. Stable save slots, one material on the wearer's body node.
## Salon replaces the underlying ArrayMesh, including the back of the head.
## Keep its UVs, LODs, skeleton and instance parameters (notably hem/wet).
const ROOT="res://content/garderobe/"
const Packed=preload("res://packed.gd")
const STYLES={
    "kaan":["Graphit","Ostend 69","Taunus Rallye","Kranich","Herbstlaub","Mainlinie"],
    "jessi":["Nachtleder","Nachtfalter","Riviera","Rosengarten","Wildkatze","Eiskristall"]
}

static func names(id: String) -> PackedStringArray:
    return PackedStringArray(STYLES.get(id,[]))

# Full BPTC colour/finish or RG8 normal mip chain. Validate the scan
# before using its UVs. No mesh readback or runtime garment construction.
static func _texture(path: String,length: int,normal:=false) -> ImageTexture:
    if not FileAccess.file_exists(path):
        return null
    var file:=FileAccess.open(path,FileAccess.READ)
    if not file:
        return null
    if file.get_32()!=(0x32474e if normal else 0x32464e) or file.get_32()!=length:
        return null
    var side:=file.get_32()
    var size:=file.get_32()
    if side<256 or side>2048:
        return null
    var expected:=0
    var n:=side
    while n>0:
        var blocks:=(n+3)>>2
        expected+=2*n*n if normal else 16*blocks*blocks
        n>>=1
    if size!=expected:
        return null
    var data:=file.get_buffer(file.get_length()-file.get_position()).decompress(size,FileAccess.COMPRESSION_ZSTD)
    if data.size()!=size:
        return null
    var pic:=Image.create_from_data(side,side,true,Image.FORMAT_RG8 if normal else Image.FORMAT_BPTC_RGBA,data)
    if not pic or pic.is_empty():
        return null
    if not normal and DisplayServer.get_name()!="headless" and not OS.has_feature("bptc") and pic.decompress()!=OK:
        return null
    return ImageTexture.create_from_image(pic)

static func apply(avatar,index: int) -> bool:
    if not is_instance_valid(avatar) or not avatar is Node3D or not "person_id" in avatar:
        return false
    var id: String=avatar.person_id
    if index<0 or index>=names(id).size() or not avatar.model or not avatar.parts.has("body"):
        return false
    var body: MeshInstance3D=avatar.parts.body
    if not is_instance_valid(body):
        return false
    var source: ShaderMaterial=avatar.model.materials.body
    var material:=body.material_override as ShaderMaterial
    if material and material.get_meta(&"garderobe",-1)==index:
        return true
    var length:=int(avatar.model.info.surfaces.body.length)
    var fabric:=_texture(ROOT+id+"_"+str(index)+".stoff",length)
    if not fabric:
        return false
    # Reuse the fitted normal atlas of the current jacket on a change.
    var normal: Texture2D
    if id=="kaan":
        normal=material.get_shader_parameter("normal_map") if material and material.has_meta(&"garderobe") else _texture(ROOT+"kaan.rg",length,true)
    material=source.duplicate()
    if normal:
        material.set_shader_parameter("normal_map",normal)
    material.set_shader_parameter("garment",fabric)
    if FileAccess.file_exists(ROOT+"faden.png"):
        material.set_shader_parameter("textile",Packed.texture(ROOT+"faden.png"))
    material.set_shader_parameter("dressed",true)
    material.set_meta(&"garderobe",index)
    body.material_override=material
    return true
