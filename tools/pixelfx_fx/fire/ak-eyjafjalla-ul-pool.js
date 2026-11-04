// Loop/ember recipe from pixelfx fire/_lib (MIT, Hugo Duprez, 2026).
import {Rng,fit,noise} from '../../core/index.js';
import {noiseFor,looped,ember} from './_lib.js';
import {OP} from '../house.js';
export const meta={name:'Eyjafjalla molten fissures',desc:'An open bed of clinker with narrow branching molten seams and sparse rising embers.',tags:['fire','ground','loop'],size:[160,112],origin:[80,56],duration:1.6,fps:20,loop:true,bg:'dark',options:{palette:OP.eyjafjalla,seed:11}};
const N=noiseFor(1.6);
export function draw(p,t,o){
 const deco=o.layer==='deco';
 const C=fit(o.palette,7),R=new Rng(o.seed);
 // Widely separated seams preserve the visible ground between molten channels.
 if(!deco)for(let i=0;i<11;i++){
  const angle=R.range(0,6.283),reach=R.range(26,66),start=R.range(6,18),phase=R.range(0,8);
  for(let s=start;s<reach;s+=2){
   const bend=noise(s*.08,i+o.seed)*8,x=Math.cos(angle)*s+Math.sin(angle)*bend,y=(Math.sin(angle)*s-Math.cos(angle)*bend)*.48;
   const heat=.7+.3*N(t,3,i,phase),edge=1-s/reach;
   p.rect(x-2,y-1,5,3,C[0],.6);
   p.rect(x,y,2,1,C[edge>.35?3:2],heat*.7);
   if(s<reach*.6 && i%3===0)p.rect(x,y,1,1,C[4],heat*.65);
  }
 }
 if(deco&&(!o.quick||t<.8))looped(t,1.6,9,o.seed,(r)=>({life:r.range(.65,1.1),x:r.range(-50,50),y:r.range(-20,20),s:r.range(.7,1.2),v:r.range(13,23)}),(q,a)=>ember(p,q.x+N(t,2,4)*2,q.y-a*q.v,1-a/q.life,q.s,[C[1],C[2],C[3],C[4]],a*30));
}
