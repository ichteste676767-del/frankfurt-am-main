extends RefCounted

const PATH := "res://content/atmosphaere/licht.feld"
# Keep a single 1.32 m CPU plane for sparse exposure readings. Never download GPU textures.
var street: Image
var sky: ImageTexture3D
var rooms: ImageTexture3D
var contact: ImageTexture
var area: Rect2
var district: Image
var lights: Array[ImageTexture]=[]

func _interiors() -> void:
    # One trilinear texture shared by all actors. Its lower eight slices
    # store energy and aperture, the upper eight store the first moment.
    const ARCADE:=40*196*4
    const BAR:=40*28*4
    var k:=FileAccess.get_file_as_bytes("res://content/kaiser/raum.zst").decompress(ARCADE*16,FileAccess.COMPRESSION_ZSTD)
    var b:=FileAccess.get_file_as_bytes("res://content/kneipe/raum.zst").decompress(BAR*16,FileAccess.COMPRESSION_ZSTD)
    if k.size()!=ARCADE*16 or b.size()!=BAR*16:
        push_error("Lichtfelder der Innenräume fehlen")
        return
    var planes: Array[Image]=[]
    for i in 16:
        var plane:=k.slice(i*ARCADE,(i+1)*ARCADE)
        plane.append_array(b.slice(i*BAR,(i+1)*BAR))
        planes.append(Image.create_from_data(40,224,false,Image.FORMAT_RGBA8,plane))
    rooms=ImageTexture3D.new()
    if rooms.create(Image.FORMAT_RGBA8,40,224,16,false,planes)!=OK:
        push_error("Innenlicht konnte nicht übertragen werden")
        return
    RenderingServer.global_shader_parameter_set("ffm_rooms",rooms)

func _plane(key: String,path: String,width: int,height: int) -> Image:
    var file:=FileAccess.get_file_as_bytes("res://content/atmosphaere/"+path+".zst")
    var plane:=Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,file.decompress(4*width*height,FileAccess.COMPRESSION_ZSTD))
    var tex:=ImageTexture.create_from_image(plane)
    lights.append(tex)
    RenderingServer.global_shader_parameter_set(key,tex)
    return plane

func load_data() -> void:
    if DisplayServer.get_name()=="headless" or OS.has_environment("ASTRA_NO_LIGHT"):
        return
    var file:=FileAccess.open(PATH,FileAccess.READ)
    if not file:
        push_error("Umgebungslicht fehlt")
        return
    var n:=file.get_32()
    var raw:=file.get_buffer(file.get_length()-4).decompress(n,FileAccess.COMPRESSION_ZSTD)
    assert(raw.size()==n)
    var w:=raw.decode_s32(8)
    var h:=raw.decode_s32(12)
    var y:=raw.decode_s32(16)
    var s:=raw.decode_s32(20)
    assert(n==24+w*h*(4*y+s*s) and y==8)
    area=Rect2(raw.decode_s32(0),raw.decode_s32(4),w,h)
    var images: Array[Image]=[]
    var a:=24
    for i in y:
        images.append(Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,raw.slice(a,a+w*h*4)))
        a+=w*h*4
    street=images[1]
    _interiors()
    sky=ImageTexture3D.new()
    var result:=sky.create(Image.FORMAT_RGBA8,w,h,y,false,images)
    if result!=OK:
        push_error("Lichtfeld konnte nicht übertragen werden")
        return
    var ground:=Image.create_from_data(w*s,h*s,false,Image.FORMAT_R8,raw.slice(a))
    ground.generate_mipmaps()
    contact=ImageTexture.create_from_image(ground)
    district=_plane("ffm_junction","viertel",2496,3200)
    _plane("ffm_signs","lichtschrift",2112,1472)
    var feet:=FileAccess.get_file_as_bytes("res://content/atmosphaere/anschluss.zst").decompress(6400*12672,FileAccess.COMPRESSION_ZSTD)
    if feet.size()!=6400*12672:
        push_error("Schatten an den Gebäudesockeln fehlen")
        return
    var base:=Image.create_from_data(6400,12672,false,Image.FORMAT_R8,feet)
    var base_tex:=ImageTexture.create_from_image(base)
    lights.append(base_tex)
    RenderingServer.global_shader_parameter_set("ffm_base",base_tex)
    RenderingServer.global_shader_parameter_set("ffm_sky",sky)
    RenderingServer.global_shader_parameter_set("ffm_ground",contact)
    RenderingServer.global_shader_parameter_set("ffm_area",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))

func openness(p: Vector3) -> float:
    var st:=Vector2(p.x,p.z)-area.position-Vector2(.5,.5)
    if not street or st.x<.0 or st.y<.0 or st.x>=area.size.x-1. or st.y>=area.size.y-1.:
        if not district:
            return 1.
        var q:=(Vector2(p.x,p.z)+Vector2(3264.,1216.))*.5-Vector2(.5,.5)
        if q.x<0. or q.y<0. or q.x>=2495. or q.y>=3199.:
            return 1.
        var ix:=int(q.x)
        var iz:=int(q.y)
        var lo:=lerpf(district.get_pixel(ix,iz).r,district.get_pixel(ix+1,iz).r,q.x-ix)
        var hi:=lerpf(district.get_pixel(ix,iz+1).r,district.get_pixel(ix+1,iz+1).r,q.x-ix)
        return lerpf(lerpf(lo,hi,q.y-iz),1.,smoothstep(3.,29.,p.y))
    var x:=int(st.x)
    var z:=int(st.y)
    var a:=lerpf(street.get_pixel(x,z).r,street.get_pixel(x+1,z).r,st.x-x)
    var b:=lerpf(street.get_pixel(x,z+1).r,street.get_pixel(x+1,z+1).r,st.x-x)
    return lerpf(lerpf(a,b,st.y-z),1.,smoothstep(4.,25.,p.y))

func release() -> void:
    street=null
    if rooms:
        RenderingServer.global_shader_parameter_set("ffm_rooms",null)
        rooms=null
    if sky:
        district=null
        RenderingServer.global_shader_parameter_set("ffm_base",null)
        RenderingServer.global_shader_parameter_set("ffm_signs",null)
        RenderingServer.global_shader_parameter_set("ffm_junction",null)
        lights.clear()
        RenderingServer.global_shader_parameter_set("ffm_area",Vector4.ZERO)
        RenderingServer.global_shader_parameter_set("ffm_sky",null)
        RenderingServer.global_shader_parameter_set("ffm_ground",null)
        sky=null
        contact=null
