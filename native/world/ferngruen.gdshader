shader_type spatial;
render_mode world_vertex_coords,cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://world/baum_wind.gdshaderinc"

// The last 3D stand-in used over 300 triangles per tree. A single cutout
// now carries the intermediate mesh's view-dependent shape and normals.
// Discrete layers avoid colour bleeding between trees in coarse mip levels.
uniform sampler2DArray crowns : filter_linear_mipmap, repeat_disable;
uniform vec4 leaf_sun=vec4(0.);

varying flat vec3 layers;
varying flat vec3 upper_layers;
varying flat float altitude;
varying flat vec3 right_axis;
varying flat vec3 up_axis;
varying flat vec3 eye_axis;
varying flat vec4 tint;
varying flat vec3 range_info;

vec3 pair_for(float row,float angle,float count){
    float index=angle*count;
    float first=floor(index);
    return vec3(row+first,row+mod(first+1.,count),fract(index));
}

void vertex(){
    vec3 foot=MODEL_MATRIX[3].xyz;
    vec3 eye=MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
    float seed=tree_seed(foot.xz);
    float width=length(MODEL_MATRIX[0].xz);
    float height=MODEL_MATRIX[1].y;
    vec3 centre=foot+vec3(0.,INSTANCE_CUSTOM.z*height,0.);
    vec3 delta=eye-centre;
    float dist=length(delta);
    // The existing cascades on the observation deck use an orthographic
    // projection. Re-project the same crown towards the sun for their depth
    // pass. Its shadow must not turn as the main camera moves.
    bool sun_pass=PROJECTION_MATRIX[3].w>.5;
    vec3 to_camera=sun_pass?INV_VIEW_MATRIX[2].xyz:delta/max(.001,dist);
    vec2 h=to_camera.xz;
    float horizontal=length(h);
    h=horizontal>.0001?h/horizontal:vec2(0.,1.);
    vec3 right=vec3(h.y,0.,-h.x);
    vec3 up=cross(to_camera,right);
    float style=floor(INSTANCE_CUSTOM.w);
    float hue=fract(INSTANCE_CUSTOM.w)*2.;
    // Inverse model transform for the view key. A wide, pollarded plane
    // and a tall poplar can share this pass without sharing a silhouette.
    float azimuth=atan(dot(h,MODEL_MATRIX[0].xz),dot(h,MODEL_MATRIX[2].xz));
    float flat_height=height*horizontal;
    float tilt=width*to_camera.y;
    float projected=length(vec2(tilt,flat_height));
    altitude=smoothstep(.15,.55,tilt/max(projected,.001));
    float angle=fract(azimuth*(1./6.28318530718));
    layers=pair_for(24.*style,angle,16.);
    upper_layers=pair_for(24.*style+16.,angle,8.);
    // Keep the plane through the actual stem. At street level the flat
    // view's foot must remain exactly on the same soil as the nearby mesh.
    up=normalize(mix(vec3(0.,1.,0.),up,altitude));
    projected=mix(height,projected,altitude);
    to_camera=cross(right,up);
    VERTEX=centre+right*((UV.x-.5)*INSTANCE_CUSTOM.x*width)+up*((.5-UV.y)*INSTANCE_CUSTOM.y*projected);
    if(dist>=1980.){
        // A visible tile may straddle the haze limit by several hundred
        // metres. Collapse hidden quads before they can issue fragments.
        VERTEX=centre;
    }else if(dist<342.){
        float pulse=crown_wave(foot.xz);
        float flex=smoothstep(2.46,16.9,VERTEX.y-foot.y);
        VERTEX.xz+=wind_dir*(pulse*.154*flex*(1.-smoothstep(167.,342.,dist)));
    }
    mat3 view=mat3(VIEW_MATRIX);
    right_axis=view*right;
    up_axis=view*up;
    eye_axis=view*to_camera;
    vec3 warm=mix(vec3(.811,.905,1.237),vec3(1.111,1.069,.997),seed);
    tint=vec4(warm*vec3(hue*.966,1.,.216),tree_transmission(centre-eye,leaf_sun));
    // All trees taper into distance haze before their tile is culled.
    // The curve is evaluated per tree, independently of camera rotation.
    range_info=vec3(1.-smoothstep(1480.+seed*183.,1980.,dist),
                    smoothstep(143.,865.,dist),
                    INSTANCE_CUSTOM.z/INSTANCE_CUSTOM.y);
}

vec4 view_pair(vec2 pos,vec3 keys,float jitter,vec2 dx,vec2 dy){
    vec4 a=textureGrad(crowns,vec3(pos,keys.x),dx,dy);
    vec4 b=textureGrad(crowns,vec3(pos,keys.y),dx,dy);
    float t=keys.z;
    return mix(a,b,t+2.*t*(1.-t)*jitter);
}

void fragment(){
    // Different branch clusters cross the cutout threshold at slightly
    // different angles. A continuous object-space phase keeps both ends
    // of each sweep exact without a camera-locked dither pattern.
    vec2 wave=abs(fract(vec2(dot(UV,vec2(9.27,11.89)),dot(UV,vec2(14.14,-10.29))))-.5);
    float jitter=wave.x+wave.y-.5;
    vec2 dx=dFdx(UV)*.61132;
    vec2 dy=dFdy(UV)*.61132;
    // One pair at street level. Cross the two elevation bands smoothly
    // around the tower, preserving the premultiplied colours and normals.
    vec4 sample_data=vec4(0.);
    if(altitude<1.)sample_data=view_pair(UV,layers,jitter,dx,dy);
    if(altitude>0.){
        vec4 elevated=view_pair(UV,upper_layers,jitter,dx,dy);
        sample_data=mix(sample_data,elevated,altitude+2.*altitude*(1.-altitude)*jitter);
    }
    vec3 front=sample_data.rgb/max(.002,sample_data.a);
    vec2 lateral=(front.rg*2.-1.)*1.22;
    float face=sqrt(max(.045,1.-dot(lateral,lateral)));
    NORMAL=normalize(right_axis*lateral.x+up_axis*lateral.y+eye_axis*face);
    float near_foot=UV.y-.5-range_info.z;
    float wood=smoothstep(-.228,-.143,near_foot)*(1.-smoothstep(.043,.16,abs(UV.x-.5)));
    vec3 pigment=mix(tint.rgb,vec3(1.16,.94,.67),wood);
    float reflectance=front.b*.5*clamp(.786+1.062*front.b,.81,1.154);
    vec3 c=pigment*reflectance*(1.-.117*rain);
    float thin=smoothstep(.03,.188,c.g);
    vec3 through=mix(vec3(.691,.792,.426),vec3(1.107,1.225,.651),thin);
    BACKLIGHT=c*(through+vec3(.763,.617,.219)*tint.a*thin)*(.638+.362*daylight)*(1.-wood);
    ALBEDO=c;
    ROUGHNESS=.72-.196*rain;
    SPECULAR=.153+.11*rain;
    ALPHA=sample_data.a*range_info.x;
    ALPHA_SCISSOR_THRESHOLD=mix(.531,.395,range_info.y);
}
