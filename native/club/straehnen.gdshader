shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Both sides of the fine hair ribbons are visible. Only free ends trail
// behind the moving head. Roots share the body's original skin weights.
instance uniform vec3 tail;
varying float seed;
varying vec3 axis;
varying float sheen;

void vertex(){
    VERTEX+=CUSTOM0.w*tail;
    // Eight vertices per four-point lock. Keep its tint through the turn.
    seed=fract(float(VERTEX_ID/8)*.618034);
}

void fragment(){
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<.0)n=-n;
    vec2 dx=dFdx(UV),dy=dFdy(UV);
    // Constant-U lines follow the deformed fibre after both skinning and
    // spring displacement. Propagate a signed tangent to the light pass.
    vec3 along=dFdy(VERTEX)*dx.x-dFdx(VERTEX)*dy.x;
    axis=along*sign(dx.x*dy.y-dy.x*dx.y)*inversesqrt(max(1.e-19,dot(along,along)));
    float side=2.*UV.x-1.;
    float resolved=1.-smoothstep(.32,1.52,abs(dx.x)+abs(dy.x));
    float root=smoothstep(.0,.43,UV.y);
    float edge=pow(1.-clamp(dot(n,VIEW),.0,1.),2.);
    float ridge=sin(7.5*side+.67*UV.y+seed*3.1)*resolved;
    n=normalize(n+cross(axis,n)*(.26*side*resolved+.073*ridge));
    vec3 pigment=COLOR.rgb+sqrt(COLOR.rgb)*.044;
    ALBEDO=pigment*(.691+.235*root+.297*edge+.137*ridge+.223*(seed-.5));
    sheen=(.65+.54*seed)*(.74+.26*root)*COLOR.a;
    NORMAL=n;
    ROUGHNESS=.58+.038*seed;
    SPECULAR=.133;
    AO=.7+.3*root;
}

void light(){
    // Cuticle glint and a softer band tinted by the fibre. Their opposite
    // longitudinal shifts avoid a single hard streak across a whole curl.
    vec3 half_dir=normalize(VIEW+LIGHT+vec3(.00001));
    float shift=.081+.067*(seed-.5);
    float x=dot(axis,half_dir);
    float primary=x+shift,secondary=x-1.6*shift;
    float axial=dot(axis,LIGHT);
    float radial=sqrt(max(.0,1.-axial*axial));
    float front=dot(NORMAL,LIGHT);
    float wrap=clamp(.24+.76*front,.0,1.);
    vec3 band=vec3(.013)*exp2(-77.*primary*primary);
    band+=.031*sqrt(max(ALBEDO,vec3(.0)))*exp2(-22.*secondary*secondary);
    DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(mix(max(.0,front),wrap,.43)/PI);
    SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*radial*wrap*sheen*band;
}
