// The same 256 px pore sample is used across cheek, neck and hands. Its
// first two channels are surface slopes, blue and alpha vary at two scales.
// Reconstruct the UV frame after skinning and stop resolving fine pores
// when their texture footprint becomes too small for the current view.
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;

// A sheared planar projection collapses where it turns under the chin.
// Compare its area with the actual skinned surface, independent of screen
// magnification, and soften the microtexture before it becomes streaks.
const float PORE_SCALE=12.23;
float pore_weight(vec2 st,vec3 p){
    vec2 dx=dFdx(st),dy=dFdy(st);
    float area=length(cross(dFdx(p),dFdy(p)))*PORE_SCALE*PORE_SCALE;
    float ratio=abs(dx.x*dy.y-dy.x*dx.y)/max(area,1.e-10);
    return smoothstep(.27,.72,ratio);
}

// Same scale and continuous phase across the material seam under the chin.
// Only the fine relief fades in the middle distance. The larger patches
// of blood flow and pigmentation remain stable through the pose.
vec3 skin_tone(vec4 grain,vec4 patch,float fade){
    vec3 tissue=patch.b*vec3(.047,-.063,-.079)+patch.a*vec3(.048,.026,.014);
    vec3 fleck=vec3(.051,.082,.103)*smoothstep(.184,.344,grain.a);
    return 1.+tissue+fade*(.085*grain.a+grain.b*vec3(.081,-.059,-.074)-fleck);
}

vec3 skin_relief(vec3 n,vec3 p,vec2 uv,vec2 slope,float height) {
    vec3 dx=dFdx(p),dy=dFdy(p);
    vec2 ux=dFdx(uv),uy=dFdy(uv);
    vec3 r=cross(dy,n),s=cross(n,dx);
    vec3 tangent=r*ux.x+s*uy.x,bitangent=r*ux.y+s*uy.y;
    float scale=inversesqrt(max(1.e-23,max(dot(tangent,tangent),dot(bitangent,bitangent))));
    float det=dot(dx,r);
    vec3 micro=(tangent*slope.x+bitangent*slope.y)*scale;
    vec3 local=(r*dFdx(height)+s*dFdy(height))/max(1.e-10,abs(det));
    vec3 tilt=sign(det)*(micro-local);
    return normalize(n+tilt*inversesqrt(1.+18.*dot(tilt,tilt)));
}
