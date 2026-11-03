// Original ground-impact trial: authored broken edge, branching fractures and loose rock debris.
import {Rng,noise,smooth,clamp,fit} from '../../core/index.js';
import {OP,refMask} from '../house.js';
export const meta={name:'Siege aerial hammer E2 trial',desc:'A broken ochre impact edge and thin ground forks snap into view, throwing irregular stones and cooling dust.',tags:['ground','impact','skill'],size:[176,112],origin:[88,68],duration:.72,fps:20,loop:false,bg:'ground',options:{palette:OP.siege,seed:3,quick:0,range_k:1,world_per_pixel:4}};
export function create(o){
 const C=fit(o.palette,7),rng=new Rng(o.seed);
 if(!o.ref||!o.radius_world)throw new Error('Siege S2 requires authored ref and resolved judge');
 const r=Math.round(o.radius_world*o.range_k/o.world_per_pixel),scale=r/o.radius_world,mask=refMask(o,scale);
 const at=(x,y)=>mask.inside(x,y)||mask.inside(x+.3,y+.3)||mask.inside(x-.3,y-.3);
 const stones=Array.from({length:17},()=>({a:rng.range(-Math.PI,Math.PI),v:rng.range(10,43),g:rng.range(30,65),life:rng.range(.3,.68),s:rng.range(1,3),start:rng.range(.15,.85)}));
 let t=0;return{update(dt){t+=dt;},draw(p){
  const deco=o.layer==='deco',end=deco&&o.quick?.36:.7;
  if(t>=end)return;const hot=t<.05?6:t<.1?5:3;
  if(!deco){p.shade(-r-1,-r*.55-2,r+1,r*.55+2,(x,y,out)=>{
   if(!at(x,y))return;
   if(t>.24&&noise(x*.23+o.seed*3,y*.23)< -1+2*clamp((t-.24)/.32))return;
   const q=Math.hypot(x,y/.55)/r;
   out.c=C[Math.max(1,hot-(q<.7?1:0))];out.a=1;
  });return;}
  const fade=1-smooth(end*.5,end,t);
  for(const s of stones){const life=o.quick?s.life*.5:s.life;if(t>life)continue;
   const q=r*s.start+s.v*t,x=Math.cos(s.a)*q,y=Math.sin(s.a)*q*.48-24*t+s.g*t*t;
   p.beam(x,y,x-1,y-2,s.s,C[Math.min(hot,4)],fade*(1-smooth(life*.65,life,t)));
  }
  p.glow(0,-2,r*.85,C[3],.38*(1-smooth(0,.26,t)));
 }};
}
