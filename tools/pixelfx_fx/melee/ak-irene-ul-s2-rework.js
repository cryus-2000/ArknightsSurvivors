// Timed directional cleave, constrained by this game's rose_heavy attack.
// Arc shading technique follows pixelfx sword-slash (MIT, Hugo Duprez).
import {Rng,noise,smooth,clamp,fit,ease} from '../../core/index.js';
import {OP} from '../house.js';
export const meta={name:'Irene forward cleave rework',desc:'A narrow rose-white cutting edge sweeps once through the forward cone and sheds short glints.',tags:['melee','slash'],size:[176,208],origin:[30,104],duration:.44,fps:30,loop:false,bg:'dark',options:{palette:OP.irene,seed:3,layer:'both',range_k:1,radius_world:198.9,span:1.6,quick:0}};
export function create(o){
 const C=fit(o.palette,7),rng=new Rng(o.seed),R=o.radius_world/2*o.range_k,H=o.span/2;
 const sparks=Array.from({length:23},()=>({a:rng.range(-H,H),q:rng.range(.73,.94),v:rng.range(35,80),tangent:rng.range(45,125),life:rng.range(.16,.38),delay:rng.range(.025,.065)}));
 let t=0;
 return{update(dt){t+=dt;},draw(p){
  const core=o.layer!=='deco',deco=o.layer!=='core';
  if(core&&t<.30){
   const u=ease.outExpo(clamp((t+.012)/.075)),head=-H*.25+u*H*1.25,tail=Math.max(-H,head-(1.62-1.25*clamp((t-.10)/.20)));
   p.shade(0,-R,R,R,(x,y)=>{
    if(Math.hypot(Math.abs(x)+.5,Math.abs(y)+.5)>R)return;
    const a=Math.atan2(y,x),q=Math.hypot(x,y),flow=(a-tail)/Math.max(.01,head-tail);
    if(a<tail||a>Math.min(H,head))return;
    const rim=R*(.92+.025*Math.sin(a*2.7+.4)),width=(2+17*Math.pow(Math.sin(clamp(flow)*Math.PI),.7))*(1-.72*smooth(.10,.30,t));
    const depth=rim-q,rough=noise(a*19+o.seed,7)*1.5;
    if(depth<rough||depth>width+rough)return;
    if(t>.15&&noise(a*36,Math.floor(t*23)+o.seed)>.70)return;
    const edge=depth-rough<1.8,shine=flow>.4&&t<.10;
    p.blend(x,y,C[edge?(shine?6:4):(depth<width*.3?5:depth<width*.62?3:1)],1-smooth(.19,.30,t));
   });
   // A delayed, smaller afterimage is part of the same swing, not another hit.
   if(t>.025&&t<.21)p.shade(0,-R*.8,R*.8,R*.8,(x,y)=>{
    const a=Math.atan2(y,x),q=Math.hypot(x,y),end=Math.min(H,head-.18),start=Math.max(-H,end-1.05*(1-smooth(.09,.21,t)));
    if(a<start||a>end)return;const v=(a-start)/Math.max(.01,end-start),w=5*Math.sin(Math.PI*v),d=R*.73-q;
    if(d<0||d>w)return;p.blend(x,y,C[d<1?4:2],.7*(1-smooth(.11,.21,t)));
   });
   for(const [offset,start,span] of [[.74,-.76,.84],[.96,-.35,.55]]){
    const end=Math.min(H,head-.10),beg=Math.max(start,end-span*(1-smooth(.10,.28,t)));
    if(end<=beg)continue;
    const pts=[];for(let a=beg;a<=end;a+=.014){const q=R*offset+noise(a*13+o.seed,23)*1.2;pts.push([Math.cos(a)*q,Math.sin(a)*q]);}
    p.polyline(pts,C[3],1-smooth(.12,.28,t));
   }
  }
  const end=o.quick?.22:.44;
  if(deco&&t<end){
   if(t>.02&&t<.11){const a=-H*.25+clamp(t/.085)*H*1.25,q=R*.91,L=7*Math.sin((t-.02)/.09*Math.PI),x=Math.cos(a)*q,y=Math.sin(a)*q;
    p.beam(x-Math.sin(a)*L,y+Math.cos(a)*L,x+Math.sin(a)*L,y-Math.cos(a)*L,1,C[5]);
    p.line(x-Math.sin(a)*L*.65,y+Math.cos(a)*L*.65,x+Math.sin(a)*L*.65,y-Math.cos(a)*L*.65,C[6]);
   }
   for(const s of sparks){const age=t-s.delay,life=o.quick?s.life*.5:s.life;if(age<0||age>life)continue;
    const q=R*s.q+s.v*age,x=Math.cos(s.a)*q-Math.sin(s.a)*s.tangent*age,y=Math.sin(s.a)*q+Math.cos(s.a)*s.tangent*age+65*age*age;
    const vx=Math.cos(s.a)*s.v-Math.sin(s.a)*s.tangent,vy=Math.sin(s.a)*s.v+Math.cos(s.a)*s.tangent;
    p.line(x,y,x-vx*.025,y-vy*.025,C[age<.07?5:3],1-smooth(life*.55,life,age));
   }
   if(t<.18)for(let i=0;i<7;i++){const a=-H+(i+.3)/7*H*2,q=R*.88;
    p.disc(Math.cos(a)*q,Math.sin(a)*q,12,C[3],d=>.27*(1-d)**2*(1-t/.18));
   }
  }
 }};
}
