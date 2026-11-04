// One asymmetric jellyfish detonation: a compressed crown tears into three unequal veils.
import { Rng, fit, smooth, noise, clamp, ease, TAU } from "../../core/index.js";
export const meta={name:"Mizuki abyss bloom",desc:"A compressed white core tears into blue-violet membranes and ballistic ink droplets.",tags:["water","jellyfish","burst"],size:[420,300],origin:[210,165],duration:1.4,loop:false,fps:20,bg:"dark",options:{palette:["#090c29","#172650","#303b85","#565bc1","#698ee4","#8ecde9","#d5f4ff","#ffffff"],seed:9,quick:0}};
export function create(o){
 const C=fit(o.palette,8),rng=new Rng(o.seed),end=1.3,core=o.layer!=="deco",deco=o.layer!=="core",decoEnd=+o.quick?.65:end;let t=0;
 const veils=[{a:-2.8,span:1.9,r:78,w:25},{a:-.7,span:1.2,r:96,w:18},{a:1.1,span:.8,r:66,w:15}].map(v=>({...v,a:v.a+rng.range(-.25,.25),r:v.r*rng.range(.9,1.1),tw:rng.range(-.5,.5)}));
 const drops=Array.from({length:64},()=>({a:rng.range(0,TAU),v:rng.range(40,155),s:rng.range(1,3),life:rng.range(.45,end),g:rng.range(20,75)}));
 return{update(dt){t+=dt;},draw(p){
  if(t>=end)return;
  const fade=1-smooth(end-.35,end,t),hot=t<.045?7:t<.095?6:4,burst=ease.outExpo(clamp(t/.23)),strip=1-smooth(.12,.65,t);
  for(const v of veils){
   const radius=8+v.r*burst, a0=v.a+v.tw*t;
   if(strip>.01)p.shade(-120,-110,120,80,(x,y,out)=>{
    const sy=(y+12)/.65,r=Math.hypot(x,sy),a=Math.atan2(sy,x),u=(a-a0+TAU)%TAU;
    if(u>v.span)return;
    const q=u/v.span,edge=radius+noise(a*8,o.seed)*7+noise(a*23,o.seed+4)*3;
    const width=v.w*Math.pow(Math.sin(q*Math.PI),.65)*strip;
    const d=(edge-r)/Math.max(.1,width);
    if(d<0||d>1)return;
    if(core&&!deco&&d>.28)return;if(deco&&!core&&(d<=.28||t>=decoEnd))return;
    out.c=C[Math.min(hot,Math.max(1,Math.round(hot-d*3.5-q)))];out.a=fade;
   });
  }
  if(deco&&t<decoEnd)for(const d of drops){if(t>d.life)continue;const r=8+d.v*t,al=1-smooth(d.life-.23,d.life,t),x=Math.cos(d.a)*r,y=Math.sin(d.a)*r*.55-12-35*t+d.g*t*t;
   p.beam(x,y,x-Math.cos(d.a)*6*(1-t/end),y-Math.sin(d.a)*3,d.s,C[Math.min(hot,5)],al*fade);
  }
  if(core&&t<.1)p.disc(0,-12,17*(1-t/.1)+4,C[hot],.9);
  if(deco&&t<decoEnd)p.glow(0,-12,70,C[4],.55*(1-smooth(0,.3,t)));
 }};
}
