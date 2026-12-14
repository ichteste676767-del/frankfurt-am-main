uniform sampler2D rooms : source_color, filter_linear_mipmap, repeat_disable;
// Box-projected room atlas. Cast from the actual point on the recessed
// glass, so window reveals and furniture move separately when walking by.
vec3 room_projection(vec2 p,vec2 size,vec3 ray,float depth,int room,bool flip_x,float lod) {
    // At street level the eye sees the lintel and ceiling first. Allow
    // space for the wall alongside the window and below the window sill.
    bool office=room>=8&&room<=11;
    vec2 span=max(size+(office?vec2(1.24,.79):vec2(.91,.82)),vec2(2.65,2.63));
    vec2 centre=0.5*size+vec2(0.0,min(.28,(span.y-size.y)*.27));
    vec3 start=vec3((p-centre)*2.0/span,0.0);
    vec3 d=vec3(ray.xy*2.0/span,ray.z/depth);
    vec3 t=(vec3(1.0)-sign(d)*start)/max(abs(d),vec3(0.0001));
    float distance_to_wall=min(t.x,min(t.y,t.z));
    vec3 point=start+d*distance_to_wall;
    vec2 q=0.5+point.xy*0.5/(1.0+point.z);
    if(flip_x) q.x=1.0-q.x;
    // One mip texel of guard space stops adjacent rooms leaking at distance.
    float guard=max(.008,exp2(ceil(lod))/512.0);
    q=clamp(q,vec2(guard),vec2(1.0-guard));
    float side=1.0-smoothstep(.058,.54,1.0-abs(point.x));
    return vec3(q,(1.04-.24*point.z)*(1.0-.45*side));
}
vec3 room_at(vec2 p,vec2 size,vec3 ray,float depth,int room,bool flip_x,float lod) {
    vec3 photo=room_projection(p,size,ray,depth,room,flip_x,lod);
    vec2 atlas=(vec2(float(room%4),float(room/4))+photo.xy)*0.25;
    return textureLod(rooms,atlas,lod).rgb*photo.z;
}
