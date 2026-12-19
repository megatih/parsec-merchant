// SPDX-License-Identifier: GPL-2.0-or-later

extension HullRenderer {
    static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Mesh { packed_float3 position; uint normal; uchar4 surface; half2 uv; };
    struct Out {
        float4 pos [[position]];
        float3 n;
        float3 local;
        float3 view;
        float2 uv;
        float2 visibility;
        uint material [[flat]];
    };
    float hash3(float3 p) {
        p = fract(p * float3(.1031,.1030,.0973));
        p += dot(p, p.yxz + 33.33);
        return fract((p.x+p.y)*p.z);
    }
    float noise(float2 p) {
        float2 i=floor(p), f=fract(p);
        f=f*f*(3.-2.*f);
        return mix(mix(hash3(float3(i,0)),hash3(float3(i+float2(1,0),0)),f.x),
                   mix(hash3(float3(i+float2(0,1),0)),hash3(float3(i+1,0)),f.x),f.y);
    }
    float3 sunlight() { return normalize(float3(-.49,-.42,.81)); }
    float3 solarPoint(float3 p) {
        float3 l=sunlight();
        float3 s=normalize(cross(l,float3(0,0,1)));
        return float3(dot(s,p)*.175,dot(cross(l,s),p)*.175,.5-dot(l,p)*.078);
    }
    vertex float4 solarDepth(uint i [[vertex_id]], device const Mesh* v [[buffer(0)]], constant float4* part [[buffer(2)]]) {
        return float4(solarPoint(float3(v[i].position)*part[1].xyz+part[0].xyz),1.);
    }
    float shadowAt(depth2d<float> shadow,float3 p) {
        float3 point=solarPoint(p);
        float2 uv=point.xy*float2(.5,-.5)+.5;
        constexpr sampler compare(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
        float sample=0;
        for(int k=0;k<4;k++) {
            float2 d=float2(k%2,k/2)-.5;
            sample+=shadow.sample_compare(compare,uv+d*.00113,point.z-.00031);
        }
        return sample*.25;
    }
    vertex Out hull(uint i [[vertex_id]], device const Mesh* v [[buffer(0)]],
                    constant float4* u [[buffer(1)]], constant float4* part [[buffer(2)]], device const uint* indices [[buffer(3)]]) {
        Mesh m=v[u[2].x>0 ? indices[i] : i];
        float3 p=float3(m.position)*part[1].xyz+part[0].xyz;
        float3 norm=float3(uint3(m.normal,m.normal>>10,m.normal>>20)&1023u)/511.5-1.;
        norm=normalize(norm/part[1].xyz);
        float3 local=p;
        if(u[2].y==10) p.z+=sin(2*p.x+u[2].z*2)*max(0.0f,-p.x)*.13;
        float t=u[2].x;
        if(t>0) {
            float3 anchor=float3(v[indices[i-i%3]].position)*part[1].xyz+part[0].xyz;
            float3 section=floor(anchor*float3(1.6,2.,2.));
            float a=t*4.*(hash3(section+5)-.5);
            float2x2 spin=float2x2(float2(cos(a),sin(a)),float2(-sin(a),cos(a)));
            float2 pivot=(section.yz+.5)*.5;
            p.yz=pivot+spin*(p.yz-pivot);
            norm.yz=spin*norm.yz;
            p+=t*float3(hash3(section)-.5,hash3(section+3)-.5,hash3(section+7)-.5)*5;
        }
        p-=u[7].xyz;
        float yaw=u[0].x, pitch=u[0].y;
        float3 eye=float3(sin(yaw)*cos(pitch),-cos(yaw)*cos(pitch),sin(pitch));
        float3 right=float3(cos(yaw),sin(yaw),0);
        float3 up=cross(eye,right);
        float depth=dot(p,eye);
        float w=1.-depth/21.;
        float2 xy=(float2(dot(p,right),dot(p,up))-w*u[6].zw)*u[6].y*u[0].z;
        xy.x*=u[0].w/u[6].x;
        float4 clip=float4(xy,(.5-.047*depth)*w,w);
        float2 uv=float2(m.uv)*float2(abs(part[1].x),length(part[1].yz)*.707)*u[2].w;
        return Out{clip,norm,local,eye*21.-p,uv,float2(m.surface.yz)/255.,uint(m.surface.x)};
    }

    float3 reflected(float3 r, float rough, texture2d<float> hangar) {
        constexpr sampler env(coord::normalized, address::repeat, filter::linear, mip_filter::linear);
        float2 st=float2(atan2(r.y,r.x)*.159155+.5,.5-asin(clamp(r.z,-1.f,1.f))*.31831);
        float3 envColor=hangar.sample(env,st,level(rough*7.)).rgb;
        float3 sky=mix(float3(.014,.021,.03),float3(.38,.56,.82),smoothstep(-.32,1.,r.z));
        float strip=1.-smoothstep(.008,.019+rough*.29,abs(r.z-.47));
        float windows=smoothstep(.19,.42,fract(st.x*16.));
        return sky*.76+envColor*1.7+strip*windows*float3(1.9,2.1,2.3);
    }

    float3 specular(float3 n,float3 v,float3 l,float3 f0,float rough) {
        float3 h=normalize(v+l);
        float nl=saturate(dot(n,l)), nv=max(.035f,dot(n,v));
        float nh=saturate(dot(n,h)), vh=saturate(dot(v,h));
        float a=max(.025f,rough*rough), a2=a*a;
        float d=(nh*nh*(a2-1.)+1.);
        float vis=.5/(nl*sqrt(nv*nv*(1.-a2)+a2)+nv*sqrt(nl*nl*(1.-a2)+a2)+.001);
        float3 fresnel=f0+(1.-f0)*pow(1.-vh,5.);
        return fresnel*(a2/(3.14159*d*d+.000001))*vis*nl;
    }

    fragment float4 paint(Out in [[stage_in]], constant float4* u [[buffer(1)]],
                          texture2d<float> hangar [[texture(0)]], depth2d<float> shadow [[texture(1)]]) {
        int id=int(in.material);
        float3 p=in.local, n=normalize(in.n), v=normalize(in.view);
        float2 uv=in.uv;
        float seed=u[1].y, power=u[1].w;
        int role=int(u[1].x);
        float3 coat=pow(u[4].rgb,float3(2.2))*.74;
        float3 accent=pow(u[5].rgb,float3(2.2))*.71;
        if(role==0 || role==7) {
            coat*=mix(float3(.75,.84,.96),float3(1.16,1.03,.91),seed);
            accent*=float3(1.,.66,.32);
        }
        if(role==2) coat=max(coat,float3(.034));
        float3 colors[20]={coat,float3(.044,.049,.058),float3(.286,.295,.309),accent,
            float3(.004,.016,.026),float3(.071,.23,.42),float3(.42,.2,.032),float3(.009,.011,.014),
            float3(.25,.036,.018),float3(.022,.065,.06),float3(.263,.131,.064),float3(.673,.711,.742),
            float3(.02,.11,.4),float3(.107,.04,.32),float3(.29,.012,.005),float3(.015,.32,.209),
            float3(.61,.48,.246),float3(.445,.431,.381),float3(.049,.087,.104),float3(.19,.046,.002)};
        float3 base=colors[clamp(id,0,19)];
        bool glazing=id==4;
        bool panels=id==0 || id==1 || id==3 || id==8 || id==9 || id==17;
        float alloy=id==11?.98:(id==2 || id==10?.86:(id==1?.56:.095));
        float rough=glazing?.088:(id==11?.124:(id==2?.306:.46));
        float3 sun=sunlight();
        float ao=clamp(in.visibility.x,.04f,1.f);
        float direct=shadowAt(shadow,p+n*.006);
        if(u[2].x>0 || u[2].y==10) direct=smoothstep(.18,.89,in.visibility.y);
        float feet=length(fwidth(uv));
        float fine=1.-smoothstep(.017,.095,feet);
        float grain=hash3(floor(p*341.1));
        float streak=noise(uv*float2(2.6,41.));
        float soot=noise(uv*float2(1.9,3.6));
        float wear=min(1.,1.-u[1].z+.31*u[4].w);
        float3 along=dfdx(p), across=dfdy(p);
        float2 du=dfdx(uv), dv=dfdy(uv);
        float3 tangent=along*dv.y-across*du.y;
        float3 bitangent=across*du.x-along*dv.x;
        float orientation=sign(du.x*dv.y-du.y*dv.x);
        // Stagger longitudinal seams by course. The developed coordinates follow curves around each plate.
        float2 q=uv*float2(.636,1.153);
        q.x+=.36*floor(q.y)+.22*floor(q.y*.31);
        float2 dist=.5-abs(fract(q)-.5);
        float2 width=max(float2(.0005),fwidth(uv)*float2(.636,1.153));
        float2 groove=1.-smoothstep(.002-width*.46,.007+width*.46,dist);
        float2 lip=smoothstep(.004,.014,dist)*(1.-smoothstep(.015,.029+width*.25,dist));
        float age=hash3(float3(floor(q),seed));
        if(panels && feet>.000001) {
            float visible=1.-smoothstep(.08,.34,feet);
            float joint=max(groove.x,groove.y)*visible;
            float fastener=length((dist-float2(.031,.066))*float2(1.6,.86));
            float stud=(1.-smoothstep(.008,.024+feet*.3,fastener))*fine;
            float2 bump=(lip*sign(fract(q)-.5))*.34*visible;
            if(dot(tangent,tangent)>1e-16 && dot(bitangent,bitangent)>1e-16)
                n=normalize(n+orientation*(normalize(tangent)*bump.x+normalize(bitangent)*bump.y));
            if(id==0 || id==17) {
                float band=abs(p.x+1.69-.67*seed+p.z*.47);
                int pattern=int(u[5].w);
                if(pattern==0) band=max(0.,2.21-p.x);
                if(pattern==2) band=abs(abs(p.x+.35+p.z*.19)-.23)+.05;
                if(pattern==3) band=age>.86?.0:1.;
                if(pattern==4) band=abs(p.x+1.72-.74*abs(p.y));
                if(pattern==5) band=abs(p.y)+max(.0,-p.z);
                if(band<.121 || (band>.155 && band<.185)) base=mix(base,accent,.88);
                // Painted unit markings, matching the ship's four-bit registration.
                float reg=(p.x-.29)*14.;
                if(reg>0. && reg<4. && abs(p.z-.12)<.062 && abs(n.y)>.74 && fract(reg)<.6)
                    base=((int(u[3].w)>>int(reg))&1)==0 ? float3(.021) : float3(.65);
                if(role==1 && abs(p.x)<.4) base=fract(dot(floor(p*5),float3(.5)))<.1?accent:float3(.83);
                if(role==2 && abs(p.x-p.z*.7-.64)<.16) base=accent;
            }
            base*=.63+.36*age+.154*soot;
            base*=1.-.34*smoothstep(.49,.78,streak)*pow(1.-ao,1.2);
            if(uv.y>0.0 && age<.22 && dist.y<.19 && dist.y>.081 && dist.x>.18) {
                float vent=smoothstep(.31,.39,fract(uv.x*16.));
                base*=1.-visible*(.37+.47*vent);
            }
            base*=1.-.77*joint-.55*stud;
            base+=.072*max(lip.x,lip.y)*visible+.21*stud*smoothstep(.011,.018,fastener);
            float chip=smoothstep(.69,.89,streak+.24*grain)*fine;
            if(min(dist.x,dist.y)<.029*chip) { base=float3(.32,.307,.296); alloy=.8; }
            // Fine ceramic warnings near access corners.
            if(age>.81 && dist.y>.114 && dist.y<.155 && dist.x<.146 && dist.x>.049)
                base=mix(base,float3(.67,.18,.012),fine);
        }
        if(!glazing) {
            base*=mix(.92,1.042,grain)*(.918+.151*streak);
            rough+=.12*(streak-.5)+.086*(grain-.5);
        }
        if(id==18 || id==9) base*=.55+noise(uv*9.)*.8;
        float burn=smoothstep(1.-wear,1.3-wear*.24,soot*.69+age*.36+grain*.11);
        base*=1.-burn*.93;
        rough=clamp(rough+.28*burn,.045f,.91f);
        float3 f0=mix(float3(glazing?.065:.043),base,alloy);
        float nv=saturate(dot(n,v));
        float3 r=reflect(-v,n);
        float3 reflectedLight=reflected(r,rough,hangar);
        float3 rim=normalize(float3(.47,.78,.33));
        float3 solar=float3(2.27,1.89,1.6)*direct;
        float3 back=float3(.36,.68,1.11)*ao;
        float3 diffuse=base*(1.-alloy*.88);
        float3 bounce=mix(float3(.135,.16,.21),float3(.21,.278,.353),.5+.5*n.z)*ao*ao;
        float3 lit=diffuse*(bounce+solar*max(0.,dot(n,sun))+back*max(0.,dot(n,rim)));
        float3 ground=normalize(float3(.67,-.11,-.73));
        lit+=ao*float3(.34,.29,.25)*(diffuse*saturate(dot(n,ground))+specular(n,v,ground,f0,rough+.13));
        lit+=solar*specular(n,v,sun,f0,rough)+back*specular(n,v,rim,f0,rough+.036);
        float3 F=f0+(max(float3(1.-rough),f0)-f0)*pow(1.-nv,5.);
        lit+=reflectedLight*F*ao*(1.-.53*rough);
        if(glazing) lit+=reflectedLight*float3(.025,.075,.105)*ao;
        if(id==5) lit+=float3(.68,2.34,4.72)*power;
        if(id==6 || (id>=12 && id<=16) || id==19) lit+=base*(power>0. ? 4.7 : .07);
        if(id==7 || id==2) lit+=float3(.013,.14,.25)*power*smoothstep(1.78,3.36,-p.x)*max(0.,-n.x);
        float3 field=u[3].y==2?float3(.5,.21,1.):(u[3].y==1?float3(.11,.81,.52):float3(.08,.52,1.));
        lit+=field*u[3].x*pow(1.-nv,3.)*.34;
        // Filmic highlight rolloff, retain structure in the white enamel and in the engine flares.
        float3 x=max(float3(0.),lit*.84-.005);
        return float4(saturate((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14)),1.);
    }
    """
}
