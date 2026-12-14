// The six street-level dining rooms share one RGBA atlas. The two bottom
// tiles have cut-out tables and pendant lights. Coordinate units are metres
// across a complete set of arches, including the intervening stone piers.
uniform sampler2D gaststuben : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_gaststuben=false;

vec4 inn_tile(vec2 uv, float k, float lod) {
    vec2 origin=vec2(mod(k,2.),floor(k*.5));
    // Keep every sample, including the wide mip at the far end of the
    // square, on its own side of the border.
    vec2 edge=exp2(lod)*vec2(.0016,.0032);
    return textureLod(gaststuben,(origin+clamp(uv,edge,1.-edge))*vec2(.5,.25),lod);
}

vec3 inn_room(vec2 origin,vec2 span,vec3 ray,float id,float dist) {
    vec2 slope=ray.xy/max(.063,ray.z);
    vec2 offset=origin-.5*span;
    vec2 room=vec2(max(4.41,span.x+.76),span.y+.224);
    vec2 sides=(room*.5-sign(slope)*offset)/max(vec2(.0001),abs(slope));
    float reach=min(3.26,min(sides.x,sides.y));
    vec2 uv=.5+(offset+slope*reach)/room;
    float lod=clamp(log2((dist+reach)*.178),0.,4.6);
    float dim=1.;
    if(reach<3.26){
        if(sides.x<sides.y){
            // The narrow dado return wraps the room rather than stretching
            // the back wall when looking almost parallel to the panes.
            float side=(3.26-reach)*.038;
            uv.x=mix(side,1.-side,step(.5,uv.x));
            dim=.49;
        }else{
            float board=(3.26-reach)*.023;
            uv.y=mix(board,1.-board*.71,step(.5,uv.y));
            dim=.57;
        }
    }
    vec3 inside=inn_tile(uv,id,lod).rgb*dim;
    vec2 table_uv=.5+(offset+slope*1.05)/room;
    bool cafe=id<.5 || abs(id-3.)<.5;
    if(id>2.5)table_uv.x=1.-table_uv.x;
    vec4 table=inn_tile(table_uv,cafe?6.:7.,max(0.,lod-.42));
    inside=mix(inside,table.rgb,smoothstep(.99,1.08,reach)*table.a);
    // Dark corners, light below the pendants and the small shadow under the
    // table legs keep the foreground distinct when approached at an angle.
    float falloff=1.-.41*smoothstep(.329,.52,abs(uv.x-.5));
    float low=1.-.47*smoothstep(.656,.955,table_uv.y);
    return inside*(falloff*low)/(1.+inside*.229);
}
