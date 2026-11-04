// A hooked translucent tentacle unfurls; no repeated radial stamps or circular collar.
import { Rng, fit, smooth, noise, clamp, ease } from "../../core/index.js";
export const meta={name:"Mizuki hooked tendril",desc:"A blue-violet tentacle lashes up, curls at its tip and dissolves into ink.",tags:["water","tentacle","impact"],size:[112,176],origin:[56,145],duration:.8,loop:false,fps:20,bg:"dark",options:{palette:["#090c29","#172650","#303b85","#565bc1","#698ee4","#8ecde9","#d5f4ff","#ffffff"],seed:5,quick:0}};
export function create(o){const C=fit(o.palette,8),rng=new Rng(o.seed),bend=rng.range(-1,1),end=.72,core=o.layer!=="deco",deco=o.layer!=="core",decoEnd=+o.quick?.36:end;let t=0;
 const drops=Array.from({length:18},()=>({x:rng.range(-23,23),y:rng.range(-115,-8),v:rng.range(-12,12),s:rng.range(1,2)}));
 return{update(dt){t+=dt;},draw(p){if(t>=end)return;const fade=1-smooth(end-.2,end,t),growth=(.22+.78*ease.outExpo(clamp(t/.12)))*(1-smooth(.25,end-.06,t)),hot=t<.045?7:t<.095?6:4;
  if(core)for(let j=0;j<90;j++){const u=j/89, curl=smooth(.08,.28,t), recoil=smooth(.25,end-.06,t), y=(-u*150+(30+50*curl)*Math.pow(u,8))*growth, x=(50+45*curl)*Math.pow(u,2)-(45+90*curl)*Math.pow(u,5)+bend*10*u+recoil*22*u, w=(23*(1-u)+2)*(1+noise(u*9,o.seed)*.12)*(1-recoil*.5);
   p.beam(x,y,x+1,y-1,w,C[t<.045?7:1],fade);p.beam(x-w*.15,y,x-w*.15+1,y-1,w*.82,C[t<.045?7:3],fade);p.beam(x-w*.3,y,x-w*.3+1,y-1,w*.46,C[Math.min(hot,5)],fade);
   if(u>.55||j%11<3)p.beam(x-w*.48,y,x-w*.48+1,y-1,Math.max(1,w*.15),C[hot],fade);
  }
  if(deco&&t<decoEnd)for(const d of drops){p.disc(d.x+d.v*t,d.y*growth-12*t,d.s,C[Math.min(hot,5)],fade*.8);}
  if(deco&&t<decoEnd)p.glow(0,-55*growth,38,C[4],.4*(1-smooth(0,.25,t)));
 }};}
