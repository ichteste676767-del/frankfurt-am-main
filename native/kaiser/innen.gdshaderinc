// Positions, probes and collision all share the measured arcade frame.
uniform sampler2DArray probe : filter_linear_mipmap,repeat_enable;
uniform sampler2D lightmap : filter_linear,repeat_disable;
uniform sampler2D stains : filter_linear_mipmap,repeat_enable;
uniform float daylight=.0;
uniform float wetness=.0;
uniform bool studio=false;
varying vec3 local_point;
varying vec3 local_eye;
varying vec3 local_normal;
varying vec4 coating;
varying vec4 radiance_data;

void vertex(){
    local_point=VERTEX;
    local_normal=NORMAL;
    local_eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    coating=CUSTOM0;
    radiance_data=CUSTOM1;
}

vec3 local_light(){
    vec4 mapped=radiance_data;
    if(mapped.w<-.5){
        vec4 pixel=texture(lightmap,mapped.xy);
        mapped=pixel*pixel*vec4(4.,4.,4.,1.);
    }
    return mapped.rgb*vec3(.86,.886,.913)+mapped.a*vec3(.53,.71,.99)*(.1+1.23*daylight)+vec3(.014,.019,.024);
}

vec3 sample_gloss(vec3 ray,float layer,vec3 centre,vec3 bounds,float lod){
    vec3 extent=sign(ray+.00001)*bounds;
    vec3 t=(centre+extent-local_point)/(sign(ray+.00001)*max(abs(ray),vec3(.000013)));
    float dist=clamp(min(t.x,min(t.y,t.z)),.08,24.);
    vec3 d=normalize(local_point+dist*ray-centre);
    vec3 tex=vec3(.5+atan(d.x,d.z)*.15915494,.5-asin(clamp(d.y,-1.,1.))*.31830989,layer);
    vec3 c=textureLod(probe,tex,lod).rgb;
    return c*c*2.85;
}

vec3 gloss(vec3 normal,float rough){
    vec3 ray=reflect(normalize(local_point-local_eye),normal);
    float lod=clamp(.05+rough*8.6,.15,6.6);
    float depth=-local_point.z;
    float x=local_point.x;
    if(studio){
        float z=depth<23.?-16.:(depth<37.?-30.:(depth<60.?-48.5:(depth<74.?-67.:-81.)));
        return sample_gloss(ray,.0,vec3(sign(x)*4.55,1.62,z),vec3(4.86,2.1,z==-48.5?11.37:6.9),lod);
    }
    if(abs(x)>3.398&&depth>=37.&&depth<=60.)
        return sample_gloss(ray,17.+step(.0,x),vec3(sign(x)*4.85,1.63,-48.5),vec3(4.59,2.2,11.37),lod);
    bool bay=abs(x)>3.398&&((depth>9.&&depth<37.)||(depth>60.&&depth<88.));
    if(bay){
        float id=depth<23.?0.:(depth<48.?1.:(depth<74.?2.:3.));
        float z=depth<23.?-16.:(depth<48.?-30.:(depth<74.?-67.:-81.));
        return sample_gloss(ray,9.+id*2.+step(.0,x),vec3(sign(x)*4.85,1.63,z),vec3(4.59,2.2,6.9),lod);
    }
    // Neighbouring gallery probes overlap. Reflections neither jump nor
    // travel with the camera when it crosses a shop boundary.
    float stops[9]={4.,16.,30.,40.,49.,58.,67.,81.,94.};
    int j=0;
    for(int i=1;i<8;i++){
        if(depth>stops[i])j=i;
    }
    float lo=stops[j],hi=stops[j+1];
    float weight=smoothstep(lo,hi,depth);
    vec3 box=vec3(3.47,2.12,16.);
    vec3 a=sample_gloss(ray,float(j),vec3(.0,1.66,-lo),box,lod);
    vec3 b=sample_gloss(ray,float(j+1),vec3(.0,1.66,-hi),box,lod);
    return mix(a,b,weight);
}
