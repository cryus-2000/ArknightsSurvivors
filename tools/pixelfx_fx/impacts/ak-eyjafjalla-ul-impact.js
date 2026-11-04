import {Rng,fit,noise,clamp,smooth,ease,TAU} from '../../core/index.js';
import {OP} from '../house.js';
export const meta={name:'Eyjafjalla molten impact',desc:'A compact white-hot rupture splits into uneven orange lobes, dark clinker and rising embers.',tags:['fire','impact'],size:[160,160],origin:[80,100],duration:0.75,fps:20,loop:false,bg:'dark',options:{palette:OP.eyjafjalla,seed:3,quick:0,heavy:0}};
export function draw(p,t,o){
 const C=fit(o.palette,7),rng=new Rng(o.seed),deco=o.layer==='deco',end=deco&&o.quick?0.38:0.72;
 if(t>=end)return;
 const a=1-smooth(end*.5,end,t),k=ease.outExpo(clamp((t+.025)/.16));
 const hot=Math.floor((t+1e-6)*20)<1?6:Math.floor((t+1e-6)*20)<2?5:3;
 if(!deco)for(let i=0;i<7;i++){
  const ang=rng.range(-Math.PI,0),r=rng.range(8,30)*k,w=rng.range(10,20)*(o.heavy?1.25:1)*(1-t/end*.65),x=Math.cos(ang)*r,y=Math.sin(ang)*r*.8-t*(24+i*4);
  p.shade(x-w-3,y-w*1.3-3,x+w+3,y+w+3,(xx,yy,out)=>{
   const dx=(xx-x)/w,dy=(yy-y)/(w*1.2),q=Math.hypot(dx,dy),edge=1+noise(xx*.22,yy*.18+o.seed)*.3;
   if(q>edge)return;
   out.c=C[Math.max(0,Math.min(hot,Math.floor(hot-(q*.8+dy*.2)*3)))];out.a=a*(1-smooth(.18,end,t)); if(t>.1 && noise(xx*.18+t*3,yy*.15+o.seed)<t*.35-.5)out.a=0;
  });
 }
 if(deco)p.glow(0,-12,34*k,C[Math.min(hot,5)],.45*a*(1-t/end));
 if(deco)for(let i=0;i<27;i++){
  const ang=rng.range(-Math.PI,0),speed=rng.range(35,110),life=rng.range(.28,end),age=t;
  if(age>life)continue;
  const x=Math.cos(ang)*speed*age,y=Math.sin(ang)*speed*age+90*age*age;
  const c=C[t<.05?6:t<.1?5:Math.max(1,3-Math.floor(t*3))];
  p.rect(x,y,rng.int(2,4),rng.int(2,4),c,1-smooth(life*.7,life,t));
 }
}


