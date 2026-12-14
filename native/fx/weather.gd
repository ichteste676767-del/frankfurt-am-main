extends Node3D
const Wolken = preload("res://fx/wolken.gd")
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var dome: WorldEnvironment
var daylight := 1.
var street_lights := .0
var twilight := .0
var rain := .0
var hours := 16.4
var cover := .05
var quality := 2
var base_exposure:=1.0
var _ambient := 0.
var _weather_key := Vector3(-1.,-1.,-1.)
var _eclipse := 0.
var _high:=false

func setup(level := 2) -> void:
    dome = WorldEnvironment.new()
    env = Environment.new()
    var dome_sky := Sky.new()
    sky = ShaderMaterial.new()
    Wolken.bind(sky)
    dome_sky.sky_material = sky
    dome_sky.radiance_size = Sky.RADIANCE_SIZE_256
    dome_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
    env.sky = dome_sky
    env.background_mode = Environment.BG_SKY
    env.background_energy_multiplier = 1.
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_AGX
    env.tonemap_white = 6.
    env.adjustment_enabled = true
    env.adjustment_contrast = 1.026
    env.adjustment_saturation = 1.055
    # Street-scale occlusion is already present in the two light volumes.
    # Keep this pass short enough to resolve hands, clothing and window reveals.
    env.ssao_radius = 1.04
    env.ssao_intensity = 2.45
    env.ssao_power = 1.83
    env.ssao_horizon = .044
    env.ssao_light_affect = .42
    env.ssao_detail = 1.21
    env.ssil_radius = 3.2
    env.ssil_intensity = .84
    env.ssil_sharpness = .91
    env.ssr_max_steps = 54
    env.ssr_depth_tolerance = .28
    env.ssr_fade_in = .16
    env.ssr_fade_out = 1.7
    env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
    env.glow_intensity = .36
    env.glow_strength = .82
    env.glow_hdr_threshold = 1.87
    env.glow_hdr_scale = 1.04
    env.glow_bloom = .008
    env.volumetric_fog_albedo = Color(.916,.957,1.)
    env.volumetric_fog_anisotropy = .771
    env.volumetric_fog_length = 82.
    env.volumetric_fog_detail_spread = 1.53
    env.volumetric_fog_ambient_inject = .165
    env.volumetric_fog_sky_affect = .105
    env.volumetric_fog_temporal_reprojection_enabled = true
    env.volumetric_fog_temporal_reprojection_amount = .833
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
    env.fog_sky_affect = .038
    env.fog_sun_scatter = .134
    dome.environment = env
    add_child(dome)
    sun = DirectionalLight3D.new()
    add_child(sun)
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_blend_splits = true
    sun.directional_shadow_fade_start = .82
    sun.directional_shadow_pancake_size = 95.
    sun.shadow_bias = .029
    sun.shadow_normal_bias = .91
    sun.shadow_blur = .83
    sun.light_angular_distance = .62
    sun.light_bake_mode = Light3D.BAKE_DISABLED
    set_quality(level)
    set_weather(hours,rain,cover)

func set_quality(level: int) -> void:
    quality = level
    env.ssao_enabled = level > 0
    env.ssil_enabled = level >= 3
    # High already uses a planar reflection and the off-screen wall field.
    # Avoid a third full-screen ray pass except on the top preset.
    env.ssr_enabled = level >= 3
    env.ssr_max_steps = 84 if level >= 3 else 46
    env.glow_enabled = level >= 1
    env.volumetric_fog_enabled = level >= 2 and not OS.has_environment("ASTRA_NO_AIR")
    sun.shadow_enabled = true
    _shadow_range()

func altitude(high: bool) -> void:
    if high==_high:
        return
    _high=high
    _shadow_range()
    _weather_key=Vector3(-1.,-1.,-1.)
    _refresh()

func _shadow_range() -> void:
    # Preserve close contact resolution on foot. Only the observation deck
    # needs projections reaching through the whole city to the opposite bank.
    var close_range := quality<3 and not _high
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if close_range else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = [360.,710.,1120.,1420.][quality] if _high else [56.,79.,94.,158.][quality]
    sun.directional_shadow_split_1 = .018 if _high else (.223 if close_range else .062)
    sun.directional_shadow_split_2 = .229 if _high else .177
    sun.directional_shadow_split_3 = .555 if _high else .49

