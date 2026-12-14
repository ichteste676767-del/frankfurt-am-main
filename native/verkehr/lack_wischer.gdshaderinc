// One fleet clock, seeded per registration. The second component adds
// the resting interval for drizzle. The clock stops with the game.
uniform vec2 wash_cycle=vec2(0.);
float blade_position(float number) {
    float cycle=fract(wash_cycle.x+mod(number,73.)*.618034);
    return .5-.5*cos(6.283185*min(1.,cycle*wash_cycle.y));
}
