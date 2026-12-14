// The low, curved coupe uses a different shell from the fleet. Fit a
// recessed intake and a smoked rear bridge to its original panel space.
// The existing crush field carries them with the bumper after a hit.
float insert_box(vec2 p,vec2 size,float r) {
    vec2 d=abs(p)-size+r;
    return length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-r;
}

void coupe_insert(vec3 rest,vec4 state,float loss,inout vec3 colour,
                  inout vec3 output_light,inout float gloss,inout float metalness,
                  inout float clear,inout float reflection) {
    vec2 p=vec2(abs(rest.x),rest.y);
    float px=clamp(max(fwidth(p.x),fwidth(p.y))*.57,.00065,.014);
    bool rear=rest.z<0.;
    vec2 q;
    float cut;
    if(rear) {
        q=p-vec2(.598,.566);
        q.y-=q.x*.105;
        q.x+=q.y*.37;
        cut=insert_box(q,vec2(.208-.10*q.y,.084-.062*q.x),.053);
    } else {
        q=p-vec2(.576,.339);
        q.x-=q.y*.58;
        q.y-=q.x*.176;
        cut=insert_box(q,vec2(.204-.32*q.y,.098+.089*q.x),.046);
    }
    // Narrow rolled rim, deep channels and a punched hexagonal screen.
    // Resolve the cells into an even graphite shade at driving distance.
    if(cut<.026) {
        float shell_mask=1.-smoothstep(.008-px,.013+px,cut);
        float inset=1.-smoothstep(-.004-px,px,cut);
        vec2 st=q*vec2(52.,52.);
        vec2 size=vec2(1.,1.73205);
        vec2 a=abs(mod(st,size)-size*.5);
        vec2 b=abs(mod(st+size*.5,size)-size*.5);
        vec2 tile=dot(a,a)<dot(b,b)?a:b;
        float mesh=max(tile.x,dot(tile,vec2(.5,.866025)));
        float grid=mix(smoothstep(.355,.486,mesh),.265,smoothstep(.0012,.0048,px));
        float shade=smoothstep(-.01,.045,-cut);
        float lip=(1.-smoothstep(.0,.0045+px,abs(cut-.006)))*smoothstep(-.049,.026,-q.y);
        vec3 dark=vec3(.014,.019,.025)+lip*vec3(.16,.18,.21);
        vec3 cavity=vec3(.003,.004,.005)+vec3(.047,.054,.061)*grid*shade;
        colour=mix(colour,mix(dark,cavity,inset),shell_mask);
        metalness=mix(metalness,.51,shell_mask);
        gloss=mix(gloss,.24+.37*inset,shell_mask);
        clear*=1.-shell_mask*(.4+.6*inset);
        reflection*=1.-.94*inset;
    }
    if(rear) {
        float u=p.x;
        float v=p.y-(.802+.031*cos(3.88*u));
        float end=insert_box(vec2(u,v),vec2(.852,.044+.014*u),.038);
        float panel=1.-smoothstep(-px,.004+px,end);
        float bar=(1.-smoothstep(.005,.009+px,abs(v-.008)))*panel;
        float pulse=(1.-smoothstep(.003,.006+px,abs(v+.014)))*panel;
        float cell=mix(smoothstep(.03,.16,fract(u*49.)),.91,smoothstep(.0017,.006,px));
        float side=smoothstep(.43,.58,u);
        vec3 red=vec3(1.,.004,.003);
        colour=mix(colour,vec3(.013,.009,.012)+red*(.18*bar+.061*pulse),panel);
        output_light+=red*(1.-.99*loss)*(bar*(state.y*(.58+.67*side)+state.z*2.35)
            +pulse*cell*state.z*(.71+1.85*side));
        gloss=mix(gloss,.164,panel);
        clear=mix(clear,.73,panel);
        metalness=mix(metalness,.23,panel);
    }
}
