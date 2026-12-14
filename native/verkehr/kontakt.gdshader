shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 axle;
uniform vec2 half_size;
uniform vec2 tail;
uniform float wet;
instance uniform bool reverse : instance_index(0);
instance uniform vec4 failed : instance_index(1);
instance uniform vec4 lights : instance_index(2);
instance uniform float fade : instance_index(3);
varying vec2 point;
void vertex() {
    point=VERTEX.xz;
}
void fragment() {
    vec2 p=vec2(abs(point.x),point.y);
    float z=min(abs(p.y-axle.z),abs(p.y-axle.w));
    float patch=length(vec2((p.x-axle.x)*4.69,z*3.14));
    vec2 edge=abs(p)-half_size+vec2(.27,.42);
    float sd=length(max(edge,vec2(0.)))+min(max(edge.x,edge.y),.0);
    float occ=(1.-smoothstep(-.30,.65,sd))*.61;
    occ+=.49*(1.-smoothstep(.2,1.3,patch));
    occ+=.24*(1.-smoothstep(.26,.64,patch));
    // Keep individual pools directly under the lenses and let a wet road
    // spread them rearwards. A smashed lamp loses only its own spill.
    float loss=point.x>0.?failed.z:failed.w;
    float amber=lights.w>1.5?1.:step(.25,lights.w*point.x);
    vec2 d=p-tail;
    d.y+=.05+.075*wet;
    float halo=1.-smoothstep(.02,1.,length(d*vec2(1.86-.21*wet,1.38-.23*wet)));
    halo*=1.-smoothstep(half_size.y+.93,half_size.y+1.15,-p.y);
    float red=lights.y*.044+lights.z*(.014+.077*lights.y);
    vec3 shine=vec3(.76,.009,.003)*red;
    shine+=vec3(.053,.01,.001)*amber*(.26+.74*max(wet,lights.y));
    if(reverse) shine+=vec3(.017,.02,.026)*(.18+.82*max(wet,lights.y));
    shine*=halo*(1.-loss*.98)*(.69+.47*wet);
    float alpha=clamp(occ+.25*(shine.r+shine.b),0.,.956);
    ALBEDO=(vec3(.005,.006,.009)*occ+shine)/max(.001,alpha);
    ALPHA=alpha*fade;
}
