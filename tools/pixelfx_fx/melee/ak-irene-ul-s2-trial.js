// Original trial: polar-normalised authored mask, a cooling blade and irregular shed sparks.
import {Rng,noise,smooth,clamp,fit} from '../../core/index.js';
import {OP,refMask} from '../house.js';
export const meta={name:'Irene shattertide E2 trial',desc:'A slender rose-white crescent cuts forward, cools and sheds sparse irregular glints.',tags:['melee','slash','skill'],size:[192,192],origin:[24,96],duration:.72,fps:20,loop:false,bg:'dark',options:{palette:OP.irene,seed:3,quick:0,range_k:1,world_per_pixel:4}};
export function create(o){
 const C=fit(o.palette,7),mask=refMask(o),Rng0=new Rng(o.seed);
 if(!mask||!o.radius_world||!o.span)throw new Error('Irene S2 requires authored ref and resolved judge');
 const r=Math.round(o.radius_world*o.range_k/o.world_per_pixel),half=o.span/2;
 const profile=Array(721).fill(0);let amin=Infinity,amax=-Infinity;
 for(let y=0;y<o.ref.h;y++)for(let x=0;x<o.ref.w;x++)if(o.ref.rows[y][x]==='#'){
  const dx=x-o.ref.ox,dy=y-o.ref.oy,a=Math.atan2(dy,dx),q=Math.hypot(dx,dy);
  amin=Math.min(amin,a);amax=Math.max(amax,a);const i=Math.max(0,Math.min(720,Math.round((a+Math.PI)/Math.PI/2*720)));profile[i]=Math.max(profile[i],q);
 }
 const at=(x,y)=>{const q=Math.hypot(x,y),a=Math.atan2(y,x);if(q>r||a< -half||a>half)return false;
  const sa=a<0?a/half*(-amin):a/half*amax,idx=Math.max(0,Math.min(720,Math.round((sa+Math.PI)/Math.PI/2*720)));
  let outer=0;for(let d=-3;d<=3;d++)outer=Math.max(outer,profile[Math.max(0,Math.min(720,idx+d))]);
  return outer>0&&mask.inside(Math.cos(sa)*q/r*outer,Math.sin(sa)*q/r*outer);
 };
 const sparks=Array.from({length:19},()=>({a:Rng0.range(-half,half),v:Rng0.range(8,28),life:Rng0.range(.25,.68),s:Rng0.range(1,2),start:Rng0.range(.68,.96)}));
 let t=0;return{update(dt){t+=dt;},draw(p){
  const deco=o.layer==='deco',end=deco&&o.quick?.36:.7;
  if(t>=end)return;
  const hot=t<.05?6:t<.1?5:3;
  if(!deco){p.shade(0,-r,r,r,(x,y,out)=>{
   if(!at(x,y))return;const a=Math.atan2(y,x),q=Math.hypot(x,y)/r;
   if(t>.12&&a/half<(t-.12)*1.6-1)return;
   if(t>.22&&noise(x*.17+o.seed*3,y*.17)< -1+2*clamp((t-.22)/.34))return;
   const edge=at(x-1,y)&&at(x+1,y)&&at(x,y-1)&&at(x,y+1)?0:1;
   out.c=C[Math.max(1,hot-(edge?0:1)-(q<.8?1:0))];out.a=1;
  });return;}
  const df=1-smooth(end*.55,end,t);
  for(const s of sparks){const life=o.quick?s.life*.5:s.life;if(t>life)continue;
   const q=r*s.start+s.v*t,x=Math.cos(s.a)*q,y=Math.sin(s.a)*q-8*t;
   p.beam(x,y,x-Math.cos(s.a)*3,y-Math.sin(s.a)*2,s.s,C[Math.min(hot,4)],df*(1-smooth(life*.6,life,t)));
  }
  p.glow(r*.78,-r*.12,r*.48,C[3],.36*(1-smooth(0,.28,t)));
 }};
}
