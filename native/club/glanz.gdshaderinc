// The six elevations share a 3 x 2 texture. Box projection ties a reflected
// light to the actual wall as the player walks past a table or the stage.
uniform sampler2D elevations : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 room_point;
void vertex(){
    room_point=VERTEX;
}
vec3 room_gloss(vec3 p,vec3 ray,float blur){
    vec3 box=vec3(11.,2.6,9.);
    vec3 start=clamp(p-vec3(0.,2.6,0.),-box+.002,box-.002);
    vec3 side=mix(vec3(-1.),vec3(1.),step(vec3(0.),ray));
    vec3 hit=(box-start*side)/max(abs(ray),vec3(.00001));
    float t=min(hit.x,min(hit.y,hit.z));
    vec3 q=(start+ray*t)/box*.5+.5;
    q.y=1.-q.y;
    vec2 cell,st;
    if(t==hit.y){
        cell=vec2(2.,ray.y>0.?0.:1.);
        st=q.xz;
    }else{
        cell=vec2(t==hit.x?step(0.,ray.x):step(0.,ray.z),t==hit.x?0.:1.);
        st=t==hit.x?q.zy:q.xy;
    }
    float guard=exp2(blur)/512.;
    vec2 uv=(cell+clamp(st,vec2(guard),vec2(1.-guard)))/vec2(3.,2.);
    return textureLod(elevations,uv,blur).rgb;
}
