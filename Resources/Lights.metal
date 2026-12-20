// Lumaform: original analytic light fields. Distances are in units of frame height.
#include <metal_stdlib>
using namespace metal;
constant float TAU=6.28318530718;
struct Input {
    float4 frame, shape, light;
    float4 c0,c1,c2,c3;
};
struct World {
    float t, seed, size, bend, detail, glow, px;
    float3 a,b,c,d;
};
vertex float4 fullScreen(uint v [[vertex_id]]) {
    return float4(v==1 ? 3.0 : -1.0, v==2 ? 3.0 : -1.0,0,1);
}
float2 rot(float2 p,float a) {
    return p*cos(a)+float2(-p.y,p.x)*sin(a);
}
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float hash(float2 p) {
    float3 q=fract(p.xyx*float3(0.1031,0.1030,0.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise(float2 p) {
    float2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+float2(1,0)),f.x),
        mix(hash(i+float2(0,1)),hash(i+1.),f.x),f.y);
}
float clouds(float2 p) {
    float sum=0.,v=.53;
    for(int i=0;i<6;i++) {
        sum+=v*noise(p);
        p=float2(1.63*p.x+1.22*p.y,1.63*p.y-1.22*p.x)+12.5;
        v*=.504;
    }
    return sum;
}
float filament(float d,float w,float px) {
    return (1.-smoothstep(max(0.,w-px*.66),w+px*.66,abs(d)))*min(1.,1.6*w/px);
}
float3 stars(float2 p,World u,float amt) {
    float3 light=0.;
    for(int i=0;i<3;i++) {
        float freq=12.+float(i*i)*12.;
        float2 q=p*freq+float(i)*123.785+u.seed;
        float2 cell=floor(q);
        float h=hash(cell);
        float2 d=fract(q)-.15-.7*fract(h*float2(457.1,751.71));
        float r2=dot(d,d);
        float sz=(.0006+.00085*fract(h*41.0))/(1.+.51*i);
        float w=(sz+.42*u.px)*freq;
        float star=exp(-r2/(w*w))*min(1.,sz/u.px*2.);
        if(i==0) star+=.23*exp(-r2*220.)+.34*exp(-min(abs(d.x),abs(d.y))*215.-r2*32.);
        star*=smoothstep(1.-amt*.37,1.,h)*(.72+.28*sin(u.t*1.5+h*500.));
        light+=star*(.5+mix(u.a,u.b,fract(h*19.99)));
    }
    return light;
}
float3 nebula(float2 p,World u) {
    float2 q=p*float2(2.1,3.1)+float2(u.seed*.53+u.t*.022,-u.t*.018);
    float field=clouds(q+clouds(q*.78+4.));
    float haze=pow(max(.0,field),3.);
    float f=.4+.35*cos(p.x*7.+field*4.);
    return mix(u.d,u.a,f)*haze*.52+u.b*haze*haze*.31;
}
float3 horizon(float2 p,World u) {
    float y=p.y, t=u.t, s=u.seed;
    float r=.112+.112*u.size;
    float2 center=float2(.07*sin(s*2.513274),.092+.016*sin(.33*t+s));
    p.x-=center.x;
    float2 q=p-float2(0,center.y);
    float len=length(q), di=len-r, a=atan2(q.y,q.x);
    float horizon=-.062;
    float3 dark=float3(.009,.008,.043)+u.d*.043;
    float3 col=dark+nebula(p,u)*(.73+.7*u.detail);
    col+=stars(p+float2(.0016*t,.001*t),u,.6+1.8*u.detail);
    float3 corona=mix(u.a,u.c,smoothstep(.02,.18,-q.y));
    float bloom=1./(1.+12.*max(0.,di));
    col+=u.d*bloom*.59+corona*bloom*bloom*.72;
    // Two very fine orbital tracks sweep through the sky.
    for(int i=0;i<2;i++) {
        float radius=r+.058+.088*i;
        float b=(1.2-i*2.7)+.1*t*(i*2-1);
        col+=mix(u.b,u.a,.37)*filament(len-radius,.00048,u.px)*(.24+.17*cos(a*3.+b));
        float dist=length(q-radius*float2(cos(b),sin(b)));
        col+=(.4+u.c)*(.75*bell(dist*325.)+.16*bell(dist*85.));
    }
    float top=smoothstep(-r,r,q.y);
    float plasma=noise(float2(a*24.+s,len*50.+t*.6))*.2+noise(float2(a*9.-t*.28,len*20.))*.4;
    float3 planet=dark*.36+u.d*.09+u.a*sq(1.-top)*.58+u.c*pow(1.-top,10.)*.45;
    planet+=mix(u.d,u.a,.55)*pow(saturate(len/r),5.)*(.14+plasma*.22);
    col=mix(planet,col,smoothstep(-u.px,u.px,di));
    float3 edge=mix(u.a,u.c,saturate(.38-.7*q.y/r+.22*sin(a*3.+t*.24)));
    col+=u.glow*edge*((.75+plasma)*exp(-abs(di)*105.)+.35*exp(-abs(di)*25.))+
        (.56+edge)*filament(di,.00155,u.px)*1.4;
    col+=u.glow*u.c*bell((y-horizon)*14.)*bell(p.x*3.2);
    // A shallow reflecting pool. Foreshortened noise samples create moving ripples.
    float z=horizon-y;
    float perspective=1./(.06+max(0.,z));
    float wave=noise(float2(p.x*perspective*3.,perspective*13.+t*1.3));
    float rip=noise(float2(p.x*33.,y*354.+wave*3.-t));
    float lane=bell((p.x+.11*(wave-.5))*(5.+.3*perspective));
    float3 water=dark+u.d*.14+mix(u.d,u.a,wave)*(.17+.16*rip);
    water+=mix(u.a,u.c,exp(-z*8.))*lane*(.43+3.8*sq(rip)*wave)*exp(-z*3.);
    col=mix(col,water,smoothstep(-.001,.001,z));
    col+=u.glow*(u.c+.3)*exp(-abs(z)*215.-abs(p.x)*8.);
    // Layered contour fields. Each band has its own phase, relief and travelling lights.
    for (int j=0;j<7;j++) {
        float i=float(j), f=i/6.;
        float phase=1.92*i+s;
        float xx=p.x*(1.65-.64*f);
        float side=smoothstep(-.1,.1,p.x);
        float sw=sin(xx*5.2+.76*sin(xx*4.-.47*t+phase)+phase*.85+.28*t);
        float sw2=sin(11.*xx-t*.41+phase+1.9*sw);
        float amp=(.66+u.bend*.83)*smoothstep(.06,.72,abs(xx));
        float crest=horizon+.018-.36*pow(f,1.55)+amp*(.126+.084*sw+.045*sw2+.026*sin(xx*16.+phase+.48*t));
        float dy=crest-y;
        float thick=.074+.118*f;
        float3 hue=mix(u.d,mix(u.b,u.a,side),.46+.44*cos(i*2.97+xx*6.+t*.18));
        hue=mix(hue,mix(u.a,u.b,side),.41*(.5+.5*sin(xx*9.-t*.59+i)));
        hue=pow(hue,float3(1.46))*1.38;
        float3 hot=mix(hue,u.c,.19*side+.04);
        float sh=.65+.35*sin(xx*12.+phase+.6*t);
        float v=dy/thick;
        float dens=13.+9.*u.detail;
        float strip=log(1.+max(v,0.)*2.)*(dens+4.*sin(xx*5.+phase+t*.31));
        float aa=max(.01,fwidth(strip));
        float dist=abs(fract(strip+.5)-.5);
        float line=filament(dist,.092,aa)*(1.-smoothstep(.35,.94,aa));
        float dline=abs(fract(xx*32.+v*.52+sin(v+phase)*.77+.45*t)-.5);
        float grid=filament(dline,.026,.06)*(.08+.12*sh);
        float3 body=dark*.7+hue*(.025+.16*exp(-v*3.));
        float strength=.56+.52*f+.37*sh;
        body+=hue*(line+grid)*strength*exp(-v*1.26);
        body+=hot*line*bell(dline*23.)*exp(-v*1.55)*1.8;
        float mask=smoothstep(-u.px*1.5,u.px*1.5,dy);
        float fade=smoothstep(-.02,.24,abs(p.x)+f*.18);
        col=mix(col,body,mask*smoothstep(.012,.139,abs(p.x)+.18*f));
        col+=hue*u.glow*fade*exp(-abs(dy)*66.)*(.33+.77*sh);
        col+=(hot+.25)*filament(dy,.00084,u.px*1.42)*(.58+.65*sh)*fade;
    }
    col+=stars(p*1.53+float2(-.008*t,-.012*t),u,.65*u.detail)*(.17+.63*smoothstep(.05,.25,-y));
    return col;
}
float3 space(float2 p,World u) {
    return .012+u.d*.034+nebula(p,u)*.46+stars(p+u.t*.002,u,.32+1.75*u.detail);
}
float3 vortex(float2 p,World u) {
    float t=u.t,s=u.seed;
    p+=.032*float2(cos(.32*t),sin(.42*t));
    float r=length(p)+.0005;
    float a=atan2(p.y,p.x);
    float3 col=space(p,u)*.64+u.d*exp(-r*6.)*.55;
    float sides=3.+floor(4.99*u.size);
    float period=TAU/sides;
    float z=log(r)*3.4-t*.66;
    float angle=a+.084*t+z*(.095+.247*u.bend)+.125*sin(z*.61+t*.5+s);
    float fac=cos(fract(angle/period+.5)*period-period*.5);
    float2 grid=float2(a/TAU*140.,z*.47);
    float rnd=hash(floor(grid));
    float2 uv=fract(grid)-.5;
    col+=mix(u.c,u.b,rnd)*bell(uv.x*24.)*bell(uv.y*6.)*smoothstep(.54,.98,rnd)*.93;
    // Portal edges are traced against nested polygonal planes.
    for(int j=0;j<15;j++) {
        float i=float(j)+fract(t*.53)-14.;
        float f=saturate((i+14.)/14.);
        float size=.805*exp(i*.244);
        float theta=a+.11*t+i*(.08+.28*u.bend)+.22*sin(i*.73+.38*t+s);
        float l=fract(theta/period+.5)-.5;
        float h=cos(period*l);
        float depth=r*h-size;
        float d=abs(depth);
        float node=length(float2(depth,(.5-abs(l))*r*period));
        float b=.5+.5*sin(i*.98+t*.45+s+cos(l*6.28));
        float3 hue=mix(u.a,u.b,b);
        hue=mix(hue,u.c,.37*pow(b,4.));
        float width=mix(.00055,.0022,f);
        float br=(.17+.83*f)*smoothstep(0.,.08,f)*(1.-smoothstep(.87,1.,f));
        float dash=smoothstep(.4,.49,abs(l))+.57*step(.63,fract(l*16.+.6));
        float fill=.7+.3*cos(6.28*l);
        col+=br*hue*(exp(-d*33.)*.13+.63*exp(-d*179.))*u.glow;
        col+=br*(hue+.4)*filament(d,width,u.px)*1.62*fill;
        col+=br*hue*filament(d-.042*size,width*.52,u.px)*dash;
        col+=br*(u.c+.15)*(.52*exp(-node*81.)+filament(node,.005*f,u.px));
    }
    float ray=abs(fract(angle/period)-.5);
    col+=u.b*.25*exp(-ray*49.)*fac;
    col+=u.c*u.glow*.29*bell(p.y*83.)*bell(p.x*4.);
    return col*smoothstep(.012,.037,r);
}
float3 silk(float2 p,World u) {
    float t=u.t*.74, s=u.seed;
    p=rot(p,-.18+.15*sin(s+t*.24))*(1.3-u.size*.56);
    float3 col=space(p,u)*.38;
    float x=p.x;
    for(int j=0;j<6;j++) {
        float f=float(j), k=f*.94+s*.27;
        float a=x*4.25+k+.39*t;
        float b=1.6*x+f*1.23-.32*t;
        float y=.135*sin(x*3.5+.29*t+s*.63)+.105*sin(a+sin(b*.9))+.032*(f-2.5);
        float width=.075+.165*(.5+.5*sin(3.61*x+.42*t+k));
        float dy=p.y-y-.051*sin(b*4.+.8*cos(a))*u.bend;
        float v=dy/width;
        float m=v*.73+sin(v*1.4+a)*.28+.2*cos(b);
        float3 hue=mix(u.b,u.a,.5+.5*cos(m*3.+k+a*.32));
        hue=mix(hue,u.c,pow(.5+.5*sin(f*1.87+a*.76+v*.94),4.));
        float strand=pow(.5+.5*sin((75.+100.*u.detail)*m+sin(132.*m)*.6+a*3.),4.);
        float envelope=exp(-abs(v)*3.3);
        float fold=sq(.5+.5*cos(5.*m+b+sin(a)));
        float br=(.52+.48*sin(2.*b+.8*sin(a)))+.25;
        float lines=(.12+strand*.48)*(.29+fold);
        float rim=bell(dy*186.)+.38*bell(dy*50.)+.18*bell(dy*17.);
        col*=1.-.48*bell(v*1.98);
        col+=br*hue*(envelope*(lines+.12)+rim*u.glow+.78*fold*bell((v+.21)*9.));
        col+=br*(.26+hue)*filament(dy,.00084,u.px)*.72;
        col+=br*u.d*bell(v*1.45)*.13;
    }
    return col+stars(p-float2(u.t*.011,u.t*.009),u,u.detail*.92)*.76;
}
float3 prism(float2 p,World u) {
    float t=u.t,s=u.seed;
    float h=-.145, z=max(0.,h-p.y);
    float w=1./(z+.035);
    float ripple=noise(float2(p.x*12.*w,w*11.-t*.42))-.5;
    float wav=noise(float2(p.x*4.*w,w*4.+t*.36))-.5;
    float2 q=p;
    if(z>0.) {
        q.y=2.*h-q.y+(.028+.14*z)*ripple+.061*wav;
        q.x+=.091*ripple+.052*wav;
    }
    float radius=.144+.096*u.size;
    q.y-=.092+.015*sin(t*.72+s);
    float r=length(q),a=atan2(q.y,q.x);
    float3 col=space(q,u)+u.d*(.14+1.1*pow(saturate(1.-r),5.));
    float m=h-q.y+.045*sin(q.x*3.+s);
    col+=mix(u.c,u.a,.65)*bell((m-.066)*6.)*(.1+.7*clouds(q*float2(4.,10.)+s+t*.034));
    float arc=r-radius*1.21;
    col+=u.b*(.22+.43*u.glow)*exp(-abs(arc)*22.);
    col+=(u.c+.35)*(.94*filament(arc,.0015,u.px)+.34*exp(-abs(arc)*227.));
    col+=u.c*filament(arc-.029,.00062,u.px)*(.42+.41*cos(3.*a-t*.27));
    col+=u.a*filament(arc-.064,.003,u.px)*step(.78,fract(a*46.+t*.4))*.58;
    // Intersect the orthographic view ray with eight planes of a spinning octahedron.
    float3 o=float3(q.x/radius,q.y/radius,3.2), rd=float3(0.,0.,-1.);
    float az=t*.39+s, el=.16+.48*u.bend*sin(t*.42+1.1);
    o.xy=rot(o.xy,.19*sin(.55*t+s)); o.yz=rot(o.yz,el); o.xz=rot(o.xz,az);
    rd.yz=rot(rd.yz,el); rd.xz=rot(rd.xz,az);
    float near=-100.,far=100.;
    float3 norm=0.;
    for(int j=0;j<8;j++){
        float3 normal=float3((j&1)?1.:-1.,(j&2)?1.:-1.,(j&4)?1.:-1.);
        normal.xz*=1.21;
        float dt=dot(normal,rd);
        float len=(1.-dot(normal,o))/(dt+1e-6);
        if(dt<0. && len>near){near=len;norm=normalize(normal);}
        if(dt>=0.)far=min(far,len);
    }
    if(near<far) {
        float3 pos=o+rd*near;
        float3 ref=reflect(rd,norm);
        float3 v=abs(pos);
        float edge=min(v.x,min(v.y,v.z));
        float f=.5+.5*sin(6.35*dot(ref,pos)+4.24*ref.y+1.97*ref.x+.67*t);
        float g=.5+.5*sin(3.*ref.y+2.3*ref.z+7.*v.y);
        float3 glass=mix(u.a,u.b,f)*(.08+.64*pow(g,3.));
        glass+=mix(u.d,u.c,g)*(.13+pow(f,7.));
        glass+=u.b*.54*pow(.5+.5*sin(20.*dot(pos,ref)+.7*t),19.);
        glass+=u.c*.32*pow(.5+.5*sin(62.*dot(o+rd*far,ref)-t),38.);
        col=glass+(.6+u.c)*exp(-edge*146.)+u.a*u.glow*.45*exp(-edge*18.);
    }
    if(z>0.) {
        col=col*(.53+.45*ripple)*exp(-z*2.)+u.d*(.07+.08*wav);
        col+=u.b*bell((length(float2(p.x,z*5.4))-.22+ripple*.04)*110.)*1.4;
        col+=u.a*bell((length(float2(p.x,z*5.4))-.29+wav*.04)*100.)*.65;
    }
    col+=u.c*exp(-abs(p.y-h)*260.)*bell(p.x*3.)*u.glow;
    return col;
}
float3 orbit(float2 p,World u) {
    float t=u.t;
    p=rot(p,-.32+.16*sin(u.seed+.21*t));
    float r=length(p)+.00001;
    float size=.108+.115*u.size;
    float a=atan2(p.y,p.x);
    float lens=1.-.90*sq(size/r);
    float3 col=space(p*max(.01,lens),u)+u.d*.07;
    float arc=r-size;
    float3 gas=mix(u.a,u.c,.55+.45*sin(a-.7));
    float3 ring=mix(u.b,u.a,.5+.5*cos(a+t*.16));
    float drift=clouds(3.4*rot(p,.23*t+1.42*size/r)+u.seed);
    col+=(gas*.46+u.d*.47)*exp(-abs(arc)*6.)*(.25+drift);
    col*=smoothstep(-.006,.004,arc);
    col+=(gas+.31)*(filament(arc,.0023,u.px)+.51*exp(-abs(arc)*240.));
    col+=ring*exp(-abs(arc)*53.)*.85*u.glow;
    // Two lensed branches of a thin, striated accretion disk.
    for(int i=0;i<2;i++) {
        float sign=i==0?1.:-1.;
        float h=sign*p.y;
        float side=p.x;
        float extent=sqrt(max(0.,1.-sq(p.x/size*.81)));
        float off=(i==0?1.17:.98)*size*extent;
        float back=h-off;
        float path=mix(back,h,smoothstep(size*1.01,size*1.48,abs(p.x)));
        float d=mix(path, r-size*(i==0?1.2:1.05),.82*smoothstep(.005,.09,h));
        float disk=(.044+u.bend*.063)*(1.-.43*extent);
        float f=d/disk;
        float lane=f*18.+3.*sin(6.*side+f*.47+t*.27);
        float cloud=noise(float2(lane+u.seed,side*6.+t*.89));
        float streak=noise(float2(lane*3.85,side*22.+t*1.92));
        float3 hue=mix(ring,gas,.5+.5*sin(3.*side+f*2.+1.5));
        float power=exp(-abs(f)*2.95)*(.29+cloud*.91+.81*streak);
        power+=pow(.5+.5*cos(lane*1.06),4.)*exp(-abs(f)*1.83)*.41;
        col+=hue*power*(.43+.74*u.glow)*bell(side*1.55)*smoothstep(-.013,.024,h+.013);
        col+=(u.c+.43)*exp(-abs(d)*297.)*bell(side*1.95);
    }
    col+=(u.c+.41)*bell(length((p+float2(size*1.21,-.013))*float2(.53,1.))*31.)*u.glow;
    return col;
}
// Spirit Grove. A moonlit aqueduct clearing with a mirrored forest and firefly paths.
float cover(float d,float px) { return 1.-smoothstep(-px,px,d); }
float3 grove(float2 p,World u) {
    float t=u.t, s=u.seed;
    float3 night=.012+u.d*.124+float3(.009,.016,.056);
    float3 leaf=u.a*.76+u.b*.21;
    float3 blue=u.b*.64+float3(.046,.074,.39);
    float3 gold=.94*u.c+.12;
    float lake=-.222;
    float water=max(0.,lake-p.y);
    float2 q=p;
    float rip=0.;
    if(water>0.) {
        float z=1./(.042+water);
        rip=noise(float2(p.x*z*5.,z*10.-1.15*t))-.5;
        float wave=noise(float2(p.x*25.,p.y*281.+1.7*t))-.5;
        q.y=lake+water+(.015+.071*water)*(rip+wave);
        q.x+=rip*.039+wave*.022;
    }
    float x=q.x,y=q.y, ax=abs(x);
    float2 wind=float2(.0035*sin(t*1.24+7.*x),.002*cos(9.*x+t*.72));
    float forest=clouds((q+wind)*8.+s);
    float leaves=noise((q+wind)*145.)*.48+noise((q+wind)*63.)*.52;
    float rough=forest*.66+leaves*.34;
    float2 moon=q-float2(.0,.045);
    float r=length(moon);
    float radius=.046+.060*u.size;
    float3 col=night+blue*.26;
    col+=blue*(.38+forest*.34)*bell(r*3.7);
    col+=stars(q*.85+float2(.003*t,0),u,u.detail*1.6);
    col+=gold*.087*bell((y-.09)*4.);
    float haze=clouds(q*float2(3.,7.)+float2(t*.055,s));
    col+=mix(blue,leaf,.5)*.47*pow(haze,2.);
    col+=(.6+blue)*u.glow*.85*exp(-abs(r-radius)*19.);
    col+=cover(r-radius,u.px)*(float3(1.8,1.75,1.54)+blue*1.65)*(1.-.44*forest);
    // Staggered layers of trees, lost in the fog near the middle of the glade.
    for(int j=0;j<4;j++) {
        float f=float(j);
        float freq=14.-f*3.35;
        float a=x*freq+s*.28+f*23.35+.17*sin(5.*y+f*2.41)+.036*sin(y*21.+f);
        float cell=floor(a);
        float h=hash(float2(cell+15.,f));
        float dx=(fract(a)-.25-.45*h);
        float w=(.051+h*.071+.039*f)*(.94-.24*y);
        float dist=abs(dx)-w-.012*(rough-.5);
        float fork=min(abs(abs(dx)-(.16+y*.51-h*.46)),abs(dx-.42+y*.82));
        float limb=fork-.028*(1.+f*.44)*saturate(1.-abs(dx)*2.);
        float amount=cover(min(dist,limb),u.px*freq);
        float fog=smoothstep(.065+.047*f,.135+.104*f,ax);
        float3 trunk=mix(blue*.41+night,night*.48,f/3.)*(.72+.46*h);
        trunk+=leaf*.21*saturate(1.-abs(dx/w+sign(x)) * 3.)*forest;
        col=mix(col,trunk,amount*fog*(.47+.17*f));
        float bush=-.125+.18*ax+.052*sin(11.*x+f*2.6)-.037*f+.21*(rough-.48);
        col=mix(col,trunk*.84+leaf*.23*rough,cover(y-bush,u.px)*.92);
    }
    col+=blue*bell((y+.061)*10.)*(.33+.37*haze)*exp(-1.35*ax);
    float shaft=(x-.45)/(1.38-y);
    float light=noise(float2(shaft*33.+t*.09,s))+.44*noise(float2(shaft*121.-t*.12,s));
    col+=mix(gold,blue,.55)*pow(light,3.)*bell((shaft+.17)*3.8)*smoothstep(-.24,.45,y)*.53;
    // Each stone has a separate chipped edge, bevel and softly illuminated inscription.
    float2 arch=float2(x,y-.009);
    float rr=length(float2(arch.x,max(0.,arch.y)));
    float angle=atan2(max(.0,arch.y),arch.x);
    float stepID=arch.y>0.?angle*15./3.14159:-arch.y*17.;
    float block=hash(float2(floor(stepID),sign(x)*.6));
    float cut=abs(rr-.188)-.035-.006*block-.012*(rough-.5);
    float seams=(.027-min(fract(stepID),1.-fract(stepID)))*.042;
    float dist=max(cut,seams);
    float mineral=clouds(q*22.+s);
    float3 stone=night*.49+mix(blue,leaf,.42)*(.043+block*.068+.15*mineral);
    stone+=blue*.45*exp(-abs(rr-.153)*135.)+leaf*.27*exp(-abs(rr-.219)*202.);
    float moss=smoothstep(.44,.73,rough+.16*smoothstep(.167,.222,rr));
    stone=mix(stone,leaf*(.13+.39*leaves),moss);
    float etch=abs(rr-.188)+.42*abs(fract(stepID)-.5)*.1;
    float glyph=filament(etch-.013,.0012,u.px)*(.52+.48*sin(t*1.2+floor(stepID)*.72));
    stone+=gold*glyph*1.65*u.glow;
    stone+=gold*filament(abs(rr-.187)-.023,.00086,u.px)*.50;
    col=mix(col,stone,cover(dist,u.px)*smoothstep(-.19,-.178,y));
    float crest=.217-abs(x)*.39+(rough-.5)*.14;
    float ivy=max(y-crest,abs(rr-.209)-.021-(rough-.48)*.13);
    col=mix(col,leaf*(.16+leaves*.54),cover(ivy,.002)*smoothstep(.1,.17,y));
    // Mossy banks and the stone stair leading up through the arch.
    float bank=lake+.039+.108*smoothstep(.085,.6,ax)+.125*(rough-.43);
    float3 soil=night*.65+leaf*(.03+.38*leaves*exp(-abs(y-bank)*25.));
    soil+=blue*.1*forest;
    col=mix(col,soil,cover(y-bank,u.px));
    float stair=(y-lake)*69.;
    float stoneWidth=.206-.012*floor(stair);
    if(stair>=0. && stair<6. && ax<stoneWidth+.004*leaves) {
        float lit=smoothstep(.53,.94,fract(stair));
        col=night*.67+blue*(.07+.38*lit)*(.56+mineral)+leaf*.21*moss;
        col+=gold*.14*lit*bell(x*10.);
    }
    // Thick trunks and irregular hanging vines frame the clearing.
    float barkX=ax-.625+.054*sin(y*6.+sign(x)*1.66)-.032*sin(y*10.+s);
    float root=.084+.14*exp(-max(0.,y+.23)*10.);
    float wood=abs(barkX)-root-.028*(rough-.5);
    float limb=abs(ax-.88+y*.99+.054*sin(x*15.+y*9.))-.063+.035*y;
    wood=min(wood,limb);
    float bark=noise(float2(barkX*93.,y*7.));
    float3 oak=night*.48+blue*(.008+.075*bark)+leaf*.06*forest;
    oak+=leaf*exp(-abs(wood)*52.)*rough*.41;
    col=mix(col,oak,cover(wood,u.px));
    float ceiling=.48-.35*ax+.36*(rough-.5)+.043*sin(x*22.+s);
    float va=(x+.003*sin(t+8.*y))*25.;
    float vine=hash(float2(floor(va),s));
    float bottom=.45-.32*ax-.204*vine;
    float strand=abs(fract(va)-.5+.15*sin(y*33.+vine*17.+t*.37));
    col=mix(col,night*.5+leaf*rough*.12,cover(strand-.026-.117*smoothstep(.51,.66,leaves),.024)*smoothstep(bottom,bottom+.055,y));
    float3 canopy=night*.48+leaf*(.036+.05*rough+.37*leaves*exp(-abs(y-ceiling)*12.));
    col=mix(col,canopy,cover(ceiling-y,u.px));
    col+=gold*.09*bell((y+.161)*37.)*(.71+.23*sin(t))*bell(x*4.5);
    if(water>0.) {
        col=col*(.69+rip*.35)*exp(-water*1.35)+blue*(.06+.11*rip);
        float ripple=length(float2(x,(water-.132)*3.8));
        float cycle=fract(t*.29);
        col+=blue*filament(ripple-.34*cycle+.011*rip,.002,u.px*3.)*sin(cycle*3.14159)*.9;
        col+=gold*bell((x+rip*.17)*13.)*pow(rip+.5,5.)*.67;
    }
    float nearBank=.53+.081*sin(8.*p.y+sign(p.x)*.64)+.83*(p.y+.22)+.22*(rough-.51);
    float shore=max(nearBank-abs(p.x),p.y+.09-.11*ax);
    col=mix(col,night*.47+leaf*(.05+.41*rough*exp(-abs(shore)*18.)),cover(shore,u.px));
    // Stems and luminous wildflowers along the banks.
    if (p.y<-.10 && ax>.25) {
        for(int j=0;j<3;j++) {
            float i=float(j);
            float gx=(x+.003*sin(t*1.8+9.*x))*(38.+8.*i)+i*3.5;
            float rnd=hash(float2(floor(gx),i+21.));
            float bot=-.3-.105*i+.29*(ax-.43)+.036*(rnd-.5);
            float len=.026+.078*rnd;
            float v=(p.y-bot)/len;
            float dx=fract(gx)-.5+.29*sin(v*1.74+rnd*32.);
            float blade=cover(abs(dx)-.18*(1.-v),.035)*smoothstep(0.,.21,v)*(1.-smoothstep(.85,1.,v));
            float fade=smoothstep(.29,.45,ax)*smoothstep(.10,.14,-p.y);
            col=mix(col,leaf*(.08+.37*rnd*v),blade*fade);
            float dist=length(float2(dx,(v-.93)*2.7));
            col+=mix(blue,gold,rnd)*step(.69,rnd)*fade*((bell(dist*7.)*1.9+.36*bell(dist*3.))*(1.-smoothstep(.09,.23,dist)));
        }
    }
    // Small moving lanterns brighten as they emerge from the foliage.
    for(int j=0;j<3;j++){
        float i=float(j);
        float2 point=p*(4.+4.*i)+float2(s+i*1.77,-.19*t);
        float n=hash(floor(point)+s);
        float2 d=fract(point)-.5-.33*float2(sin(n*183.+t*.84),cos(n*474.+t*.91));
        float br=sq(.5+.5*sin(t*1.67+n*125.))*smoothstep(.67-u.detail*.61,.84,n);
        float l=length(d);
        col+=mix(gold,blue,n*.56)*br*(bell(l*43.)*2.7+u.glow*.79*bell(l*9.));
    }
    // Several wandering lights trace independent loops above the pool.
    for(int j=0;j<3;j++){
        float i=float(j),a=t*(.46+i*.13)+i*2.09;
        float2 c=float2((.19+.28*u.bend)*sin(a),-.054+.08*sin(2.4*a)+.022*cos(t*1.7+i));
        float len=length(p-c);
        float3 hue=mix(gold,blue,i*.5);
        col+=hue*(.45+.55*u.glow)*(2.*bell(len*161.)+.86*bell(len*45.)+.18*bell(len*14.));
        col+=.9*bell(len*236.);
    }
    return col;
}
fragment float4 lightField(float4 pos [[position]], constant Input& v [[buffer(0)]]) {
    float2 uv=pos.xy/v.frame.xy-.5;
    float2 p=uv*float2(v.frame.x/v.frame.y,-1.);
    float unit=max(.60,min(1.,1.35*v.frame.x/v.frame.y));
    p/=unit;
    World u={v.frame.z,v.shape.x,v.shape.y,v.shape.z,v.shape.w,v.light.x,1./(v.frame.y*unit),
        v.c0.rgb,v.c1.rgb,v.c2.rgb,v.c3.rgb};
    float3 col;
    switch(int(v.frame.w)){
        case 1: col=vortex(p,u); break;
        case 2: col=silk(p,u); break;
        case 3: col=prism(p,u); break;
        case 4: col=orbit(p,u); break;
        case 5: col=grove(p,u); break;
        default: col=horizon(p,u);
    }
    // Secondary motion layers can be mixed with every field.
    if(v.light.w==1.) {
        float2 q=p+float2(u.t*.039,0.);
        float x=q.x;
        float y=p.y-.24-.06*sin(x*6.+u.t*.34)-.033*sin(13.*x);
        float a=noise(float2(x*53.,u.t*.24))+.45*noise(float2(x*194.,u.seed));
        col+=mix(u.a,u.b,.5+.5*sin(4.*x+u.seed))*exp(-abs(y-.047*a)*9.)*(.11+.64*a)*smoothstep(-.014,.014,y);
    } else if(v.light.w==2.) {
        float2 q=rot(p,-.56)*float2(1.76,11.);
        q.x+=u.t*.79;
        float2 id=floor(q);
        float n=hash(id+u.seed);
        float2 d=fract(q)-float2(.25,.12+.76*fract(n*87.));
        float weight=smoothstep(.56,1.,n)*smoothstep(-.25,0.,d.x)*exp(-abs(d.x)*5.);
        col+=(u.c+.6)*weight*(bell(d.y*68.)+bell(d.y*13.)*.42+bell(length(d)*69.)*1.6);
    } else if(v.light.w==3.) {
        for(int j=0;j<3;j++){
            float2 q=rot(p,.44*j-.6+.29*sin(u.t*.35+u.seed));
            float size=.37+.055*j;
            float d=length(q*float2(1.,2.6))-size;
            float a=u.t*(.47+.14*j)+2.5*j;
            float dist=length(q-size*float2(cos(a),sin(a)/2.6));
            col+=mix(u.b,u.c,.48)*(.49*filament(d,.00096,u.px)+.11*bell(d*96.));
            col+=(u.c+.32)*(.84*bell(dist*330.)+.42*bell(dist*64.));
        }
    } else if(v.light.w==4.) {
        for(int j=0;j<3;j++){
            float2 q=p*(4.+3.*j)+float2(sin(u.t*.35+j)*.43,-u.t*.22)+u.seed+j*12.;
            float n=hash(floor(q));
            float2 d=fract(q)-.5-.32*float2(sin(n*843.+u.t*.53),cos(n*221.+u.t*.43));
            float br=pow(.5+.5*cos(n*194.+u.t*.98),3.);
            col+=(.31+mix(u.a,u.c,n))*br*(bell(length(d)*47.)+.51*bell(length(d)*10.));
        }
    }
    col*=1.0-.66*dot(uv,uv);
    col*=v.light.y*1.22;
    col=1.-exp(-max(0.,col)*1.28);
    col=pow(col,float3(1.15))*1.08;
    float grain=(hash(floor(pos.xy))-.5)*(.022+.155*v.light.z);
    return float4(col+grain,1.);
}
