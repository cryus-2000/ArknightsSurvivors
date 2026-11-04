import {fit,noise,TAU} from '../../core/index.js';
import {OP} from '../house.js';
export const meta={name:'Eyjafjalla molten projectile',desc:'Black clinker shell with orange fissures and a ragged backward flame.',tags:['fire','projectile'],size:[88,48],origin:[54,24],duration:.4,fps:20,loop:true,bg:'dark',options:{palette:OP.eyjafjalla,seed:3}};
export function draw(p,t,o){const C=fit(o.palette,7),phase=t/.4*TAU,deco=o.layer==='deco';
 if(!deco||!o.quick||t<.2)p.shade(-46,-16,15,16,(x,y,out)=>{if(deco ? x>=-8 : x< -8)return;const tail=Math.max(0,-x),w=x<0?Math.max(0,11-tail*.23):10;
 const jag=noise(x*.24+Math.cos(phase),o.seed+Math.sin(phase))*2;
 if(Math.abs(y)>w+jag||x>10+noise(y*.3,o.seed)*2)return;
 if(x>-8){const q=Math.hypot(x/12,y/11);if(q>1)return;const crack=noise(x*.32,y*.32+o.seed);out.c=C[crack>.25?4:crack>-.1?2:0];}
 else{const d=Math.abs(y)/(w+1);out.c=C[Math.max(0,Math.floor(4-d*3-tail*.04))];}out.a=1;});
 if(deco&&(!o.quick||t<.2))p.glow(-8,0,18,C[3],.22);
}
