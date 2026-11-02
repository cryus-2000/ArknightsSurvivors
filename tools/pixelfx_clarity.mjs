// Compact, reference-palette PixelFX proposals. No game files are overwritten.
// PixelFX primitives: https://github.com/patch-gg/pixelfx (MIT).
import { resolve, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { mkdirSync, writeFileSync } from 'node:fs';
const lib = resolve(process.argv[2]);
const out = resolve(process.argv[3]);
const { fit, clamp, ease, Rng, noise, TAU } = await import(pathToFileURL(join(lib,'src/core/index.js')));
const { renderFrames, contactSheet, canvas, save } = await import(pathToFileURL(join(lib,'tools/lib/fxlib.mjs')));
const { OP } = await import(pathToFileURL(join(lib,'src/fx/house.js')));
mkdirSync(out,{recursive:true});
const specs = [
  {id:'lappland', name:'双刃 · 刃口与断尾', size:[64,96], origin:[32,48], duration:7/24, fps:24, options:{palette:OP.lappland,seed:13},
    draw(p,t,o){
      if(t>=7/24)return;
      const C=fit(o.palette,7), end=.185;
      for(let blade=0;blade<2;blade++){
        const age=t-blade*.034;if(age<0||age>end)continue;
        const h=ease.outCubic(clamp((age+.014)/.095)), tail=clamp((age-.025)/.14);
        const radius=42-blade*11, cx=-23+blade*14, cy=-blade*11, start=-1.35+blade*.65;
        const a0=start+2.6*tail,a1=start+2.6*h, span=a1-a0;
        if(span<=0)continue;
        p.shade(-31,-46,31,46,(x,y,z)=>{
          const dx=x-cx, dy=y-cy, r=Math.hypot(dx,dy), a=Math.atan2(dy,dx), u=(a-a0)/span;
          if(u<0||u>1)return;
          const width=(blade?1.0:1.8)*Math.pow(Math.sin(Math.PI*u),.6)*(1-tail*.6);
          const q=radius-r;
          if(q<0||q>width)return;
          if(age>.10&&u<.55&&noise(a*13+blade*5,15)>.2)return;
          z.c=C[q<.45&&u>.8&&age<.045?5:Math.max(1,Math.round(2-q*.45-tail))];
        });
        for(let a=a0;a<a1;a+=.22) p.glow(cx+Math.cos(a)*radius,cy+Math.sin(a)*radius,3.4,C[3],.14*(1-tail));
      }
      const R=new Rng(o.seed);
      for(let i=0;i<7;i++){
        const a=R.range(-1.2,1.2), delay=R.range(.03,.08), life=R.range(.12,.22), age=t-delay;
        const v=R.range(15,42);if(age<0||age>=life)continue;
        const x=-23+Math.cos(a)*41+v*age,y=Math.sin(a)*41+age*(18+i*2);
        const k=1-age/life, col=C[k>.6?3:2];
        if(t<end)p.line(x-2*k,y-k,x,y,col);else p.blend(x,y,col,.35*k);
        p.glow(x,y,2.5,col,.14*k);
      }
    }},
  {id:'eyja', name:'点燃 · 聚拢火芯', size:[72,72], origin:[36,45], duration:.75, fps:20, options:{palette:OP.eyjafjalla,seed:13},
    draw(p,t,o){
      if(t>=.75)return;
      const C=fit(o.palette,7), core=1-clamp((t-.06)/.42), R=new Rng(o.seed);
      if(core>0){
        const r=(8+10*ease.outCubic(clamp(t/.11)))*Math.pow(core,.65);
        p.shade(-30,-40,30,18,(x,y,z)=>{
          const yy=y+9+24*t, xx=x+2.8*Math.sin(yy*.22+t*11), angle=Math.atan2(yy,xx);
          const ripple=3.5*noise(angle*13+t*5,13)+1.3*noise(angle*27+t*9,9);
          const rr=Math.hypot(xx,yy*.86), edge=r+ripple;
          if(rr>edge||yy>r*.72)return;
          const q=1-rr/Math.max(edge,1), tongue=noise(xx*.28+yy*.17-t*6,17);
          // Connected rolling hot core; holes open only during cooling.
          if(t>.13&&q<.5&&tongue>.17)return;
          const heat=q+tongue*.58;
          z.c=C[heat>.91&&t<.05?6:heat>.56?4:heat>.12?3:2];
        });
        p.glow(0,-9-6*t,r*1.45,C[3],.3*core);
      }
      for(let i=0;i<12;i++){
        const a=R.range(-2.9,-.25), v=R.range(25,61), delay=R.range(.01,.08), life=R.range(.26,.58), age=t-delay;
        if(age<0||age>=life)continue;
        const x=Math.cos(a)*v*age,y=-8+Math.sin(a)*v*age+15*age*age,k=1-age/life;
        if(t<.45){p.rect(x,y,Math.max(1,2*k),Math.max(1,3*k),C[k>.7?4:3]);}
        else p.blend(x,y,C[3],.38*k);
        p.glow(x,y,3.5,C[3],.2*k);
      }
    }},
  {id:'exusiai', name:'弹着 · 定向短火星', size:[24,24], origin:[9,13], duration:5/24, fps:24, options:{palette:OP.exusiai,seed:13},
    draw(p,t,o){
      if(t>=5/24)return;
      const C=fit(o.palette,7), R=new Rng(o.seed);
      if(t<.07){
        const k=1-t/.07;
        p.poly([[-2,-2],[3,-1],[5,0],[1,2],[-2,1]],C[4]);
        p.line(-1,0,3*k,0,C[6]);
        p.glow(0,0,6,C[3],.4*k);
      }
      for(let i=0;i<4;i++){
        const a=R.range(-1.05,.8), v=R.range(27,52), life=R.range(.13,.23);
        if(t>=life)continue;
        const k=1-t/life,x=Math.cos(a)*v*t,y=Math.sin(a)*v*t+8*t*t;
        if(t<.125)p.line(x-2*k,y-.6*k,x,y,C[3]);else p.blend(x,y,C[3],.38*k);
        p.glow(x,y,2.4,C[3],.18*k);
      }
    }}
];
const manifest=[];
for(const s of specs){
  const {draw,...base}=s, meta={...base,loop:false,bg:'dark',tags:[]};
  const fx={id:s.id,meta,mod:{meta,draw}};
  const r=renderFrames(fx,{actor:false,seed:13});
  const color=canvas(r.w*r.n,r.h,[0,0,0,0]),light=canvas(r.w*r.n,r.h,[0,0,0,255]);
  r.frames.forEach((f,i)=>{
    for(let y=0;y<r.h;y++)for(let x=0;x<r.w;x++){
      const j=y*r.w+x,d=(y*r.w*r.n+i*r.w+x)*4,c=f.raw[j],l=f.light[j];
      color.data.set([c&255,c>>>8&255,c>>>16&255,c>>>24],d);
      light.data.set([l&255,l>>>8&255,l>>>16&255,255],d);
    }
  });
  save(join(out,s.id+'.png'),color.png());save(join(out,s.id+'_glow.png'),light.png());
  save(join(out,s.id+'_contact.png'),contactSheet(fx,r,{max:12,scale:2}));
  const occupied=r.frames.map(f=>f.raw.reduce((n,c)=>n+Number(c>>>24>=128),0));
  manifest.push({id:s.id,name:s.name,frameSize:s.size,pivot:s.origin,frames:r.n,fps:r.fps,duration:s.duration,
    color:s.id+'.png',glow:s.id+'_glow.png',peakOpaquePixels:Math.max(...occupied),endEmpty:occupied.at(-1)===0,
    status:'candidate only; runtime mapping and cloud regressions pending'});
}
writeFileSync(join(out,'manifest.json'),JSON.stringify(manifest,null,2));
console.log(manifest);
