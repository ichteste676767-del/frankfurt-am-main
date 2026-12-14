extends RefCounted
## Pre-decode only once the player is on the southern approach. This worker
## never touches the scene tree, RenderingServer or the live audio mixer.
const Packed=preload("res://packed.gd")
const PATH="res://content/waldstadion/"
var _worker:=Thread.new()
var _images: Dictionary={}
var arena: Packed
var movie: Packed
var _ready:=false

func _read(file: String) -> void:
    var image:=Packed.image(PATH+file)
    Packed.prepare(image)
    _images[file]=image

func _decode() -> void:
    arena=Packed.new(PATH+"arena.bau")
    movie=Packed.new(PATH+"spiel.tag")
    for filename: String in arena.header.images:
        _read(filename)
    for filename in ["ao.png","stand.webp","jubel.webp","ende.webp","fans.webp","ball.png","heim.jpg",
            "heim_b.jpg","gast.jpg","gast_b.jpg","tor_heim.jpg","tor_gast.jpg","schiri.jpg"]:
        _read(filename)
    _ready=true

func start() -> void:
    if _worker.is_started() or _ready:
        return
    if _worker.start(_decode,Thread.PRIORITY_LOW)!=OK:
        _decode()

func finish() -> void:
    if _worker.is_started():
        _worker.wait_to_finish()
    elif not _ready:
        _decode()

func texture(filename: String) -> Texture2D:
    var image: Image=_images[filename]
    _images.erase(filename)
    return ImageTexture.create_from_image(image)
