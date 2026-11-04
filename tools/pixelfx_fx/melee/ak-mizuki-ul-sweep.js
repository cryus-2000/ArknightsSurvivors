// Mizuki umbrella wake: one offset crescent opens into torn blue-violet ribbons.
// Crescent shading adapted from Sprite Fusion slash, MIT, Copyright (c) 2026 Hugo Duprez.
import { Rng, fit, clamp, smooth, noise, TAU } from "../../core/index.js";
export const meta = {name:"Mizuki umbrella wake",desc:"An off-centre cyan blade sheds violet ink droplets; the dark middle stays open.",tags:["melee","water","slash"],size:[240,240],origin:[120,120],duration:0.8,loop:false,fps:20,bg:"dark",options:{palette:["#090c29","#172650","#303b85","#565bc1","#698ee4","#8ecde9","#d5f4ff","#ffffff"],seed:3,heavy:0,full:0,quick:0}};
export function create(o) {
 const C=fit(o.palette,8), rng=new Rng(o.seed), full=+o.full>0, heavy=+o.heavy>0;
 const core=o.layer!=="deco", deco=o.layer!=="core";
 const span=full?TAU:2.65, start=-span*0.5, end=0.72, decoEnd=+o.quick?0.36:end;
 const drops=Array.from({length:heavy?52:36},()=>({a:rng.range(start,start+span),r:rng.range(68,84),v:rng.range(12,48),s:rng.range(1,2.6),life:rng.range(.35,end),bend:rng.range(-.6,.6)}));
 let t=0;
 return {update(dt){t+=dt;},draw(p){
  if(t>=end)return;
  const fade=1-smooth(end-.2,end,t), tail=smooth(.1,end-.12,t), hot=t<.045?7:t<.095?6:4;
  p.shade(-91,-91,91,91,(x,y,out)=>{
   const a=Math.atan2(y,x), rr=Math.hypot(x,y);let u=(a-start+TAU)%TAU;
   if(u>span)return;
   const v=u/span, edge=80+noise(a*7,o.seed)*3+noise(a*19,o.seed+8)*1.5;
   const width=(heavy?32:24)*Math.pow(Math.sin(Math.PI*clamp(v*.93+.035)),.65)*(1-tail);
   const q=(edge-rr)/Math.max(.1,width);
   if(q<0||q>1||v<tail*.72)return;
   const coreWidth=full?.32:.65;
   if(core&&!deco&&q>coreWidth)return; if(deco&&!core&&(q<=coreWidth||t>=decoEnd))return;
   out.c=C[Math.min(hot,Math.max(1,Math.round(hot-q*3.4)))];out.a=fade;
  });
  if(deco&&t<decoEnd)for(const d of drops){if(t>d.life)continue;const a=d.a+d.bend*t,r=d.r+d.v*t,al=(1-smooth(d.life-.16,d.life,t))*fade;
   p.beam(Math.cos(a)*r,Math.sin(a)*r,Math.cos(a-.08)*(r-4),Math.sin(a-.04)*(r-4),d.s,C[Math.min(hot,5)],al);
  }
  const a=start+span*.72;
  if(deco&&t<decoEnd)p.glow(Math.cos(a)*76,Math.sin(a)*76,44,C[4],.45*(1-smooth(0,.25,t)));
 }};
}
