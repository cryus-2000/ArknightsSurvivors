// Tongue layers and debris recipe adapted from Sprite Fusion's open-source fire / explosion,
// https://www.spritefusion.com/pixel-art-vfx/fire ; MIT, Copyright (c) 2026 Hugo Duprez.
import {Particles,Bits,P,B,Rng,fit,noise,smooth,clamp,ease} from '../../core/index.js';
import {flameTongue} from './_lib.js';
import {OP} from '../house.js';
export const meta={name:'Eyjafjalla fissure fountain',desc:'Layered molten tongues force out of a fissure, shedding clinker, sparks and ash as the hot core collapses.',tags:['fire','eruption'],size:[320,320],origin:[160,240],duration:1.4,fps:20,loop:false,bg:'dark',options:{palette:OP.eyjafjalla,seed:5,quick:0}};
export function create(o){
 const C=fit(o.palette,9),R=new Rng(o.seed),deco=o.layer==='deco',Q=deco&&o.quick?.5:1;
 const ps=new Particles({rng:R,ground:()=>0,sparks:[C[5],C[4],C[3]],haze:C[2]}),bits=new Bits({ground:()=>0});
 const tongues=[];
 for(let i=0;i<7;i++)tongues.push({x:R.range(-27,27),h:R.range(85,170),w:R.range(14,29),lean:R.range(-45,45),delay:R.range(0,.035),seed:R.int(1,99)});
 for(let i=0;i<70;i++){
  const a=R.range(-2.8,-.35),v=R.range(90,235);
  ps.spawn(P.MOTE,R.range(-12,12),-5,Math.cos(a)*v,Math.sin(a)*v,R.range(.4,1.1)*Q,C[R.int(3,5)],R.range(1,2),R.range(0,.12)*Q);
 }
 for(let i=0;i<15;i++)ps.spawn(P.SMOKE,R.range(-18,18),-R.range(5,45),R.range(-25,25),-R.range(35,90),R.range(.55,1.15)*Q,C[0],R.range(8,15),R.range(.03,.17)*Q);
 for(let i=0;i<18;i++)bits.add({kind:B.CHUNK,x:R.range(-12,12),y:-6,vx:R.range(-110,110),vy:R.range(-210,-100),g:.6,drag:.3,bounce:.15,life:R.range(.5,1.1)*Q,a:R.range(0,6.28),va:R.range(-12,12),s:R.int(2,5),c:C[1],ramp:[C[0],C[1],C[2],C[3],C[4]]});
 let t=0;
 return {update(dt){t+=dt;ps.update(dt);bits.update(dt);},drawBack(p){if(deco&&t<1.35*Q)ps.draw(p,'back');},draw(p){
  if(t>=1.35*Q)return;
  const age=t/Q,hot=Math.floor((t+1e-6)*20)<1?8:Math.floor((t+1e-6)*20)<2?6:4;
  const H=Array.from({length:9},(_,i)=>C[Math.max(0,hot-i)]);
  if(!deco)for(const q of tongues){const u=age+.04-q.delay;if(u<0)continue;
   const live=(1-smooth(.12,.62,u)),height=q.h*ease.outExpo(clamp((u+.03)/.12))*live,width=q.w*(.7+.3*live);
   const N=(rate,seed,off=0)=>noise(u*rate+off,seed+o.seed);
   flameTongue(p,q.x,-u*22,height,width,q.lean,N,q.seed,H,[[1,1,3],[.76,.91,2],[.48,.72,1],[.22,.46,0]],1.5,3);
  }
  if(deco){bits.draw(p);ps.draw(p,'front');}
  if(deco)p.glow(0,-40,65,C[Math.min(hot,6)],.45*(1-smooth(.05,.45,age)));
 }};
}

