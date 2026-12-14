shader_type spatial;
render_mode world_vertex_coords, cull_disabled, unshaded;
#include "res://world/baum_wind.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap,repeat_disable;

void vertex(){
    VERTEX=bend(VERTEX,MODEL_MATRIX[3].xz);
}

void fragment(){
    // Das Blattloch gehört zum Zweig. Ein ruhiger Mip-Verlauf in
    // Lichtkoordinaten hält es unabhängig von Brennweite und Blickwinkel.
    float mask=texture(leaves,UV,-.38).a;
    ALPHA=UV.x==0.?1.:mask;
    // Bei kleinen Projektionen läuft sonst der Zwischenraum benachbarter
    // Blätter zu. Kalibriert gegen die Nahmodelle bei 17 und 56 Grad.
    ALPHA_SCISSOR_THRESHOLD=.53;
}
