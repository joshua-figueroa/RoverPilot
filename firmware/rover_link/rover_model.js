// The rover on a turntable, drawn with the same shapes and sizes as RoverModel.swift and Capybara.swift in the app.
// It runs after the driving script and on its own, so a problem here can never stop the rover from being driven.
(()=>{
const canvas=$('stage'),gl=canvas.getContext('webgl2',{antialias:true,alpha:true});
if(!gl){canvas.hidden=true;return}
const {sin,cos,abs,min,max,PI,hypot,exp}=Math;
const still=matchMedia('(prefers-reduced-motion:reduce)');

// Matrices are column by column, as WebGL wants them.
const mul=(a,b)=>{const o=new Float32Array(16);for(let c=0;c<4;c++)for(let r=0;r<4;r++)for(let k=0;k<4;k++)o[c*4+r]+=a[k*4+r]*b[c*4+k];return o};
const all=(...m)=>m.reduce(mul);
const at=(x,y,z)=>[1,0,0,0, 0,1,0,0, 0,0,1,0, x,y,z,1];
const size=(x,y=x,z=x)=>[x,0,0,0, 0,y,0,0, 0,0,z,0, 0,0,0,1];
const turnX=a=>[1,0,0,0, 0,cos(a),sin(a),0, 0,-sin(a),cos(a),0, 0,0,0,1];
const turnY=a=>[cos(a),0,-sin(a),0, 0,1,0,0, sin(a),0,cos(a),0, 0,0,0,1];
const FLAT=[1,0,0,0, 0,0,1,0, 0,1,0,0, 0,0,0,1];  // lays a drawing down: y points to the front
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];
const unit=a=>{const l=hypot(...a)||1;return[a[0]/l,a[1]/l,a[2]/l]};
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const look=(eye,to)=>{
  const z=unit(sub(eye,to)),x=unit(cross([0,1,0],z)),y=cross(z,x);
  return[x[0],y[0],z[0],0, x[1],y[1],z[1],0, x[2],y[2],z[2],0, -dot(x,eye),-dot(y,eye),-dot(z,eye),1];
};

// Shapes are lists of corners, three to a triangle, each with a position and a normal.
const quad=(a,b,c,d,n)=>[[a,n],[b,n],[c,n],[a,n],[c,n],[d,n]];
function box(w,h,d){
  const out=[];
  for(let k=0;k<3;k++)for(const s of[-1,1]){
    const half=[w/2,h/2,d/2],n=[0,0,0],u=(k+1)%3,v=(k+2)%3;n[k]=s;
    const p=(a,b)=>{const q=[0,0,0];q[k]=s*half[k];q[u]=a*half[u];q[v]=b*half[v];return q};
    out.push(...quad(p(-1,-1),p(1,-1),p(1,1),p(-1,1),n));
  }
  return out;
}
function cylinder(h,r,steps=24){
  const out=[],p=(i,y)=>[cos(i/steps*2*PI)*r,y*h/2,sin(i/steps*2*PI)*r],n=i=>[cos(i/steps*2*PI),0,sin(i/steps*2*PI)];
  for(let i=0;i<steps;i++){
    const a=[p(i,-1),n(i)],b=[p(i+1,-1),n(i+1)],c=[p(i+1,1),n(i+1)],d=[p(i,1),n(i)];
    out.push(a,b,c,a,c,d);
    for(const y of[-1,1])out.push([[0,y*h/2,0],[0,y,0]],[p(i,y),[0,y,0]],[p(i+1,y),[0,y,0]]);
  }
  return out;
}
function sphere(r,steps=12){
  const out=[],p=(i,j)=>{const a=i/steps*PI,b=j/steps*2*PI,n=[sin(a)*cos(b),cos(a),sin(a)*sin(b)];return[n.map(v=>v*r),n]};
  for(let i=0;i<steps;i++)for(let j=0;j<steps;j++)out.push(p(i,j),p(i+1,j),p(i+1,j+1),p(i,j),p(i+1,j+1),p(i,j+1));
  return out;
}
function walls(line,depth){
  return line.flatMap((a,i)=>{
    const b=line[(i+1)%line.length],n=unit([b[1]-a[1],a[0]-b[0],0]),z=depth/2;
    return quad([...a,-z],[...b,-z],[...b,z],[...a,z],n);
  });
}
// Cuts a flat shape into triangles by snipping off one corner at a time.
function extrude(line,depth){
  const area=line.reduce((s,a,i)=>{const b=line[(i+1)%line.length];return s+a[0]*b[1]-a[1]*b[0]},0);
  const left=area>0?[...line]:[...line].reverse(),out=walls(left,depth);
  const side=(a,b,c)=>(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);
  for(let guard=0;left.length>2&&guard<2000;guard++){
    const n=left.length,i=guard%n,a=left[(i+n-1)%n],b=left[i],c=left[(i+1)%n];
    if(side(a,b,c)<=0)continue;
    if(left.some(p=>p!==a&&p!==b&&p!==c&&side(a,b,p)>=0&&side(b,c,p)>=0&&side(c,a,p)>=0))continue;
    for(const s of[-1,1])for(const p of[a,b,c])out.push([[...p,s*depth/2],[0,0,s]]);
    left.splice(i,1);
  }
  return out;
}
function ring(outer,inner,depth){
  const out=[...walls(outer,depth),...walls([...inner].reverse(),depth)];
  outer.forEach((a,i)=>{const j=(i+1)%outer.length;for(const s of[-1,1])out.push(...quad(...[a,outer[j],inner[j],inner[i]].map(p=>[...p,s*depth/2]),[0,0,s]))});
  return out;
}
const round=(n,r,from=0)=>Array.from({length:n},(_,i)=>[cos(from+i/n*2*PI)*r,sin(from+i/n*2*PI)*r]);
const curve=(n,f)=>Array.from({length:n+1},(_,i)=>f(i/n,1-i/n));

// Everything that moves together goes in one group and is drawn in one go.
const parts={table:[],body:[],head:[],wheel:[],figure:[],open:[],shut:[],plate:[],edge:[]};
const paint=(r,g,b,gloss=.2)=>[r**2.2,g**2.2,b**2.2,gloss];
function add(group,shape,colour,...place){
  const m=place.length?all(size(1),...place):size(1),out=parts[group];
  for(const[p,n]of shape){
    const q=[0,1,2].map(r=>m[r]*p[0]+m[4+r]*p[1]+m[8+r]*p[2]+m[12+r]);
    out.push(...q,...unit([0,1,2].map(r=>m[r]*n[0]+m[4+r]*n[1]+m[8+r]*n[2])),...colour);
  }
}

const LOW=.27,TOP=.62;
function decks(){
  const bumper=e=>curve(28,(t,u)=>[(-.56*u**3-.36*3*u*u*t+.36*3*u*t*t+.56*t**3)*e,(.86+.32*3*u*t)*e]);
  const half=[[.36,.86],[.36,.19],[.57,.19],[.57,-.19],[.36,-.19],[.36,-.86]];
  const outline=[...bumper(1),...half,...bumper(-1),...half.map(([x,y])=>[-x,-y])];
  const holes=[round(20,.09).map(([x,y])=>[x,y-.83])];
  for(const s of[-1,1])for(const[x,y,w,h]of[[s*.22-.05,.52,.10,.05],[s*.24-.02,-.62,.04,.14],[s*.44-.07,.07,.14,.04],[s*.24-.09,.86,.18,.035]])
    holes.push([[x,y],[x+w,y],[x+w,y+h],[x,y+h]]);
  const brown=paint(.72,.45,.32,.1),clear=paint(.88,.94,.96,1),white=paint(.84,.89,.91,.6),gap=paint(.24,.28,.32,0);
  // Cut edges catch the light, which is what makes clear plastic readable.
  const trace=(line,y,wide)=>line.forEach((a,i)=>{
    const b=line[(i+1)%line.length],dx=b[0]-a[0],dz=b[1]-a[1];
    add('edge',box(hypot(dx,dz)+wide*.6,.034,wide),white,at((a[0]+b[0])/2,y,(a[1]+b[1])/2),turnY(-Math.atan2(dz,dx)));
  });
  for(const y of[LOW,TOP]){
    add(y===LOW?'body':'plate',extrude(outline,.03),y===LOW?brown:clear,at(0,y,0),FLAT);
    trace(outline,y,.014);
    for(const h of holes){trace(h,y,.009);if(y===LOW)add('body',extrude(h,.031),gap,at(0,y,0),FLAT)}
  }
  for(const s of[-1,1])for(const[x,z]of[[.42,.90],[.49,0],[.42,-.90]]){
    add('body',cylinder(TOP-LOW,.022),paint(.22,.16,.11,.6),at(s*x,(TOP+LOW)/2,z));
    add('body',cylinder(.02,.03),paint(.34,.34,.35,.8),at(s*x,TOP+.022,z));
  }
}
function wire(p,colour){
  const line=curve(14,(t,u)=>[0,1,2].map(k=>u**3*p[0][k]+3*u*u*t*p[1][k]+3*u*t*t*p[2][k]+t**3*p[3][k])),sides=8;
  const rings=line.map((c,i)=>{
    const d=unit(sub(line[min(14,i+1)],line[max(0,i-1)])),x=unit(cross(d,abs(d[1])<.9?[0,1,0]:[1,0,0])),y=cross(d,x);
    return Array.from({length:sides+1},(_,k)=>{const a=k/sides*2*PI,n=x.map((v,j)=>v*cos(a)+y[j]*sin(a));return[c.map((v,j)=>v+n[j]*.011),n]});
  });
  const out=[];
  for(let i=0;i<14;i++)for(let k=0;k<sides;k++){const a=rings[i][k],b=rings[i][k+1],c=rings[i+1][k+1],d=rings[i+1][k];out.push(a,b,c,a,c,d)}
  add('body',out,colour);
}
function electronics(){
  const f=LOW+.015,chip=paint(.10,.11,.12),white=paint(.92,.92,.90),b=(w,h,d,x,y,z,c)=>add('body',box(w,h,d),c,at(x,y,z));
  b(.42,.03,.80,0,f+.05,.02,paint(.05,.36,.50));
  for(const x of[-.18,.18])b(.05,.08,.72,x,f+.10,.02,chip);
  b(.40,.03,.54,0,f+.15,.10,paint(.08,.42,.62));
  for(const z of[.02,.22])b(.10,.04,.17,.02,f+.185,z,chip);
  for(const x of[-.16,.16])b(.06,.07,.28,x,f+.20,.10,paint(.12,.35,.85));
  b(.15,.12,.18,.10,f+.11,-.42,paint(.6,.6,.62,.8));
  b(.64,.07,.10,0,f+.035,.66,white);
  b(.10,.07,.56,-.27,f+.035,-.60,white);
  b(.36,.16,.42,.08,f+.08,-.72,chip);
  add('body',sphere(.018,8),paint(.3,1,.35,-1),at(.19,f+.19,.42));
  const red=paint(.80,.10,.10),cream=paint(.93,.90,.84);
  wire([[.04,1.07,-.13],[.08,1.12,-.34],[.25,.98,-.52],[.24,.52,-.55]],paint(.95,.42,.12));
  wire([[-.04,1.11,-.13],[-.06,1.17,-.34],[-.25,1.02,-.52],[-.24,.52,-.55]],cream);
  wire([[-.07,1.08,-.13],[-.10,1.12,-.30],[-.26,.96,-.46],[-.24,.52,-.51]],cream);
  wire([[.14,.50,-.10],[.28,.53,-.32],[.24,.50,-.52],[.16,.44,-.60]],red);
  wire([[.30,.34,.30],[.30,.42,.40],[.26,.48,.34],[.18,.48,.22]],red);
}
function wheel(){
  const rubber=paint(.085,.09,.10,.25),yellow=paint(1,.70,.08,.3),face=turnY(PI/2),upright=turnX(PI/2);
  // Two rows of tread blocks, half a block apart.
  for(const row of[0,1]){
    const outer=[],inner=[];
    for(let i=0;i<22;i++)for(const[part,r]of[[0,.283],[.12,.305],[.68,.305],[.80,.283]]){
      const a=(i+part+row/2)/22*2*PI;outer.push([cos(a)*r,sin(a)*r]);inner.push([cos(a)*.215,sin(a)*.215]);
    }
    add('wheel',ring(outer,inner,.12),rubber,face,at(0,0,row?.06:-.06));
  }
  add('wheel',ring(round(40,.215),round(40,.18),.25),yellow,face);
  for(let i=0;i<5;i++){
    const a=i*2*PI/5,spoke=[[-.045,0],[-.026,.19],[.026,.19],[.045,0]].map(([x,y])=>[x*cos(a)-y*sin(a),x*sin(a)+y*cos(a)]);
    add('wheel',extrude(spoke,.215),yellow,face);
  }
  add('wheel',cylinder(.12,.20),paint(.05,.05,.055,.1),face,upright);
  add('wheel',cylinder(.24,.055),yellow,face,upright);
  for(const x of[-.30,.30])for(const z of[-.4515,.4515])add('body',box(.14,.14,.44),yellow,at(x,.18,z));
}
function camera(){
  const base=TOP+.015,z=-.05,blue=paint(.07,.22,.62,.5),board=paint(.10,.11,.12,.35);
  add('body',box(.15,.22,.28),blue,at(0,base+.11,z-.01));
  add('body',box(.21,.02,.16),blue,at(0,base+.16,z));
  for(const s of[-1,1]){
    add('body',box(.004,.13,.20),paint(.09,.08,.07),at(s*.076,base+.09,z-.01));
    add('body',box(.005,.045,.16),paint(.80,.66,.38),at(s*.077,base+.085,z-.01));
  }
  const arm=[...curve(12,(t,u)=>[-.27*u*u+.27*t*t,.11*u*u+.06*u*t+.11*t*t]),...curve(12,(t,u)=>[.25*u*u-.25*t*t,-.4*u*t])];
  add('head',extrude(arm,.045),paint(.95,.94,.90),at(0,.022,0),FLAT);
  const b=(w,h,d,x,y,z,c)=>add('head',box(w,h,d),c,at(x,y,z));
  b(.09,.12,.08,0,.10,-.05,paint(.75,.08,.12));
  b(.30,.44,.025,0,.27,0,board);
  b(.17,.13,.02,0,.14,.02,paint(.5,.51,.53,.8));
  b(.12,.12,.05,0,.38,.03,board);
  for(const s of[-1,1])b(.035,.38,.07,s*.125,.28,-.045,board);
  add('head',cylinder(.08,.058),paint(.05,.05,.06,.7),at(0,.38,.08),turnX(PI/2));
  add('head',sphere(.044),paint(.10,.20,.45,1),at(0,.38,.098));
}
// The driver is modelled like clay: rounded parts that melt into each other, turned into a smooth surface.
function capybara(){
  const ball=(x,y,z,c,r)=>{
    const a=(x-c[0])/r[0],b=(y-c[1])/r[1],d=(z-c[2])/r[2],p=hypot(a,b,d),q=hypot(a/r[0],b/r[1],d/r[2]);
    return q?p*(p-1)/q:-min(...r);
  };
  const limb=(x,y,z,a,b,r)=>{
    const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2],px=x-a[0],py=y-a[1],pz=z-a[2];
    const t=max(0,min(1,(px*dx+py*dy+pz*dz)/(dx*dx+dy*dy+dz*dz)));
    return hypot(px-dx*t,py-dy*t,pz-dz*t)-r;
  };
  const block=(x,y,z,c,h,r)=>{
    const a=abs(x-c[0])-h[0],b=abs(y-c[1])-h[1],d=abs(z-c[2])-h[2];
    return hypot(max(a,0),max(b,0),max(d,0))+min(max(a,b,d),0)-r;
  };
  const melt=(a,b,s)=>{const h=max(s-abs(a-b),0)/s;return min(a,b)-h*h*s/4};
  function distance(x,y,z){
    x=abs(x);
    let d=ball(x,y,z,[0,.20,-.03],[.160,.215,.150]);                             // belly
    d=melt(d,ball(x,y,z,[0,.09,-.04],[.185,.105,.165]),.06);                     // hips
    d=melt(d,ball(x,y,z,[0,.37,-.01],[.122,.150,.120]),.08);                     // chest and neck
    d=melt(d,block(x,y,z,[0,.522,.030],[.044,.030,.070],.052),.06);              // head
    d=melt(d,block(x,y,z,[0,.498,.160],[.032,.034,.052],.040),.05);              // muzzle
    d=melt(d,limb(x,y,z,[.10,.07,0],[.205,.060,.12],.062),.04);                  // thighs
    d=melt(d,limb(x,y,z,[.205,.050,.13],[.035,.042,.215],.040),.02);             // crossed shins
    d=melt(d,limb(x,y,z,[.125,.335,0],[.205,.215,.05],.037),.03);                // arms
    d=melt(d,limb(x,y,z,[.205,.215,.05],[.200,.130,.165],.030),.015);
    d=melt(d,ball(x,y,z,[.200,.130,.180],[.034,.024,.036]),.012);                // paws
    return max(d,-y);                                                            // sits flat
  }
  const slope=(x,y,z,e=.002)=>unit([distance(x+e,y,z)-distance(x-e,y,z),distance(x,y+e,z)-distance(x,y-e,z),distance(x,y,z+e)-distance(x,y,z-e)]);
  const cell=.0155,low=[-.2945,-.022,-.235],count=[38,45,34],sx=39,sy=46;
  const index=(x,y,z)=>x+sx*(y+sy*z),place=(x,y,z)=>[low[0]+cell*x,low[1]+cell*y,low[2]+cell*z];
  const field=new Float32Array(sx*sy*35),points=[];
  for(let z=0;z<35;z++)for(let y=0;y<sy;y++)for(let x=0;x<=19;x++)
    field[index(x,y,z)]=field[index(38-x,y,z)]=distance(...place(x,y,z));  // the other half is a mirror image
  // One point in each cell the surface passes through.
  const corners=Array.from({length:8},(_,i)=>[i&1,i>>1&1,i>>2&1]);
  const edges=[[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]];
  for(let z=0;z<count[2];z++)for(let y=0;y<count[1];y++)for(let x=0;x<count[0];x++){
    if(abs(field[index(x,y,z)])>=cell*4)continue;
    const v=corners.map(c=>field[index(x+c[0],y+c[1],z+c[2])]),sum=[0,0,0];
    let hits=0;
    for(const[a,b]of edges)if(v[a]<0!==v[b]<0){
      const from=corners[a],to=corners[b],t=v[a]/(v[a]-v[b]);
      for(let k=0;k<3;k++)sum[k]+=from[k]+(to[k]-from[k])*t;
      hits++;
    }
    if(!hits)continue;
    const p=place(x+sum[0]/hits,y+sum[1]/hits,z+sum[2]/hits),n=slope(...p),d=distance(...p);
    points[index(x,y,z)]=[p.map((q,k)=>q-n[k]*d),n];
  }
  // Join the four cells around each grid edge the surface crosses.
  const skin=[];
  for(let z=1;z<count[2];z++)for(let y=1;y<count[1];y++)for(let x=1;x<count[0];x++){
    const inside=field[index(x,y,z)]<0;
    for(const[next,...cells]of[
      [index(x+1,y,z),index(x,y-1,z-1),index(x,y,z-1),index(x,y,z),index(x,y-1,z)],
      [index(x,y+1,z),index(x-1,y,z-1),index(x-1,y,z),index(x,y,z),index(x,y,z-1)],
      [index(x,y,z+1),index(x-1,y-1,z),index(x,y-1,z),index(x,y,z),index(x-1,y,z)]]){
      if(field[next]<0===inside)continue;
      const q=cells.map(c=>points[c]);
      if(q.every(Boolean))skin.push(q[0],q[1],q[2],q[0],q[2],q[3]);
    }
  }
  const fur=paint(.70,.47,.32,.35),dark=paint(.10,.06,.05,.8);
  add('figure',skin,fur);
  for(const s of[-1,1]){
    add('open',sphere(.0155),dark,at(s*.086,.563,.085));
    add('open',sphere(.005,6),paint(1,1,1,-1),at(s*.097,.571,.094));
    add('shut',box(.010,.009,.042),dark,at(s*.095,.558,.082));
    add('figure',sphere(.024),fur,at(s*.066,.606,-.040),size(.95,1.15,.6));
    add('figure',sphere(.010),dark,at(s*.028,.538,.247),size(.8,1.2,.6));
  }
}
add('table',cylinder(.12,1.35,96),paint(.22,.27,.32,.08),at(0,-.06,0));
decks();electronics();wheel();camera();capybara();

