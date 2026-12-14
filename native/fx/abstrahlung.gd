extends RefCounted
# Per-cell daylight, with two time slices resident at most. Each slice carries
# mean radiance and its angular moment, plus sky and local occlusion estimates.
const HOME:="res://content/atmosphaere/"
const CROSSOVER:=.13
var keys:=PackedFloat32Array()
var buffers: Dictionary={}
var shape: Vector3i
var previous:=Vector3.INF
var strength:=1.
var artificial:=false
var attached:=false
var active:=false
var _bound:=Vector2i(-2,-2)

func setup() -> void:
    if DisplayServer.get_name()=="headless" or OS.has_environment("ASTRA_NO_BOUNCE"):
        return
    if not FileAccess.file_exists(HOME+"lichtzeiten.json"):
        return
    var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HOME+"lichtzeiten.json"))
    keys=PackedFloat32Array(data.hours)
    shape=Vector3i(data.size[0],data.size[1],data.size[2])
    var west: Dictionary=data.get("west",{})
    var rows:=int(west.get("rows",0))
    if keys.is_empty() or shape!=Vector3i(512,704+rows,7) or rows not in [0,256]:
        push_error("Unvollständiges Tageslicht")
        keys.clear()
        return
    var regions:=Vector4(.0,.0,704./shape.y,.0)
    if rows>0 and not OS.has_environment("ASTRA_NO_WEST"):
        regions=Vector4(west.origin[0],west.origin[1],704./shape.y,float(rows)/shape.y)
    RenderingServer.global_shader_parameter_set("ffm_west",regions)
    if OS.has_environment("ASTRA_BOUNCE"):
        strength=clampf(float(OS.get_environment("ASTRA_BOUNCE")),.0,2.)
    artificial=FileAccess.file_exists(HOME+"sonne_0.bin") and not OS.has_environment("ASTRA_NO_LAMPS")
    attached=true

func _read(i: int) -> ImageTexture3D:
    if buffers.has(i):
        return buffers[i]
    var stamp:=0 if i<0 else roundi(keys[i]*100.)
    var f:=FileAccess.open(HOME+("sonne_%d.bin"%stamp),FileAccess.READ)
    if not f:
        push_error("Fehlender Sonnenstand "+str(keys[i]))
        return null
    var size:=f.get_32()
    var plane:=shape.x*shape.y*4
    if size!=plane*shape.z*2:
        push_error("Unerwartete Feldgröße")
        return null
    var bytes:=f.get_buffer(f.get_length()-4).decompress(size,FileAccess.COMPRESSION_ZSTD)
    if bytes.size()!=size:
        push_error("Beschädigtes Lichtfeld")
        return null
    var images: Array[Image]=[]
    for z in range(shape.z*2):
        images.append(Image.create_from_data(shape.x,shape.y,false,Image.FORMAT_RGBA8,bytes.slice(plane*z,plane*(z+1))))
    var texture:=ImageTexture3D.new()
    if texture.create(Image.FORMAT_RGBA8,shape.x,shape.y,shape.z*2,false,images)!=OK:
        push_error("Lichtfeld konnte nicht übertragen werden")
        return null
    buffers[i]=texture
    return texture

func update(weather) -> void:
    if not attached:
        return
    var t: float=weather.hours
    var state:=Vector3(t,weather.rain,weather.cover)
    # A minute of simulated time takes 12 seconds. Quantization to fractions
    # of a second avoids uploading the same pair of volumes every physics tick.
    if absf(previous.x-state.x)<.000114 and previous.y==state.y and previous.z==state.z:
        return
    previous=state
    var daylight: float=weather.daylight
    if daylight<.01 and not artificial:
        _unbind()
        return
    var hi:=clampi(keys.bsearch(t),0,keys.size()-1)
    var lo:=maxi(0,hi-1)
    var blend:=.0
    if lo!=hi:
        # Settle the two end intervals before their free slot changes from
        # the adjacent solar volume to a lamp volume, without a light jump.
        var start:=keys[lo]+(CROSSOVER if artificial and lo==0 else .0)
        var end:=keys[hi]-(CROSSOVER if artificial and hi==keys.size()-1 else .0)
        blend=clampf((t-start)/maxf(.001,end-start),.0,1.)
        if blend>.998:
            lo=hi
            blend=.0
        elif blend<.002:
            hi=lo
            blend=.0
    # Keep one daylight volume for its sky visibility even after sunset.
    # Use the second slot for practical lights as soon as the last solar
    # exposure settles. A negative blend selects additive lamp irradiance.
    if artificial and (t<keys[0]+CROSSOVER or t>keys[-1]-CROSSOVER):
        var dusk:=t>keys[-1]-CROSSOVER
        var ramp:=smoothstep(keys[-1]-CROSSOVER,keys[-1],t) if dusk else 1.-smoothstep(keys[0],keys[0]+CROSSOVER,t)
        var night:=ramp*(.23+.77*(1.-smoothstep(.08,.99,daylight)))
        lo=keys.size()-1 if dusk else 0
        hi=-1
        blend=-night*strength*(1.57+weather.rain*.13)
    var lower:=_read(lo)
    var upper:=_read(hi)
    if not lower or not upper:
        _unbind()
        return
    for i in buffers.keys():
        if i!=lo and i!=hi:
            buffers.erase(i)
    var direct: Color=weather.sun.light_color.srgb_to_linear()*weather.sun.light_energy
    direct*=.72*strength*daylight*(1.-weather.rain*.258)
    var fill: Color=weather.env.ambient_light_color.srgb_to_linear()*weather.env.ambient_light_energy
    if _bound.x!=lo:
        RenderingServer.global_shader_parameter_set("ffm_bounce_a",lower)
    if _bound.y!=hi:
        RenderingServer.global_shader_parameter_set("ffm_bounce_b",upper)
    _bound=Vector2i(lo,hi)
    RenderingServer.global_shader_parameter_set("ffm_direct",Vector4(direct.r,direct.g,direct.b,blend))
    RenderingServer.global_shader_parameter_set("ffm_diffuse",Vector4(fill.r,fill.g,fill.b,1. if artificial else daylight))
    active=true

func _unbind() -> void:
    if active:
        RenderingServer.global_shader_parameter_set("ffm_direct",Vector4.ZERO)
        RenderingServer.global_shader_parameter_set("ffm_diffuse",Vector4.ZERO)
        RenderingServer.global_shader_parameter_set("ffm_bounce_a",null)
        RenderingServer.global_shader_parameter_set("ffm_bounce_b",null)
        active=false
    _bound=Vector2i(-2,-2)
    buffers.clear()

func release() -> void:
    _unbind()
    if attached:
        RenderingServer.global_shader_parameter_set("ffm_west",Vector4(.0,.0,1.,.0))
    attached=false