func set_weather(time: float, drops: float = .0, cloudiness: float = .08) -> void:
    hours = fposmod(time,24.)
    rain = clampf(drops,0.,1.)
    cover = clampf(cloudiness+rain*.905,0.,1.)
    _refresh()

func tick(dt: float, day_rate := .0) -> void:
    if day_rate != .0:
        hours = fposmod(hours + dt*day_rate,24.)
        _refresh()

func _refresh() -> void:
    # Animate the key light independently of the more expensive sky update.
    # At dusk a half-minute step can move the end of a long shadow by metres.
    var elevation := 1.018*sin((hours-5.73)/15.21*PI)
    var azimuth := (hours-13.29)*.238
    var warm := smoothstep(-.206,.053,elevation)*(1.-smoothstep(.085,.67,elevation))
    var sunny := smoothstep(-.025,.16,elevation)*(1.-cover*.975)
    var moon := 1.-smoothstep(-.24,-.05,elevation)
    var positive := maxf(.031,elevation)
    var direction := Vector3(-sin(azimuth)*cos(positive),sin(positive),cos(azimuth)*cos(positive))
    var night_dir := Vector3(.35,.68,-.52).normalized()
    sun.look_at_from_position(Vector3.ZERO,-direction.slerp(night_dir,moon),Vector3.UP)
    sun.light_color = Color(1.,.958,.899).lerp(Color(1.,.763,.521),warm).lerp(Color(.67,.796,1.),moon)
    var low_sun := 1.-smoothstep(.089,.458,elevation)
    sun.light_energy = (5.65-1.83*low_sun)*sunny+.108*moon
    # Directional shadows use the low-angle cutoff of the offline baker.
    # The visible solar disk must still set and rise on the true horizon.
    var solar_axis:=Vector3(-sin(azimuth)*cos(elevation),sin(elevation),cos(azimuth)*cos(elevation))
    Wolken.sync_sun(solar_axis,hours)
    var key := Vector3(roundf(hours*120.),rain,cover)
    if _weather_key == key:
        return
    _weather_key = key
    daylight = smoothstep(-.274,.096,elevation)
    twilight = low_sun
    # A photocell responds to low solar elevation and storm clouds long
    # before the sky reaches civil twilight. Reuse this for lamp surfaces.
    street_lights = 1.-smoothstep(-.046,.208+.077*cover,elevation)
    street_lights = maxf(street_lights,.62*rain)
    sun.light_specular = .87
    sun.shadow_opacity = .974+.024*sunny
    sun.light_angular_distance = .455+1.32*cover
    sky.set_shader_parameter("daylight",daylight)
    sky.set_shader_parameter("twilight",twilight)
    sky.set_shader_parameter("sunlight",solar_axis)
    sky.set_shader_parameter("clouds",cover)
    # Sky visibility and direction are reconstructed per receiver. Keeping
    # the sky cool here separates skylit shadow from warm direct sunlight.
    var overcast := smoothstep(.16,.93,cover)
    env.ambient_light_color = Color(.685,.805,1.).lerp(Color(.679,.851,1.),daylight).lerp(Color(.894,.949,1.),overcast)
    _ambient = lerpf(.178, .355-.088*twilight+.262*cover, daylight)
    env.ambient_light_energy = _ambient
    base_exposure = lerpf(1.62,1.018,daylight)+warm*.16
    env.tonemap_exposure = base_exposure
    # Near-field scattering follows actual cascade occlusion. Keep the distant
    # exponential layer independent and avoid flattening shaded facades.
    env.volumetric_fog_density = .00045+.00029*warm+.00176*rain+.00028*cover
    sun.light_volumetric_fog_energy = .79+.086*warm
    env.fog_density = .00057+rain*.00305+twilight*.000065+cover*.00028
    if _high:
        env.fog_density*=.696
        env.volumetric_fog_density*=.46
    env.fog_light_color = Color(.239,.312,.479).lerp(Color(.602,.802,.985),daylight).lerp(Color(.89,.768,.621),warm*.31)
    env.fog_light_energy = .264+.368*daylight
    env.glow_intensity = lerpf(.59,.352,daylight)+.099*warm
    env.glow_hdr_threshold = lerpf(1.14,1.92,daylight)-.37*warm
