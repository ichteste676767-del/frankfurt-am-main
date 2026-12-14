extends Node3D
## Shared off-screen geometry for windows, vehicle paint and glass.
const PATH:="res://content/haus/spiegel.feld"
const POOL:=10
const CELL:=24.
var field: ImageTexture
var planes: ImageTexture
var bounds: Vector4
var facades: Texture2DArray
var shops: Texture2DArray
var receivers: Array[ShaderMaterial]=[]
var bins: Dictionary={}
var lamps: Array[SpotLight3D]=[]
var _weather:=Vector4.INF
var _eye:=Vector3.INF

func setup(blocks) -> void:
    if DisplayServer.get_name()=="headless" or not FileAccess.file_exists(PATH):
        return
    var file:=FileAccess.open(PATH,FileAccess.READ)
    var data: Dictionary=JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
    var size:=int(data.width)
    var lines:=int(data.lines)
    var count:=size*size*4
    var raw:=file.get_buffer(file.get_length()-file.get_position()).decompress(count+16384*lines,FileAccess.COMPRESSION_ZSTD)
    if raw.size()!=count+16384*lines:
        push_error("Ungültige Fassadendaten")
        return
    field=ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,raw.slice(0,count)))
    planes=ImageTexture.create_from_image(Image.create_from_data(1024,lines,false,Image.FORMAT_RGBAF,raw.slice(count)))
    bounds=Vector4(data.bounds[0],data.bounds[1],data.bounds[2],data.bounds[3])
    facades=blocks.texture_atlas("facades")
    shops=blocks.texture_atlas("shops")
    bind_surface(blocks._materials[0])
    for row in data.lamps:
        var p:=Vector3(row[0],row[1],row[2])
        var axis:=Vector3(row[3],-.49,row[4]).normalized()
        var tint:=Color("c7e4ff") if int(row[5]) in [0,5,6,9,11] else Color("ffbe7b")
        if p.x< -360. and p.x> -890. and p.z> -235. and p.z<255. and int(row[5]) in [1,9,10,11,12]:
            tint=[Color("ff1041"),Color("ff2062"),Color("c320ff")][int(row[7])%3]
        tint=tint.lerp(Color("ffe7c0"),.45*float(row[7])/255.)
        add_source(p,axis,tint,clampf(row[6]*.41,.7,1.7))
    for i in POOL:
        var lamp:=SpotLight3D.new()
        lamp.visible=false
        lamp.light_bake_mode=Light3D.BAKE_DISABLED
        lamp.spot_angle=68.
        lamp.spot_angle_attenuation=1.42
        lamp.spot_range=6.9
        lamp.spot_attenuation=1.31
        lamp.light_specular=.48
        lamp.light_volumetric_fog_energy=.25
        add_child(lamp)
        lamps.append(lamp)

func add_source(at: Vector3,direction: Vector3,tint: Color,power: float) -> void:
    var key:=Vector2i((Vector2(at.x,at.z)/CELL).floor())
    if not bins.has(key):
        bins[key]=[]
    bins[key].append([at,direction,tint,power])

func bind_surface(mat: ShaderMaterial) -> void:
    if not field:
        return
    for pair in [["wall_distance",field],["wall_planes",planes],["wall_bounds",bounds],["facades",facades],["shops",shops]]:
        mat.set_shader_parameter(pair[0],pair[1])
    receivers.append(mat)
    _weather=Vector4.INF

func update(eye: Vector3,weather) -> void:
    if not field:
        return
    var key:=Vector4(weather.hours,weather.rain,weather.cover,weather.quality)
    var changed:=not _weather.is_finite() or key.distance_squared_to(_weather)>.00004
    if not changed and _eye.distance_squared_to(eye)<.34:
        return
    _eye=eye
    var shop:=maxf(1.-weather.daylight,weather.twilight*.79)
    var power: float=.94+shop*3.48+weather.cover*.42
    if changed:
        _weather=key
        var sun: Vector3=weather.sun.global_basis.z
        for mat in receivers:
            mat.set_shader_parameter("street_sun",Vector4(sun.x,sun.y,sun.z,weather.sun.light_energy))
            mat.set_shader_parameter("street_light",Vector3(weather.daylight,shop,weather.quality))
    var near: Array=[]
    var tile:=Vector2i((Vector2(eye.x,eye.z)/CELL).floor())
    if weather.quality>0 and eye.y<22.:
        for i in range(-1,2):
            for j in range(-1,2):
                for source: Array in bins.get(tile+Vector2i(i,j),[]):
                    var d:=eye.distance_squared_to(source[0])
                    if d<484.:
                        near.append([d,source])
    near.sort_custom(func(a,b):return a[0]<b[0])
    var slots:=mini(POOL,weather.quality*3+2)
    var limit:=float(near[slots][0]) if near.size()>slots else 484.
    for i in POOL:
        var light:=lamps[i]
        light.visible=i<mini(near.size(),slots)
        if light.visible:
            var item: Array=near[i][1]
            light.transform=Transform3D(Basis.looking_at(item[1],Vector3.UP),item[0])
            light.light_color=item[2]
            light.light_energy=power*item[3]*(1.-smoothstep(limit*.46,limit,near[i][0]))
