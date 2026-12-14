shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;

// A travelling ripple from the impact, with the lacing fixed to the frame.
uniform float age = 3.0;
uniform vec3 strike;
uniform float strength = 0.0;

void vertex() {
    float distance_to_hit = distance(VERTEX, strike);
    float t = max(0.0, age - .077 * distance_to_hit);
    float edge = smoothstep(.0, .38, UV2.x) * smoothstep(.0, .26, UV2.y);
    float wave = sin(26.0 * t) * exp(-8.1 * t - 1.54 * distance_to_hit);
    VERTEX.z += strength * edge * wave;
}

void fragment() {
    vec2 d = abs(fract(UV + .5) - .5);
    vec2 pixel = max(fwidth(UV), vec2(.001));
    vec2 fiber = clamp((.029 - d) / pixel + .5, vec2(.0), vec2(1.));
    fiber *= min(vec2(1.0), vec2(.16) / pixel);
    float knot = max(fiber.x, fiber.y);
    ALBEDO = vec3(.86, .817, .72) * (.79 + .21 * max(fiber.x, fiber.y));
    ROUGHNESS = .91;
    ALPHA = min(1., knot + .16 * min(fiber.x, fiber.y));
}
