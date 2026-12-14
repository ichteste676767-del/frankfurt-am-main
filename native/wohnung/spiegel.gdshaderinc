// The same local frame is used by the daylight receiver, polished stone
// and each window. No capture viewport and no city-scale reflection pass.
uniform sampler2DArray probes : filter_linear_mipmap,repeat_enable;
uniform float daylight=1.;
uniform float rain=0.;
uniform float switched=1.;
uniform float motor=0.;
uniform int taken_mask=0;
uniform float clock_hours=12.;
varying vec3 point;
varying vec3 eye;
varying vec3 axis;
varying vec4 coat;
varying vec4 flux;
void vertex(){
    point=VERTEX;
    eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    axis=NORMAL;
    coat=CUSTOM0;
    // Whole triangles carry the same item bit. Collapse them together so
    // neither the porcelain nor the transparent shell survives a pick-up.
    int bit=int(floor(CUSTOM0.w/32.));
    coat.w-=float(bit)*32.;
    if((taken_mask & bit)!=0)VERTEX=vec3(.0);
    flux=CUSTOM1;
    // The stems of the clock hands and analogue record player are specified
    // relative to their axles. Motor angle is continuous across pause/resume.
    if(CUSTOM0.w>13.5&&CUSTOM0.w<16.5){
        float rate=CUSTOM0.w<14.5?1./12.:(CUSTOM0.w<15.5?1.:60.);
        float angle=clock_hours*rate*6.28318530718;
        mat2 turn=mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
        vec2 spindle=vec2(12.04,2.184);
        VERTEX.xy=spindle+turn*(VERTEX.xy-spindle);
        point=VERTEX;
        axis.xy=turn*axis.xy;
        NORMAL=axis;
    }
}
vec3 sky_gloss(vec3 ray,vec3 centre,vec3 lo,vec3 hi,float layer,float lod){
    vec3 reach=(mix(lo,hi,step(vec3(0.),ray))-point)/(sign(ray+.00001)*max(abs(ray),vec3(.000013)));
    float dist=clamp(min(reach.x,min(reach.y,reach.z)),.06,29.);
    vec3 d=normalize(point+dist*ray-centre);
    vec2 uv=vec2(.5+atan(d.x,d.z)*.15915494,.5-asin(clamp(d.y,-1.,1.))*.31830989);
    vec3 c=textureLod(probes,vec3(uv,layer),lod).rgb;
    float city=smoothstep(.04,.12,c.b-c.r);
    float dim=mix(.19+.53*daylight,1.,switched);
    return c*c*2.85*mix(dim,.064+daylight*.96,city);
}
vec3 interior(vec3 n,float rough){
    vec3 ray=reflect(normalize(point-eye),n);
    float lod=clamp(.24+rough*8.46,.06,6.6);
    vec3 lo=vec3(-15.53,.0,-3.65),hi=vec3(15.53,3.64,15.53);
    if(point.x< -3.88&&point.z<2.6&&point.x> -8.62)
        return sky_gloss(ray,vec3(-6.33,1.44,.36),vec3(-8.63,.0,-3.65),vec3(-3.92,3.64,2.44),3.,lod);
    if(point.x< -6.54&&point.z<5.22)
        return sky_gloss(ray,vec3(-11.47,1.54,1.41),lo,vec3(-7.93,3.64,5.21),2.,lod);
    if(point.x>6.36&&point.z<9.43)
        return sky_gloss(ray,vec3(10.23,1.61,3.54),vec3(4.,.0,-3.65),vec3(15.59,3.64,12.),1.,lod);
    if(point.x< -6.61)
        return sky_gloss(ray,vec3(-8.26,1.62,8.94),vec3(-15.52,.0,5.21),vec3(-2.,3.64,14.68),4.,lod);
    return sky_gloss(ray,vec3(.12,1.63,9.12),vec3(-14.29,.0,2.56),hi,.0,lod);
}
