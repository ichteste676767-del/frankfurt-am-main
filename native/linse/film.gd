extends RefCounted

## A roll belongs to this play session. Only an explicit export of the selected
## print touches disk. No import, index file, cache, persistent counter or scan.
const WINDOW:=12
const PIXELS:=24_000_000
const FORMATS:=["Vollbild","4 : 5","Quadrat","Scope"]
const ASPECT:=[.0,.8,1.,2.39]
const STOCK:=["Klar","Spätsommer","Silber","Nachtbus","Kirmes"]
const DEST:="user://Fotos"

class Print:
    var texture: ImageTexture
    var thumb: ImageTexture
    var description: String
    var number: int
    var filename:=""
    var area: int

var rolls: Array[Print]=[]
var index:=0
var serial:=0
var _pixels:=0
var strips: Array[Image]=[]

static func gate(size: Vector2,format: int) -> Rect2:
    var target:=size
    if format:
        var ratio: float=ASPECT[format]
        target=Vector2(minf(size.x,size.y*ratio),minf(size.y,size.x/ratio))
    return Rect2((size-target)*.5,target)

# The viewfinder and the final pixels share these exact crop boundaries.
static func crop(frame: Image,format: int,strip: bool) -> Image:
    if frame==null or frame.is_empty():
        return null
    var rect:=gate(frame.get_size(),format)
    var shot:=frame if format==0 else frame.get_region(Rect2i(rect.position.round(),rect.size.floor()))
    if shot.is_empty(): return null
    shot.convert(Image.FORMAT_RGBA8)
    var size:=shot.get_size()
    var limit:=1_150_000. if strip else 4_200_000.
    var scale:=minf(sqrt(limit/(float(size.x)*size.y)),(1480. if strip else 3072.)/maxi(size.x,size.y))
    if scale<1.:
        shot.resize(maxi(1,roundi(size.x*scale)),maxi(1,roundi(size.y*scale)),Image.INTERPOLATE_BILINEAR)
    return shot

# Contact print on warm paper. Keep it legible in either orientation, even
# if the window was resized between exposures. Never stretch a face.
static func triptych(frames: Array[Image]) -> Image:
    var size:=frames[0].get_size()
    var row:=size.x<=size.y
    var border:=maxi(3,roundi(.027*mini(size.x,size.y)))
    var gap:=maxi(2,roundi(border*.52))
    var step:=Vector2i(size.x+gap,0) if row else Vector2i(0,size.y+gap)
    var margin:=Vector2i(border,border)
    var out_size:=size+2*step+2*margin
    var print:=Image.create_empty(out_size.x,out_size.y,false,Image.FORMAT_RGBA8)
    print.fill(Color("f8efdb"))
    for i in frames.size():
        var shot:=frames[i]
        if shot.get_size()!=size:
            var region:=shot.get_size()
            region.x=mini(region.x,maxi(1,roundi(region.y*float(size.x)/size.y)))
            region.y=mini(region.y,maxi(1,roundi(region.x*float(size.y)/size.x)))
            shot=shot.get_region(Rect2i((shot.get_size()-region)/2,region))
            shot.resize(size.x,size.y,Image.INTERPOLATE_BILINEAR)
        print.blit_rect(shot,Rect2i(Vector2i.ZERO,size),margin+step*i)
    return print

func develop(frame: Image,details: String) -> void:
    var photo:=Print.new()
    photo.texture=ImageTexture.create_from_image(frame)
    photo.area=frame.get_width()*frame.get_height()
    # Do not alias a multi-megapixel image down to a contact-sheet cell.
    # The card is also used for the short post-shutter review.
    var reduction:=218./maxi(frame.get_width(),frame.get_height())
    if reduction<1.:
        var small:=frame.duplicate() as Image
        small.resize(maxi(1,roundi(frame.get_width()*reduction)),maxi(1,roundi(frame.get_height()*reduction)),Image.INTERPOLATE_TRILINEAR)
        photo.thumb=ImageTexture.create_from_image(small)
    else:
        photo.thumb=photo.texture
    photo.description=details
    serial+=1
    photo.number=serial
    while not rolls.is_empty() and (rolls.size()>=WINDOW or _pixels+photo.area>PIXELS):
        _pixels-=rolls.pop_front().area
    rolls.append(photo)
    _pixels+=photo.area
    index=rolls.size()-1

func current() -> Print:
    return rolls[index] if not rolls.is_empty() else null

func browse(step: int) -> void:
    if not rolls.is_empty():
        index=wrapi(index+step,0,rolls.size())

func export_current() -> String:
    if rolls.is_empty(): return "Noch kein Bild im Album"
    var photo:=current()
    if not photo.filename.is_empty():
        return "Schon gespeichert    "+photo.filename
    if DirAccess.make_dir_recursive_absolute(DEST)!=OK:
        return "Fotoordner nicht verfügbar"
    var stamp:=Time.get_datetime_string_from_system().replace(":","").replace("T","_")
    var name:="Frankfurt_%s_%03d"%[stamp,photo.number]
    var file:=name+".png"
    var suffix:=0
    while FileAccess.file_exists(DEST+"/"+file):
        suffix+=1
        file=name+"_"+str(suffix)+".png"
    var image:=photo.texture.get_image()
    if image==null or image.is_empty() or image.save_png(DEST+"/"+file)!=OK:
        return "Speichern fehlgeschlagen"
    photo.filename=file
    return "Gespeichert    Fotos/"+file
