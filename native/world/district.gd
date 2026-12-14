extends Node3D
const Weather = preload("res://fx/weather.gd")
const River = preload("res://river/main.gd")
const Landmarks = preload("res://world/landmarks.gd")
const MODULES = {
    "river":"res://river/main.gd",
    "schifffahrt":"res://river/schifffahrt.gd",
    "landmarks":"res://world/landmarks.gd",
    "boden":"res://world/boden.gd",
    "strassenprofil":"res://world/strassenprofil.gd",
    "hauser":"res://world/hauser.gd",
    "kneipe":"res://kneipe/kneipe.gd",
    "kaiserstrasse":"res://kaiserstrasse/kaiserstrasse.gd",
    "kaiser":"res://kaiser/kaiser.gd",
    "umkreis":"res://world/umkreis.gd",
    "suedfassaden":"res://world/suedfassaden.gd",
    "suedleben":"res://world/suedleben.gd",
    "hochhaus":"res://world/hochhaus.gd",
    "waldstadion":"res://world/waldstadion.gd",
    "alltag":"res://world/alltag.gd",
    "milieu":"res://world/milieu.gd",
    "markt":"res://world/markt.gd",
    "laden":"res://street/laden.gd",
    "kirche":"res://world/kirche.gd",
    "kaufhaus":"res://world/kaufhaus.gd",
    "platz":"res://world/platz.gd",
    "strasse":"res://world/strasse.gd",
    "vorplatz":"res://world/vorplatz.gd",
    "tram":"res://world/tram.gd",
    "passage":"res://world/passage.gd",
    "baum":"res://world/baum.gd",
    "uferpark":"res://world/uferpark.gd",
    "spuren":"res://world/spuren.gd"
}
var bounce:=preload("res://fx/abstrahlung.gd").new()
var irradiance:=preload("res://fx/lichtraum.gd").new()
var street_glass:=preload("res://fx/spiegelstadt.gd").new()
var weather: Weather
var sectors: Dictionary
var river: River
var day_rate := 0.
var metrics: Dictionary

func setup(time := 16.3, drops := .0, quality := 2, subset := PackedStringArray()) -> void:
    irradiance.load_data()
    bounce.setup()
    weather = Weather.new()
    add_child(weather)
    add_child(street_glass)
    weather.setup(quality)
    weather.set_weather(time,drops)
    bounce.update(weather)
    for k in MODULES:
        if subset.size() > 0 and not k in subset:
            continue
        install(k)

func install(k: String) -> void:
    if sectors.has(k):
        return
    var started := Time.get_ticks_msec()
    var script = load(MODULES[k])
    if not script:
        push_error("Nicht verfügbar: "+k)
        return
    var element = script.new()
    element.name = k
    add_child(element)
    sectors[k] = element
    element.setup()
    if k=="hauser":
        if sectors.has("boden"):
            element.bind_south(sectors.boden._south)
        street_glass.setup(element)
        if sectors.has("landmarks"):
            preload("res://world/fenster.gd").prepare(sectors.landmarks,element,street_glass)
    elif k=="markt":
        for mat in element.mats.values():
            if mat is ShaderMaterial:
                street_glass.bind_surface(mat)
    elif k=="kaufhaus":
        street_glass.bind_surface(element.surfaces[1])
    if k == "river":
        river = element
    metrics[k] = Time.get_ticks_msec()-started

func tick(dt: float,cam: Vector3,player: Vector3) -> void:
    weather.altitude(cam.y>110.)
    weather.tick(dt,day_rate)
    street_glass.update(cam,weather)
    bounce.update(weather)
    if sectors.has("strasse"):
        sectors.strasse.photocell=weather.street_lights
    if sectors.has("laden"):
        sectors.laden.photocell=weather.street_lights
    for s in sectors.values():
        s.tick(dt,cam,player,weather.rain,weather.daylight)

func _exit_tree() -> void:
    bounce.release()
    irradiance.release()
