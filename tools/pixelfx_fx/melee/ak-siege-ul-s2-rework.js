// Ground-crack branching follows this project's ground_crack.gd semantics.
// The source attack is Siege's local S2 slam, not the original game's S3 hammer.
import {Rng,noise,smooth,clamp,fit,Bits,B} from '../../core/index.js';
import {OP} from '../house.js';
export const meta={name:'Siege branching slam rework',desc:'A short upward impact flash drives thin branching ground fissures outward; dust settles independently.',tags:['ground','impact'],size:[192,176],origin:[96,122],duration:.60,fps:30,loop:false,bg:'dark',options:{palette:OP.siege,seed:3,layer:'both',range_k:1,radius_world:110,quick:0}};
export function create(o){
 const C=fit(o.palette,7),rng=new Rng(o.seed),R=o.radius_world*.5*o.range_k,paths=[];
 for(let i=0;i<10;i++){
  let a=i/10*Math.PI*2+rng.range(-.42,.42),q=rng.range(3,7),x=Math.cos(a)*q,y=Math.sin(a)*q;
  const len=rng.range(.48,.83)*R,pts=[[x,y]],n=rng.int(4,7);
  for(let j=0;j<n;j++){a+=rng.range(-.42,.42);x+=Math.cos(a)*len/n;y+=Math.sin(a)*len/n;pts.push([x,y]);
   if(j>1&&j<n-1&&rng.next()<.5){const ba=a+rng.range(.6,1.3)*(rng.next()<.5?-1:1);paths.push({pts:[[x,y],[x+Math.cos(ba)*6,y+Math.sin(ba)*6],[x+Math.cos(ba+.3)*12,y+Math.sin(ba+.3)*12]],width:1.1,delay:rng.range(.025,.055),life:rng.range(.35,.55)});}}
  paths.push({pts,width:rng.range(1.4,2.5),delay:rng.range(0,.035),life:rng.range(.38,.56)});
 }
 const motes=Array.from({length:18},()=>({a:rng.range(0,6.283),v:rng.range(15,65),life:rng.range(.21,.52),size:rng.range(.6,1.8),vy:rng.range(-48,-14)}));
 const bits=new Bits({ground:()=>4});
 for(let i=0;i<9;i++)bits.add({kind:B.CHUNK,x:rng.range(-9,9),y:rng.range(-2,3),vx:rng.range(-65,65),vy:rng.range(-125,-40),a:rng.range(0,6.28),va:rng.range(-8,8),s:rng.range(1.2,3.5),c:C[1],ramp:[C[0],C[1],C[2]],g:.40,drag:.6,bounce:.22,life:rng.range(.31,.58)});
 let t=0;
 return{update(dt){t+=dt;bits.update(dt);},draw(p){
  if(o.layer!=='deco'&&t<.56){
   if(t>.03&&t<.46)p.poly([[-6,-1],[-3,-4],[2,-3],[6,-1],[4,2],[-1,3],[-5,1]],C[0]);
   for(const path of paths){const age=t-path.delay;if(age<0||age>path.life)continue;
    const count=clamp(age/.075)*(path.pts.length-1),cool=smooth(.10,.32,age);
    for(let i=0;i<Math.min(Math.ceil(count),path.pts.length-1);i++){
     const a=path.pts[i],b=path.pts[i+1],f=Math.min(1,count-i),x=a[0]+(b[0]-a[0])*f,y=(a[1]+(b[1]-a[1])*f)*.55;
     const w=path.width*(1-i/path.pts.length)*Math.max(.25,1-smooth(.32,path.life,age));
     if(Math.hypot(x,y/.55)>R)continue;
     p.beam(a[0],a[1]*.55,x,y,w+1,C[0]);
     if(age<.30)p.line(a[0],a[1]*.55-1,x,y-1,C[cool<.25?5:cool<.7?3:1]);
    }
   }
   if(t<.08){const L=11*(1-t/.08);p.beam(-L*.65,0,L,0,1.3,C[6]);p.beam(0,-L,0,L*.35,.8,C[5]);}
  }
  const end=o.quick?.30:.60;
  if(o.layer!=='core'&&t<end){
   bits.draw({dot:(x,y,c,a)=>p.blend(x,y,c,a)});
   // Separate short jets recoil upward from the impact; each peaks at a different time.
   for(const j of [{x:-7,d:.012,h:32},{x:2,d:0,h:51},{x:9,d:.027,h:24}]){
    const a=t-j.d;if(a<0||a>.20)continue;const h=j.h*Math.sin(Math.PI*a/.20),w=2.8*(1-a/.20);
    p.shade(j.x-w,-h,j.x+w,0,(x,y)=>{const k=-y/Math.max(1,h),edge=w*(1-k)*(.8+.2*noise(y*.3,j.x));
     if(Math.abs(x-j.x)>edge)return;p.blend(x,y,C[k>.7?5:3],.6*(1-a/.20));
    });
   }
   if(t>.05){for(let i=0;i<6;i++){const a=i*1.17+.21,q=R*(.22+.48*clamp(t/.32)),x=Math.cos(a)*q,y=Math.sin(a)*q*.42-3;
    p.disc(x,y,4+5*t,C[1],d=>.18*(1-d)**2*(1-smooth(.12,end,t)));
   }}
   if(t<.38){const rise=clamp(t/.07),height=75*rise,width=15*(1-t/.38*.8),fade=(1-t/.38)*.55;
    p.shade(-width,-height,width,3,(x,y)=>{const ny=-y/Math.max(1,height),spread=width*(1-.8*ny);if(Math.abs(x)>spread)return;
     const grain=.7+.3*noise(x*.35+y*.11,7),a=fade*(1-Math.abs(x)/spread)**1.5*grain;
     p.blend(x,y,C[Math.abs(x)<2?6:4],a);
    });
   }
   for(const m of motes){const life=o.quick?m.life*.5:m.life;if(t>life)continue;
    const x=Math.cos(m.a)*m.v*t,y=Math.sin(m.a)*m.v*t*.5+m.vy*t+55*t*t;
    p.disc(x,y,m.size,C[t<.09?5:2],d=>(1-d)*(1-smooth(life*.5,life,t))*.65);
   }
   if(t<.22)p.disc(0,-2,19,C[3],d=>.28*(1-d)**2*(1-t/.22));
  }
 }};
}
