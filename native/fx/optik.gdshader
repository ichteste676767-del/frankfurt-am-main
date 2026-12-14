shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D frame : hint_screen_texture,filter_linear,repeat_disable;
uniform float edge_amount=.62;
uniform float lens=.0075;
uniform float falloff=.098;

// Operates on the resolved scene only. Drawing the HUD in a later layer keeps
// type out of the optical transfer, with the same projection for all 3D views.
float luma(vec3 x){return dot(x,vec3(.2126,.7152,.0722));}
void fragment(){
    vec2 shift=SCREEN_UV-.5;
    float aspect=SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
    vec2 image=2.*shift*vec2(aspect,1.);
    float r2=dot(image,image)/(1.+aspect*aspect);
    // Small amount of barrel distortion, centre held at full resolution.
    vec2 uv=shift*(1.-r2*lens)+.5;
    vec2 tap=SCREEN_PIXEL_SIZE*1.117;
    vec3 n=textureLod(frame,uv-vec2(.0,tap.y),.0).rgb;
    vec3 s=textureLod(frame,uv+vec2(.0,tap.y),.0).rgb;
    vec3 w=textureLod(frame,uv-vec2(tap.x,.0),.0).rgb;
    vec3 e=textureLod(frame,uv+vec2(tap.x,.0),.0).rgb;
    vec3 c=textureLod(frame,uv,.0).rgb;
    // Detail recovery for a temporally resolved image. Limit the overshoot
    // using the local range and protect blacks, emissive signs and hair.
    vec3 hi=max(max(n,s),max(w,e)),lo=min(min(n,s),min(w,e));
    float y=luma(c);
    float contrast=luma(hi-lo);
    vec3 residual=c-.25*(n+s+w+e);
    float weight=smoothstep(.018,.138,y)*(1.-smoothstep(.72,.975,y));
    float detail=edge_amount*weight*(1.-.86*smoothstep(.107,.414,contrast));
    vec3 sharpened=c+clamp(residual*detail,vec3(-.052),vec3(.052));
    c=clamp(sharpened,min(c,lo)-.016,max(c,hi)+.016);
    // Shape display luminance after AgX without clipping channels
    // separately. Anchor the toe to preserve very dark cloth and hair.
    float lum=luma(c);
    float toe=smoothstep(.013,.192,lum);
    float shoulder=smoothstep(.39,.91,lum);
    float lift=.078*smoothstep(.175,.65,lum)*(1.-shoulder);
    float grade=lum*(1.-.105*toe*(1.-smoothstep(.185,.49,lum)))+lift;
    vec3 chroma=c-vec3(lum);
    float range=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
    c=vec3(grade)+chroma*(1.+.094*toe*(1.-smoothstep(.16,.54,range)));
    c+=vec3(-.011,.003,.009)*toe*(1.-smoothstep(.205,.51,lum));
    // The projected entrance pupil has less area near the frame boundary.
    // Keep lit shop fronts and points of light clean even in a wide view.
    float field=r2*(.64+.36*r2);
    c*=1.-falloff*field*(1.-.81*smoothstep(.55,1.,y));
    COLOR=vec4(clamp(c,.0,1.),1.);
}
