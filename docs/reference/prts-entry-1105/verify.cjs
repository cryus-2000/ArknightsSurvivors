// npm install playwright externally, or set PLAYWRIGHT_MODULE to an existing installation.
// Headless and muted. Screenshots go to the supplied output directory (not the game).
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{
 const out=path.resolve(process.argv[2]||'build/prts-entry-preview');fs.mkdirSync(out,{recursive:true});
 const browser=await chromium.launch({channel:'msedge',headless:true,args:['--mute-audio']});
 try{
  const page=await browser.newPage({viewport:{width:1008,height:760}}),errors=[];
  page.on('pageerror',e=>{errors.push(e.message);console.error('PAGE ERROR:',e.message)});
  await page.goto(pathToFileURL(path.join(__dirname,'index.html')).href);
  await page.waitForFunction(()=>window.prtsMotionPreview?.ready);
  await page.evaluate(()=>window.prtsMotionPreview.seek(.82));
  await page.locator('.screen').screenshot({path:path.join(out,'startup.png')});
  await page.locator('[data-play="1"]').click();
  await page.waitForFunction(()=>document.querySelector('.status').textContent.includes('演出结束'));
  assert.equal(await page.evaluate(()=>window.prtsMotionPreview.duration),2.4);
  await page.locator('button[data-mode="gallery"]').click();
  assert.equal(await page.evaluate(()=>window.prtsMotionPreview.duration),.55);
  for(const [name,t] of [['logo',.13],['scan',.22],['unfold',.36],['complete',.55]]){
   await page.evaluate(t=>window.prtsMotionPreview.seek(t),t);
   await page.locator('.screen').screenshot({path:path.join(out,'gallery-'+name+'.png')});
  }
  await page.locator('[data-play="1"]').click();
  await page.waitForFunction(()=>document.querySelector('.status').textContent.includes('演出结束'));
  await page.locator('[data-play="0.35"]').click();
  await page.waitForFunction(()=>document.querySelector('.status').textContent.includes('演出结束'));
  await page.setViewportSize({width:520,height:760});
  await page.evaluate(()=>window.prtsMotionPreview.selectMode('startup'));
  await page.locator('.screen').screenshot({path:path.join(out,'startup-medium.png')});
  const ratio=await page.locator('.screen').evaluate(el=>{const c=el.querySelector('canvas');return [el.clientWidth/el.clientHeight,c.width/c.height]});
  assert(Math.abs(ratio[0]-ratio[1])<.01,'canvas aspect ratio must match display at breakpoint');
  await page.setViewportSize({width:390,height:760});
  for(const mode of ['startup','gallery']){
   await page.locator('button[data-mode="'+mode+'"]').click();
   await page.locator('.screen').screenshot({path:path.join(out,mode+'-mobile.png')});
   assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'no horizontal overflow');
  }
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.locator('[data-play="1"]').click();
  assert((await page.locator('.status').textContent()).includes('减少动态效果'));
  assert.deepEqual(errors,[]);
  console.log('PASS: real-browser startup/gallery replay, slow playback, 0.55 s timing, image load, mobile layout, reduced motion; screenshots saved to '+out);
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
