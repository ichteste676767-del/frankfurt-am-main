extends RefCounted
## Physical cover at street level. A door is a continuous change of
## acoustics. Keep rain on the pavement visible through the opening.
const Station=preload("res://hbf/lage.gd")
const Eaves=preload("res://fx/regen_dach.gd")
const STORES:={"kranz":Vector2(5.79,7.81),"mainkauf":Vector2(4.83,8.38)}

static func depth(sectors: Dictionary,p: Vector3) -> float:
    if p.y>3.99:
        if absf(p.x+270.8)<17. and absf(p.z+435.7)<17.:
            var tower:=Vector2(p.x+270.8,p.z+435.7)
            if p.y>178.68 and p.y<182.98 and tower.length_squared()<16.66*16.66:
                return 1.
            # Inside the closed lift shaft the street mix must stay
            # sheltered all the way up. Only the observation deck is open.
            if p.y<197.68 and tower.length_squared()<8.35*8.35: return 1.
            if p.y<200.39 and tower.length_squared()<4.47*4.47:
                return 1.-smoothstep(3.82,4.47,tower.length())
        return .0
    if p.z< -488. and p.z> -659. and p.x>136. and p.x<322. and p.y<-.46:
        return smoothstep(.34,2.,-p.y)
    if p.y<-.29:
        return .0
    if absf(p.x+281.)<9. and absf(p.z+430.)<8.:
        return preload("res://pforte/schnitt.gd").depth(p)
    if p.x< -833.:
        return Station.shelter(p)
    if p.x< -615. and p.x> -720. and p.z<44. and p.z> -81.:
        var gallery=sectors.get("kaiser")
        if gallery and gallery.inside(p):
            var d: float=-gallery.to_local(p).z
            return smoothstep(.0,2.24,minf(d,98.-d))
        var inn=sectors.get("kneipe")
        if inn:
            return inn.depth(p)
    var street=sectors.get("laden")
    if street:
        for shop in street.services:
            var dim: Vector2=STORES.get(shop.id,Vector2.ZERO)
            var dp: Vector3=p-shop.door
            if dp.length_squared()>144. or absf(dp.y)>3.:
                continue
            var into: float=-dp.dot(shop.facing)
            if into>.0 and into<dim.y+.08 and absf(dp.dot(Vector3.UP.cross(shop.facing)))<dim.x:
                return smoothstep(.0,1.36,into)
    return .0

static func rain(sectors: Dictionary,p: Vector3,sky: float) -> float:
    if sky<=.001:
        return .0
    var closed:=depth(sectors,p)
    if closed>=.394:
        return .0
    return sky*(1.-smoothstep(.0,.394,closed))*Eaves.exposure(p)
