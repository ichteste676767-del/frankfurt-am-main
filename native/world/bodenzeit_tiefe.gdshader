shader_type spatial;
render_mode depth_prepass_alpha, blend_add, unshaded, fog_disabled, shadows_disabled;

// Nur das ebene, undurchsichtige Laufgitter in den Tiefenpass eintragen.
// Im anschließenden Farbpass bleibt additives Schwarz neutral. Derselbe
// Vertexpfad und dieselben Dreiecke erhalten Uferausschnitte und Brücken.
void fragment() {
    ALBEDO=vec3(0.);
    ALPHA=1.;
}
