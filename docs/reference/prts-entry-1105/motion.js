(()=>{
const root=document.getElementById('rhodes-preview'),screen=root.querySelector('.screen'),logo=root.querySelector('.logo'),status=root.querySelector('.status');
const canvas=document.createElement('canvas');canvas.className='auth-canvas';canvas.setAttribute('aria-label','像素标志重组、终端认证与档案载入演出示意');screen.appendChild(canvas);
const ctx=canvas.getContext('2d'),sample=document.createElement('canvas');sample.width=120;sample.height=120;
let pixels=[],ready=false,frame=0,last=.82,active=false,mode='startup';
const timeline=root.querySelector('[data-timeline]');
const duration=()=>mode==='gallery'?.55:2.4;
const clamp=v=>Math.max(0,Math.min(1,v)),ease=v=>1-Math.pow(1-clamp(v),3),rand=n=>{const x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)};
function box(x,y,w,h,c,a=1){ctx.globalAlpha=a;ctx.fillStyle=c;ctx.fillRect(Math.round(x),Math.round(y),Math.ceil(w),Math.ceil(h));ctx.globalAlpha=1;}
function label(s,x,y,size=12,c='#9297a0',align='left'){ctx.fillStyle=c;ctx.font=size+'px Consolas,"Microsoft YaHei",monospace';ctx.textAlign=align;ctx.fillText(s,Math.round(x),Math.round(y));}
function stairs(ax,ay,bx,by,col,alpha=1){const n=Math.ceil(Math.max(Math.abs(bx-ax),Math.abs(by-ay))/4);for(let i=0;i<=n;i++)box(Math.round((ax+(bx-ax)*i/n)/3)*3,Math.round((ay+(by-ay)*i/n)/3)*3,3,3,col,alpha);}
function draw(t){
 if(mode==='gallery'){drawGallery(t);return;}
 last=t;const w=canvas.width,h=canvas.height,cx=w/2,cy=h*.425,p=2,left=cx-120,top=cy-120;
 ctx.clearRect(0,0,w,h);if(t>=2.4)return;
 const fade=1-clamp((t-1.82)/.5);box(0,0,w,h,'#0f1013');
 for(let x=0;x<w;x+=24)for(let y=0;y<h;y+=24)box(x,y,1,1,'#7e98b8',.18);
 for(let y=0;y<h;y+=4)box(0,y,w,1,'#000',.14);
 label('PRTS / BOOT TERMINAL',22,28,12,'#eceef0');label('演出示意',w-22,28,11,'#9297a0','right');
 box(22,40,w-44,1,'#353943');
 const assemble=ease(t/.66),scan=clamp((t-.66)/.61),verified=t>=1.27;
 const accent='#36e2dc';
 // Fine terminal ticks and a travelling cursor; the emblem remains the focal point.
 for(let i=0;i<41;i++){const x=cx-160+i*8,major=i%5===0;box(x,51,1,major?8:4,'#7e98b8',.4);box(x,h-52,1,major?7:3,'#7e98b8',.3);}
 const cursor=cx-160+((t*.65)%1)*320;box(cursor,50,9,3,accent);box(cx*2-cursor,h-53,9,3,'#3cc8e4');
 if(w>600){
  const lx=22,rx=w-150,py=104;
  label('01 / 身份校验',lx,py,12,'#eceef0');box(lx,py+12,120,1,'#353943');
  const checks=['建立连接','校验凭证','访问授权'];
  for(let i=0;i<3;i++){
   const done=t>[.48,1.12,1.27][i],current=t>[0,.48,1.12][i];
   box(lx,py+35+i*29,4,4,done?accent:current?'#3cc8e4':'#353943');
   label(checks[i],lx+12,py+40+i*29,11,done?'#eceef0':'#9297a0');
   if(done)label('OK',lx+118,py+40+i*29,10,accent,'right');
  }
  label('02 / 档案索引',rx,py,12,'#eceef0');box(rx,py+12,128,1,'#353943');
  const records=['OPERATORS','ENTITIES','RELICS'];
  for(let i=0;i<3;i++){
   const q=clamp((t-.45-i*.22)/.7);label(records[i],rx,py+40+i*36,10,'#9297a0');
   box(rx,py+48+i*36,124,2,'#353943');box(rx,py+48+i*36,Math.floor(q*124),2,q===1?accent:'#3cc8e4');
  }
  label('SESSION / LOCAL',lx,h-105,10,'#7e98b8');
  label(verified?'AUTH / VERIFIED':'AUTH / CHECKING',lx,h-87,10,accent);
  label('INDEX / '+String(Math.floor(clamp(t/1.8)*100)).padStart(3,'0'),rx,h-105,10,'#7e98b8');
  label(verified?'LINK / READY':'LINK / ACTIVE',rx,h-87,10,accent);
 }
 const lockOffset=Math.round((1-ease(t/.6))*65)+(verified?Math.round(ease((t-1.27)/.3)*9):0);
 const corners=[[cx-139-lockOffset,cy-124-lockOffset,1,1],[cx+139+lockOffset,cy-124-lockOffset,-1,1],[cx-139-lockOffset,cy+120+lockOffset,1,-1],[cx+139+lockOffset,cy+120+lockOffset,-1,-1]];
 for(const [x,y,dx,dy] of corners){box(x+(dx<0?-16:0),y,18,2,accent,fade*.8);box(x,y+(dy<0?-16:0),2,18,accent,fade*.8);}
 for(let j=0;j<3;j++){
  const r=140+j*10,a=(.36-j*.09)*fade,travel=(1-ease((t-j*.07)/.65))*95;
  stairs(cx-travel,cy-r,cx+r*.9-travel,cy+r*.62,'#3cc8e4',a);stairs(cx+r*.9,cy+r*.62+travel,cx-r*.9,cy+r*.62+travel,'#3cc8e4',a);stairs(cx-r*.9+travel,cy+r*.62,cx+travel,cy-r,'#3cc8e4',a);
 }
 for(let i=0;i<pixels.length;i++){
  const q=pixels[i],band=Math.floor(q.y/8),delay=(band%5)*.045,settle=ease((t-delay)/.44),travel=1-settle;
  const split=verified?Math.round(Math.sin(clamp((t-1.27)/.17)*Math.PI)*3)*(band%2?1:-1):0;
  const x=left+q.x*p+Math.round(((band%2?1:-1)*(110+band*8))*travel/2)*2+split,y=top+q.y*p+Math.round((band-7)*6*travel/2)*2;
  if(t<delay)continue;
  if(travel>.1&&i%19===0)box(x-(rand(i)>.5?12:-3),y,12,1,'#3cc8e4',travel*.5);
  const highlight=!verified&&scan>0&&Math.abs(q.y/120-scan)<.035;
  box(x,y,p,p,highlight?'#36e2dc':q.c,Math.min(1,settle+.2)*fade);
 }
 if(t>.66&&t<1.27){const sy=top+scan*240;box(cx-133,sy,266,3,'#36e2dc');box(cx-133,sy-18,266,18,'#36e2dc',.09);box(cx-142,sy-3,7,9,'#eceef0');box(cx+135,sy-3,7,9,'#eceef0');}
 for(let i=0;i<12;i++){
  const angle=i*Math.PI/6+t*1.8,r=167,ax=cx+Math.cos(angle)*r,ay=cy+Math.sin(angle)*r*.65;
  const bx=cx+Math.cos(angle+.11)*r,by=cy+Math.sin(angle+.11)*r*.65;
  stairs(ax,ay,bx,by,i%3===0?'#36e2dc':'#7e98b8',(.3+(i%3)*.15)*fade);
 }
 for(let side=-1;side<=1;side+=2)for(let lane=0;lane<3;lane++){
  const move=((t*180+lane*49)%125),x=cx+side*(185+move),y=cy-48+lane*48;
  box(x,y,side<0?22:14,2,'#3cc8e4',.55*fade);box(x+side*27,y,4,2,'#36e2dc',fade);
 }
 if(verified&&t<1.65){const burst=ease((t-1.27)/.38),r=134+burst*72;for(let j=0;j<16;j++){const a=j*Math.PI/8;stairs(cx+Math.cos(a)*r,cy+Math.sin(a)*r*.7,cx+Math.cos(a)*(r+15),cy+Math.sin(a)*(r+15)*.7,accent,(1-burst)*.8);}}
 for(let i=0;i<28;i++){
  const a=rand(i+700)*Math.PI*2+t*.38,r=163+rand(i+900)*65,burst=verified?ease((t-1.27)/.35):0;
  const x=cx+Math.cos(a)*(r+burst*75),y=cy+Math.sin(a)*(r*.57+burst*30);
  box(Math.round(x/3)*3,Math.round(y/3)*3,i%3===0?6:3,3,verified?'#36e2dc':'#7e98b8',(.14+rand(i+30)*.35)*(verified?1-burst:1)*fade);
 }
 const text=t<.66?'终端连接中':t<1.27?'正在验证访问权限':t<1.8?'认证通过':'正在进入标题页';
 label(text,cx,h*.75,18,verified?accent:'#eceef0','center');
 const progress=t<.66?Math.floor(clamp(t/.66)*24):t<1.27?24+Math.floor(scan*40):t<1.8?64+Math.floor(clamp((t-1.27)/.53)*36):100;
 const barw=Math.min(280,w-100),bx=cx-barw/2,by=h*.80;
 for(let i=0;i<28;i++)box(bx+i*barw/28,by,barw/28-3,5,i<Math.floor(progress*.28)?accent:'#1a1c21');
 label('ARCHIVE INDEX',bx,by+26,11);label(String(progress).padStart(3,'0')+'%',bx+barw,by+26,12,'#eceef0','right');
 label('RHODES ISLAND',22,h-20,11,'#9297a0');label(verified?'ACCESS / GRANTED':'ACCESS / PENDING',w-22,h-20,11,verified?accent:'#9297a0','right');
 if(t>1.8){
  const reveal=ease((t-1.8)/.6),cell=8;
  for(let y=0;y<h;y+=cell){const spread=Math.max(0,reveal*(w*.6)-Math.abs(y-h/2)*.18),x1=Math.floor((cx-spread)/cell)*cell,x2=Math.ceil((cx+spread)/cell)*cell;ctx.clearRect(x1,y,x2-x1,cell);if(reveal<.98){box(x1-cell,y,cell,cell,accent,.7);box(x2,y,cell,cell,accent,.7);}}
 }
}
function drawGallery(t){
 last=t;const w=canvas.width,h=canvas.height,cx=w/2,cy=h/2-4;
 ctx.clearRect(0,0,w,h);if(t>=.55)return;
 const appear=clamp(t/.06),unfold=ease((t-.24)/.31),alpha=(1-clamp((t-.20)/.10))*appear;
 box(0,0,w,h,'#0f1013',appear);
 if(t<.30){
  const reveal=ease(t/.13),span=156,top=cy-span/2;
  for(const q of pixels){const band=Math.floor(q.y/10),x=cx-span/2+q.x*1.3+Math.round((band%2?1:-1)*15*(1-reveal)),y=top+q.y*1.3;box(x,y,1.3,1.3,'#eceef0',alpha);}
  if(t>.08&&t<.24){const sy=top+span*clamp((t-.08)/.16);box(cx-92,sy,184,2,'#ffce00',alpha);}
 }
 if(t>.24){for(let y=0;y<h;y+=6){const half=Math.max(0,unfold*(w*.62)-Math.abs(y-h/2)*.16),l=Math.floor((cx-half)/3)*3,r=Math.ceil((cx+half)/3)*3;ctx.clearRect(l,y,r-l,6);if(unfold<.98){box(l-3,y,3,6,'#ffce00',.85);box(r,y,3,6,'#ffce00',.85);}}}
}
function resize(){const narrow=screen.clientWidth<500;canvas.width=narrow?420:768;canvas.height=narrow?470:432;screen.style.aspectRatio=canvas.width+'/'+canvas.height;screen.style.minHeight='0';draw(last);}
function play(rate){
 if(!ready){status.textContent='图像准备中';return;}
 cancelAnimationFrame(frame);active=true;
 if(matchMedia('(prefers-reduced-motion: reduce)').matches){draw(duration());timeline.value='1000';status.textContent='减少动态效果 · 已打开';active=false;return;}
 const start=performance.now();status.textContent=rate===1?(mode==='gallery'?'图鉴展开 · 0.55 秒':'启动演出 · 2.4 秒'):'慢放 · 0.35×';
 function tick(now){const t=(now-start)*rate/1000;draw(t);timeline.value=String(Math.round(clamp(t/duration())*1000));if(t<duration())frame=requestAnimationFrame(tick);else{active=false;status.textContent='演出结束 · '+(mode==='gallery'?'图鉴示意':'标题页示意');}}
 frame=requestAnimationFrame(tick);
}
function prepare(){
 if(ready)return;const sc=sample.getContext('2d',{willReadFrequently:true});sc.imageSmoothingEnabled=false;sc.drawImage(logo,0,0,120,120);const d=sc.getImageData(0,0,120,120).data;
 for(let y=0;y<120;y++)for(let x=0;x<120;x++){const i=(y*120+x)*4,v=(d[i]+d[i+1]+d[i+2])/3;if(v>112)pixels.push({x,y,c:v>168?'#eceef0':'#9297a0'});}
 ready=true;root.querySelector('.veil').style.display='none';resize();status.textContent='像素终端 · 待播放';
}
root.querySelectorAll('[data-play]').forEach(b=>b.addEventListener('click',()=>play(Number(b.dataset.play))));
function selectMode(next){cancelAnimationFrame(frame);active=false;mode=next;root.dataset.mode=mode;root.querySelectorAll('[data-mode]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.mode===mode)));timeline.value='0';last=mode==='gallery'?.13:.82;resize();status.textContent=mode==='gallery'?'图鉴 · 0.55 秒 · 待播放':'启动 · 2.4 秒示意 · 待播放';}
root.querySelectorAll('[data-mode]').forEach(b=>b.addEventListener('click',()=>selectMode(b.dataset.mode)));
timeline.addEventListener('input',()=>{cancelAnimationFrame(frame);active=false;draw(Number(timeline.value)/1000*duration());status.textContent=last.toFixed(2)+' 秒';});
window.prtsMotionPreview={seek(t){cancelAnimationFrame(frame);active=false;draw(t);timeline.value=String(Math.round(clamp(t/duration())*1000));},selectMode,play,get ready(){return ready},get duration(){return duration()}};
new ResizeObserver(()=>{if(ready&&!active)resize();}).observe(screen);
logo.addEventListener('load',prepare);if(logo.complete&&logo.naturalWidth)prepare();
})();
