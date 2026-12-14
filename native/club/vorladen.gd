extends RefCounted

# Only this object and its own file buffers are touched by the worker.
# Texture upload, nodes and rendering resources stay on the main thread.
const Packed=preload("res://packed.gd")
const BASE="res://content/club/"
const ARTISTS:=["samira","amara","jade","nadia"]
const ROOM:=["strasse","karte","bar","marke","ausgang","privat","glanz","galerie",
    "floor","floor_nor","licht","walnut","walnut_nor","wallpaper","velvet","velvet_blue",
    "velvet_nor","carpet","carpet_nor","marble","onyx","mainblick"]
var _worker:=Thread.new()
var _images: Dictionary
var _files: Dictionary
var textures: Dictionary

func start() -> void:
    if _worker.start(_decode,Thread.PRIORITY_LOW)!=OK:
        _decode()

func _image(key: String) -> void:
    var pic:=Packed.image(BASE+key+".webp")
    Packed.prepare(pic)
    _images[key]=pic

func _read(key: String) -> void:
    _files[key]=Packed.new(BASE+key+".pack")

func _decode() -> void:
    for key in ROOM:
        _image(key)
    _read("saal")
    _read("loge")
    for artist: String in ARTISTS:
        for suffix: String in ["_suit","_face","_licht"]:
            _image(artist+suffix)
        _read(artist)
        _read(artist+"_schnitt")
        _read(artist+"_solo")
        if artist!="nadia":
            _read(artist+"_revue")

func finish() -> void:
    if _worker.is_started():
        _worker.wait_to_finish()

func upload() -> void:
    finish()
    for key in _images.keys():
        textures[key]=ImageTexture.create_from_image(_images[key])
        _images.erase(key)

func take(key: String) -> Packed:
    var data: Packed=_files.get(key)
    _files.erase(key)
    return data if data else Packed.new(BASE+key+".pack")

func texture(key: String) -> Texture2D:
    if not textures.has(key):
        textures[key]=Packed.texture(BASE+key+".webp")
    return textures[key]