// Drawing. The sun's view is drawn first, and tells the main view what is in shadow.
function program(vertex,fragment){
  const p=gl.createProgram();
  for(const[type,code]of[[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]){
    const s=gl.createShader(type);gl.shaderSource(s,'#version 300 es\nprecision highp float;precision highp sampler2D;\n'+code);gl.compileShader(s);gl.attachShader(p,s);
  }
  ['p','n','c'].forEach((name,i)=>gl.bindAttribLocation(p,i,name));
  gl.linkProgram(p);
  if(!gl.getProgramParameter(p,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(p)||'shader');
  return new Proxy({p},{get:(t,k)=>k in t?t[k]:t[k]=gl.getUniformLocation(p,k)});
}
const SUN=unit([-2.5,4,3]),EYE=[0,2.1,5.6];
let shade,paintbox,shadow,frame,ready=false;
const SHADOW=1024,meshes={};
function load(){
  shade=program('in vec3 p;uniform mat4 at,sun;void main(){gl_Position=sun*at*vec4(p,1);}','void main(){}');
  paintbox=program(`in vec3 p,n;in vec4 c;uniform mat4 at,sun,view;out vec3 w,m,l;out vec4 k;
void main(){vec4 q=at*vec4(p,1);w=q.xyz;m=mat3(at)*n;k=c;l=(sun*(q+vec4(normalize(m)*.014,0))).xyz*.5+.5;gl_Position=view*q;}`,
`in vec3 w,m,l;in vec4 k;uniform sampler2D dark;uniform vec3 toSun,eye;uniform float power,solid;out vec4 o;
void main(){
  vec3 v=normalize(eye-w),n=normalize(m);
  if(dot(n,v)<0.){if(solid<.5)discard;n=-n;}
  float lit=0.,edge=1./${SHADOW}.;
  float face=dot(n,toSun),bias=.0012+.004*(1.-clamp(face,0.,1.));
  // Compared by hand, because Safari can get the built-in shadow lookup wrong.
  for(int x=0;x<5;x++)for(int y=0;y<5;y++)lit+=step(l.z-bias,texture(dark,l.xy+(vec2(x,y)-2.)*edge*.8).r);
  lit*=smoothstep(0.,.12,face)*max(face,0.)/25.;
  float sky=mix(.42,.80,n.y*.5+.5)*(.92+.08*power),sun=mix(.42,1.3,power);
  vec3 h=normalize(v+toSun);
  float gloss=max(k.a,0.),shine=pow(max(dot(n,h),0.),mix(12.,90.,gloss))*gloss*(.35+.65*power)*step(.001,lit);
  float rim=pow(1.-max(dot(n,v),0.),4.)*.10*gloss;
  vec3 c=k.a<0.?k.rgb:k.rgb*(sky+sun*lit)+.02*sky+shine*.55+rim;
  o=vec4(pow(min(c,1.),vec3(1./2.2))*solid,solid);
}`);
  for(const name in parts){
    const vao=gl.createVertexArray(),data=new Float32Array(parts[name]);
    gl.bindVertexArray(vao);gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer());gl.bufferData(gl.ARRAY_BUFFER,data,gl.STATIC_DRAW);
    [[3,0],[3,12],[4,24]].forEach(([n,o],i)=>{gl.enableVertexAttribArray(i);gl.vertexAttribPointer(i,n,gl.FLOAT,false,40,o)});
    meshes[name]={vao,count:data.length/10};
  }
  shadow=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,shadow);
  gl.texStorage2D(gl.TEXTURE_2D,1,gl.DEPTH_COMPONENT24,SHADOW,SHADOW);
  for(const[k,v]of[[gl.TEXTURE_MIN_FILTER,gl.NEAREST],[gl.TEXTURE_MAG_FILTER,gl.NEAREST],[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE]])gl.texParameteri(gl.TEXTURE_2D,k,v);
  frame=gl.createFramebuffer();gl.bindFramebuffer(gl.FRAMEBUFFER,frame);
  gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,shadow,0);gl.drawBuffers([gl.NONE]);gl.readBuffer(gl.NONE);
  gl.enable(gl.DEPTH_TEST);gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
  ready=true;
}
load();
// iOS can take the graphics away from a page in the background.
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();ready=false});
canvas.addEventListener('webglcontextrestored',()=>{load();rover.run()});

