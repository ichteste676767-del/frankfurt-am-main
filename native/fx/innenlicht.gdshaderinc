#include "res://fx/lichtraum.gdshaderinc"
global uniform sampler3D ffm_rooms : filter_linear,repeat_disable;

// Walkable interiors overwrite the old survey's blocked-sky samples.
// Each field has 50 cm spacing in X,Z and 43.75 cm between height levels.
// The frame supplied here is the ground floor's local +X in world XZ.
vec4 ffm_people(vec3 p,vec3 n) {
    if(p.x< -706.||p.x> -628.||p.z< -64.||p.z>38.||p.y>4.1||p.y< -.32||ffm_area.z<=0.)
        return ffm_irradiance(p,n);
    vec2 side=vec2(.84759598,-.53064212);
    vec2 front=vec2(-side.y,side.x);
    vec2 offset=p.xz-vec2(-641.6,36.);
    float x=dot(offset,side),d=-dot(offset,front);
    float width=mix(2.04,9.52,smoothstep(8.82,9.06,min(d,97.-d)));
    float door=min(d+.32,97.96-d);
    float wall=width-abs(x+(d>88.?.881:0.));
    float edge=min(door,wall);
    bool pub=edge< -1.32;
    if(pub) {
        side=vec2(-.86973285,.49352282);
        front=vec2(-side.y,side.x);
        offset=p.xz-vec2(-674.6328125,-57.765625);
        x=dot(offset,side);
        d=-dot(offset,front);
        edge=min(min(d,13.43-d),5.58-abs(x));
    }
    float coverage=smoothstep(-.71,.89,edge)*(1.-smoothstep(3.47,4.,p.y));
    if(coverage<=.0)return ffm_irradiance(p,n);
    vec3 localN=vec3(dot(n.xz,side),n.y,dot(n.xz,front));
    // Clamp all axes to texel centres, including the boundary between
    // the two floor plans and the two halves of the coefficient texture.
    vec3 uvw=vec3(clamp(x+.07*localN.x,-9.75,9.75)*.05+.5,
        (clamp(d-.07*localN.z,.25,pub?13.75:97.75)+(pub?98.:0.))/112.,
        clamp((p.y+.06*n.y)/7.,.03125,.46875));
    vec4 raw=textureLod(ffm_rooms,uvw,0.);
    vec3 moment=textureLod(ffm_rooms,uvw+vec3(.0,.0,.5),0.).rgb*2.-1.;
    float slope=clamp(1.+1.68*dot(localN,moment),.24,2.1);
    vec3 indirect=raw.rgb*raw.rgb*vec3(2.19,2.31,2.48)*slope;
    indirect+=raw.a*raw.a*(.5+.47*n.y)*ffm_diffuse.rgb;
    if(coverage>=.999)return vec4(indirect,1.);
    return mix(ffm_irradiance(p,n),vec4(indirect,1.),coverage);
}
