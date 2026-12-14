shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;

// A hexagonal cable, widened slightly in the distance to reduce aliasing.
// Use absolute focal length. Metal flips the projection's vertical axis.
uniform float daylight=1.;
varying vec3 pigment;
varying float sky;
void vertex(){
    float depth=abs((MODELVIEW_MATRIX*vec4(VERTEX,1.)).z);
    float pixel=2.*depth/max(1.,abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
    float radius=max(UV.x,min(.059,pixel*.57));
    VERTEX+=NORMAL*(radius-UV.x);
    pigment=pow(COLOR.rgb,vec3(2.2));
    sky=.5+.5*(MODEL_NORMAL_MATRIX*NORMAL).y;
}
void fragment(){
    ALBEDO=(pigment+vec3(.022,.021,.017)*sky)*(.2+daylight*.82);
}
