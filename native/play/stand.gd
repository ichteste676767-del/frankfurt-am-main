extends Node
## A short interaction on the existing shopping floor. A single owner
## of player controls is selected by the passage at the nearest station.
var game
var venue
var site:=""
var active:=false

func setup(app) -> void:
    game=app
    venue=app.city.sectors.kaiser

func stations() -> Dictionary:
    # Each entry maps a world spot name to [action label, reach in metres].
    return {}

func begin(at: String) -> void:
    site=at
    active=true

func key(_k: Key) -> void:
    pass

func step(_dt: float,_move: Vector2) -> void:
    pass

func drive(_dt: float,_move: Vector2) -> bool:
    # Return true only if this activity advanced the avatar and camera.
    return false

func draw(_display) -> void:
    pass

func finish() -> void:
    site=""
    active=false
