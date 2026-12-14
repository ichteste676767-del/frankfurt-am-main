extends RefCounted
## Resolve at the posed sole, not at the last room/traffic scan. Keep the
## material of the contact separate from the air around the listener.
const Indoor = preload("res://world/innenraum.gd")
const Station = preload("res://hbf/lage.gd")
const Profile = preload("res://world/trittprofil.gd")
const Part = Profile.Part

var material := "platten"
var detail := ""
var room := ""
var reflection := .0
var outdoors := true
var water := .0
var pool := .0

func sample(game, film, point: Vector3, street: String, local: bool) -> void:
    material = street
    detail = ""
    room = ""
    reflection = .0
    outdoors = false
    water = .0
    pool = .0
    var sectors: Dictionary = game.city.sectors
    if Station.covered(point):
        var x := Station.local(point).x
        material = "platten" if x < -55.94 else "fliese"
        room = "halle"
        reflection = (.34 if x < -55.94 else .46) * smoothstep(.0,3.8,.52-x)
        return
    if point.x > -720. and point.x < -615. and point.z > -81. and point.z < 44.:
        var inn = sectors.get("kneipe")
        if inn and inn.inside(point):
            var q: Vector3 = inn.to_local(point)
            # Gleis 13 has six glazed tiles at the opening, a brass trim
            # and boards from there to the bar (kneipe-bau.mjs).
            var tile := absf(q.x) < 1.28 and -q.z < 1.74
            material = "fliese" if tile else "steg"
            detail = "" if tile else "diele"
            room = "kammer"
            reflection = .21 if tile else .12
            return
        var arcade = sectors.get("kaiser")
        if arcade and arcade.inside(point):
            var q: Vector3 = arcade.to_local(point)
            room = "passage"
            material = "fliese"
            reflection = .41 if -q.z < 9. or -q.z > 88. else .29
            return
    for shop in game.service.hosts:
        if not Indoor.STORES.has(shop.id):
            continue
        var d: Vector3 = point-shop.door
        if d.length_squared() > 144. or absf(d.y) > 3.:
            continue
        var into := -d.dot(shop.facing)
        var side := absf(d.dot(Vector3.UP.cross(shop.facing)))
        var size: Vector2 = Indoor.STORES[shop.id]
        if into <= .0 or into > size.y+.1 or side > size.x:
            continue
        room = "kammer"
        material = "fliese"
        # Same ridges sampled by the wet footprint effect.
        if into > .21 and into < 1.967 and side < .906:
            detail = "matte"
        reflection = .08 if detail == "matte" else .23
        return
    if Indoor.depth(sectors,point) > .04:
        material = "fliese"
        room = "passage" if point.y < -.46 else "kammer"
        reflection = .22
        return
    outdoors = true
    var ground = sectors.get("boden")
    if local and ground and "footprint" in ground and absf(point.y) < .44:
        _street(ground.footprint,Vector2(point.x,point.z))
    if material in ["gras","kies"] or point.y < -.2 or point.y > 1.82:
        return
    var rain: float = game.city.weather.rain
    var film_level: float = ground.retained_water() if ground and ground.has_method("retained_water") else rain
    water = maxf(rain,film_level)
    if water > .08:
        var exposure := Indoor.Eaves.exposure(point)
        pool = film.depth(Vector2(point.x,point.z),water) * exposure
        water *= .24+.76*exposure

# The foot solver has already populated the local strips. Read them
# without changing its focus, sweep or underfoot cache. Test the ellipse
# for covers and the sheared ends of each stretch of tram rail.
func _street(profile: Profile, p: Vector2) -> void:
    for strip in profile._near:
        var kind := strip.section.part
        # PLATE also includes tactile concrete and asphalt repairs.
        if kind == Part.PAINT or kind == Part.PLATFORM or kind == Part.PLATE:
            continue
        var dp := p-strip.center
        var z := strip.across.dot(dp)
        if z < strip.section.low or z > strip.section.high:
            continue
        var x := strip.along.dot(dp)
        if x < strip.shift.x*z-strip.radius or x > strip.shift.y*z+strip.radius:
            continue
        if kind in [Part.KERB,Part.CITY_KERB]:
            material = "platten"
            continue
        if kind in [Part.COVER,Part.CITY_COVER] and x*x/(strip.radius*strip.radius)+4.*z*z > 1.:
            continue
        if kind == Part.RAIL:
            var k := clampi(roundi((z-strip.section.low)*1000.),0,strip.section.heights.size()-1)
            if strip.section.heights[k] < .004:
                continue
        detail = "guss"
        return