const sunView=mul([1/1.9,0,0,0, 0,1/1.9,0,0, 0,0,-2/8,0, 0,0,-1.25,1],look(SUN.map(v=>v*5),[0,0,0]));
const camView=look(EYE,[0,.48,0]);
let clock=0,power=0,spin=0,rolled=0,yaw=.68,last=0,going=false;
function step(s){
  const calm=still.matches,wasLit=power>.5;
  clock+=s;
  power+=((rover.awake?1:0)-power)*min(1,s*5);
  const lit=power>.5;
  if(lit!==wasLit)spin=lit&&!calm?14:0;
  // The wheels rev once on connecting, then roll to a stop.
  spin*=exp(-s*1.6);rolled+=spin*s;
  const bounce=calm?0:abs(sin(clock*22))*spin*.0025,hop=calm?0:abs(sin(clock*11))*spin*.005,air=calm?0:sin(clock*1.7);
  const body=all(at(0,bounce,0),turnY(yaw),size(1.12));
  const head=all(body,at(0,TOP+.235,-.05),turnY(calm?0:sin(clock*.9)*.8*(1-power)));
  const figure=all(body,at(0,TOP+.018+hop,.46),size(.75),size(1+air*.008,1+air*.012,1+air*.012));
  const wheels=[-1,1].flatMap(x=>[-.525,.525].map(z=>['wheel',all(body,at(x*.52,.305,z),turnX(rolled),turnY(x<0?PI:0))]));
  return{solid:[['table',size(1)],['body',body],['head',head],...wheels,['figure',figure],[lit?'open':'shut',figure]],body};
}
function draw(use,list){for(const[name,m]of list){gl.uniformMatrix4fv(use.at,false,m);gl.bindVertexArray(meshes[name].vao);gl.drawArrays(gl.TRIANGLES,0,meshes[name].count)}}
function render(now){
  if(!rover.shown||!ready){going=false;return}
  requestAnimationFrame(render);
  const {solid,body}=step(min(.05,(now-last)/1000));last=now;
  const dpr=min(devicePixelRatio,3),w=Math.round(canvas.clientWidth*dpr),h=Math.round(canvas.clientHeight*dpr);
  if(!w||!h)return;
  if(canvas.width!==w||canvas.height!==h){canvas.width=w;canvas.height=h}

  gl.bindFramebuffer(gl.FRAMEBUFFER,frame);gl.viewport(0,0,SHADOW,SHADOW);gl.depthMask(true);gl.disable(gl.BLEND);gl.clear(gl.DEPTH_BUFFER_BIT);
  gl.useProgram(shade.p);gl.uniformMatrix4fv(shade.sun,false,sunView);draw(shade,solid);

  gl.bindFramebuffer(gl.FRAMEBUFFER,null);gl.viewport(0,0,w,h);gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
  // The turntable always fits the width.
  const f=1/Math.tan(14*PI/180),near=1,far=12,u=paintbox;
  gl.useProgram(u.p);
  gl.uniformMatrix4fv(u.view,false,mul([f,0,0,0, 0,f*w/h,0,0, 0,0,(far+near)/(near-far),-1, 0,0,2*far*near/(near-far),0],camView));
  gl.uniformMatrix4fv(u.sun,false,sunView);
  gl.uniform3fv(u.toSun,SUN);gl.uniform3fv(u.eye,EYE);gl.uniform1f(u.power,power);gl.uniform1f(u.solid,1);
  draw(u,solid);draw(u,[['edge',body]]);
  gl.enable(gl.BLEND);gl.depthMask(false);
  gl.uniform1f(u.solid,.32);draw(u,[['plate',body]]);
  gl.depthMask(true);
}
rover.run=()=>{if(!going&&ready){going=true;last=performance.now();requestAnimationFrame(render)}};
rover.run();

let finger=null,from=0,start=0;
canvas.addEventListener('pointerdown',e=>{if(finger!==null)return;finger=e.pointerId;from=e.clientX;start=yaw;canvas.setPointerCapture(finger)});
canvas.addEventListener('pointermove',e=>{if(e.pointerId===finger)yaw=start+(e.clientX-from)*.01});
for(const n of['pointerup','pointercancel','lostpointercapture'])canvas.addEventListener(n,e=>{if(e.pointerId===finger)finger=null});
})();
