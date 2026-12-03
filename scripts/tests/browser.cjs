const {chromium}=require('playwright');
const path=require('node:path');
const root=path.resolve(__dirname,'../..');
const shots=path.join(root,'build','qa');
require('node:fs').mkdirSync(shots,{recursive:true});
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN,headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 try {
  const page=await browser.newPage({viewport:{width:845,height:794}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(require('node:url').pathToFileURL(path.join(root,'web-preview/index.html')).href);
  await page.waitForFunction(()=>ready);
  const result=await page.evaluate(()=>{
    const tests=[];
    function eq(v,e,label){if(v!==e)throw Error(label+': '+v+' vs '+e);tests.push(label)}
    eq(captions.waitingBowl,'把筷子搁在碗沿，抱好饭碗等你回复。','waiting with both hands under the bowl');
    const p=new Shenshen(ART.clips,0,()=>{});const end=()=>p.tick(p.started+ART.clips[p.action].duration+1);
    p.event('feed');p.event('feed');end();eq(p.affinity,1,'one meal, one credit');eq(p.action,'finish','put down bowl after click');end();eq(p.action,'idle','finish returns empty');
    p.event('review');eq(p.action,'review','empty read');p.event('start');p.event('token');eq(p.action,'take','generation picks up bowl');end();eq(p.action,'chew','working eats');end();eq(p.affinity,1,'automatic eating does not farm affinity');
    p.event('pet');eq(p.action,'petBowl','bowl petting is transient');end();eq(p.action,'chew','petting returns to active generation');
    p.event('drag');eq(p.action,'dragBowl','drag keeps held bowl');p.event('land');eq(p.action,'landBowl','land keeps it too');end();eq(p.action,'chew','landing resumes generation');
    p.event('review');eq(p.action,'reviewBowl','held read');p.event('tool');eq(p.action,'pauseBowl','tool keeps bowl');p.event('pet');end();eq(p.action,'pauseBowl','petting during a tool cannot resume generation');p.event('resume');eq(p.action,'chew','no bowl flash after tool');
    p.event('feed');eq(p.action,'workBite','unique work bite');end();eq(p.action,'chew','work bite returns to eating');
    p.event('waiting');eq(p.action,'waitingBowl','waiting with bowl');p.event('feed');end();eq(p.action,'waitingBowlHold','waiting acknowledgement keeps alert');
    p.tick(p.time+15500);eq(p.action,'waitingBowl','infrequent reminder');p.event('resume');eq(p.action,'chew','resume with bowl');
    p.event('failed');eq(p.action,'failedBowl','failed with bowl');end();eq(p.action,'failedBowlHold','error holds calmly');
    p.event('token');eq(p.action,'chew','transient failure recovers');p.event('done');eq(p.action,'finish','end returns bowl');end();
    p.event('tool');eq(p.action,'coding','native laptop art');p.event('failed');eq(p.action,'failed','empty error');
    p.event('waiting');eq(p.action,'waiting','empty wait');p.event('cancel');p.affinity=4;p.event('feed');end();
    eq(p.action,'finish','milestone puts bowl down first');end();eq(p.action,'happy','empty-handed milestone jump');eq(p.bowl,false,'no bowl at apex');end();eq(p.action,'idle','jump lands empty');
    p.affinity=9;p.event('token');end();p.event('feed');end();eq(p.action,'finish','working milestone puts down bowl');p.event('token');end();eq(p.action,'happy','work milestone keeps cheering');end();eq(p.action,'take','generation picks up a fresh bowl');end();eq(p.action,'chew','generation resumes');p.event('cancel');end();
    p.celebrate=true;p.tick(p.time+1);eq(p.action,'happy','external idle reward applauded empty-handed');end();
    p.event('drag');p.event('land');end();eq(p.action,'idle','landing recovers');
    for(const key of ['failedHold','waitingHold','failedBowlHold','waitingBowlHold'])eq(new Set(ART.clips[key].frames).size>=2,true,key+' animates');
    eq(ART.clips.workBite.frames.some(f=>!ART.clips.chew.frames.includes(f)),true,'independent feeding animation');
    eq(ART.clips.wake.frames.some(f=>!ART.clips.nap.frames.includes(f)),true,'independent waking');
    for(const key of ['petBowl','dragBowl','landBowl'])eq(Boolean(captions[key]),true,'caption '+key);
    for(const c of Object.values(ART.clips))for(const f of c.frames){const [i,x,y]=ART.coords[f];if(!sheets[i]||x+192>sheets[i].width||y+208>sheets[i].height)throw Error('invalid frame')}
    return {tests:tests.length,frames:ART.coords.length};
  });
  await page.locator('#pet').click();assert.equal(await page.evaluate(()=>pet.fed),true);await page.waitForFunction(()=>pet.affinity===1);
  await page.reload();await page.waitForFunction(()=>ready && pet.affinity===1);
  const shadow=await page.locator('.orbit').boundingBox();
  const stage=await page.locator('#pet').boundingBox();
  await page.mouse.move(stage.x+stage.width/2,stage.y+stage.height/2);await page.mouse.down();await page.mouse.move(stage.x+stage.width/2+34,stage.y+stage.height/2-18,{steps:5});
  const moved=await page.locator('#pet').boundingBox();assert(moved.x-stage.x>25,'drag follows pointer');const midShadow=await page.locator('.orbit').boundingBox();
  assert(Math.abs(midShadow.y-shadow.y)<1,'shadow anchored to stage');
  await page.waitForTimeout(160);
  assert(await page.locator('.orbit').evaluate(el=>Number(getComputedStyle(el).opacity)<.97),'lift fades shadow');
  await page.mouse.up();
  await page.locator('[data-event=waiting]').click();assert(await page.locator('[data-event=token]').isDisabled());
  assert.equal(await page.locator('[data-event=waiting]').getAttribute('aria-pressed'),'true');
  await page.locator('[data-event=resume]').click();assert(await page.locator('[data-event=token]').isEnabled());
  await page.locator('[data-clip=look]').click();
  await page.keyboard.press('ArrowRight');await page.waitForFunction(()=>lastFrame===ART.clips.look.frames[4]);await page.waitForTimeout(450);
  assert(await page.evaluate(()=>lastFrame===ART.clips.look.frames[4]),'gaze does not spin');
  await page.locator('[data-clip=dance]').click();await page.locator('#pause').click();await page.waitForFunction(()=>frozen!==null);
  const before=await page.evaluate(()=>position);await page.locator('#next').click();assert.equal(await page.evaluate(()=>position),(before+1)%await page.evaluate(()=>ART.clips.dance.frames.length));
  const gap=await page.evaluate(()=>{const a=document.querySelector('canvas').getBoundingClientRect(),b=document.querySelector('.orbit').getBoundingClientRect();return Math.abs((a.top+a.height*203/208)-(b.top+b.height/2))});
  assert(gap<9,'shadow gap '+gap);
  await page.locator('[data-demo=queue]').click();assert.equal(await page.locator('#queue article').count(),2);
  assert.equal(await page.locator('[data-demo=queue]').getAttribute('aria-pressed'),'true');
  await page.locator('#queue article').nth(0).getByText('打开会话').click();
  assert.match(await page.locator('#queue article').nth(0).locator('[role=status]').innerText(),/图谱分析/);
  await page.locator('#queue article').nth(1).getByText('复制错误').click();
  await page.waitForFunction(()=>/已复制|可选中复制/.test(document.querySelectorAll('#queue [role=status]')[1].textContent));
  const clipboardUI=await page.evaluate(async()=>{
      const old=Object.getOwnPropertyDescriptor(navigator,'clipboard');
      let copied;
      try{
        Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async text=>{copied=text}}});
        await hostAction('copyError','demo-b');
        showBoard({cards:hostCards,connected:false});
        const success=document.querySelectorAll('[data-copy]')[1].textContent;
        Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async()=>{throw Error('denied')}}});
        await hostAction('copyError','demo-b');
        return [success,copied,document.querySelectorAll('#queue [role=status]')[1].textContent];
      }finally{if(old)Object.defineProperty(navigator,'clipboard',old);else delete navigator.clipboard}
  });
  assert.deepEqual(clipboardUI,['已复制','pytest · 退出码 1','可选中复制：pytest · 退出码 1']);
  await page.evaluate(()=>{
      pet.resetSession();
      showBoard({cards:[{id:'first',turn:'1',project:'A',state:'token'}]});
      pet.tick(pet.started+ART.clips.take.duration+1);
      if(!pet.bowl)throw Error('session A missing bowl');
      showBoard({cards:[{id:'other',turn:'1',project:'B',state:'waiting'}]});
      if(pet.bowl||pet.action!=='waiting')throw Error('session B inherited a bowl');
      showExample();
  });
  await page.screenshot({path:path.join(shots,'desktop.png'),fullPage:true});
  await page.locator('#tour').click();await page.waitForFunction(()=>touring);
  await page.waitForFunction(()=>pet.action==='review');
  await page.waitForFunction(()=>pet.action==='workBite');
  await page.waitForFunction(()=>pet.action==='pauseBowl');
  await page.waitForFunction(()=>pet.action==='reviewBowl');
  await page.waitForFunction(()=>demoBoard && hostCards.length===2);
  await page.waitForFunction(()=>!touring && !demoBoard);
  assert.equal(await page.evaluate(()=>pet.affinity),1,'tour restores real affinity');
  await page.locator('[data-event=token]').click();await page.waitForFunction(()=>pet.action==='chew');
  await page.locator('[data-event=pet]').click();await page.waitForFunction(()=>pet.action==='petBowl');
  assert.match(await page.locator('#caption').innerText(),/摸|眯|笑/);
  await page.waitForFunction(()=>pet.action==='chew');
  await page.locator('#pet').focus();await page.keyboard.press('Space');
  await page.waitForFunction(()=>pet.action==='petBowl');await page.waitForFunction(()=>pet.action==='chew');
  await page.locator('[data-event=cancel]').click();
  await page.setViewportSize({width:390,height:844});await page.screenshot({path:path.join(shots,'mobile.png'),fullPage:true});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth));assert.deepEqual(errors,[]);
  const floating=await browser.newPage({viewport:{width:252,height:288}});
  await floating.addInitScript(()=>{
    window.doubleClickMs=500;
    window.testMessages=[];window.webkit={messageHandlers:{desktop:{postMessage(m){window.testMessages.push(m.kind)}}}};
  });
  await floating.goto(page.url());await floating.waitForFunction(()=>ready);
  const clickMs=await floating.evaluate(async()=>{
    const original=window.setTimeout;let delay;
    window.setTimeout=(fn,ms,...args)=>{delay=ms;return original(fn,ms,...args)};
    try{press={dragged:false};actor.onpointerup()}finally{window.setTimeout=original}
    return delay;
  });
  assert.equal(clickMs,260);await floating.waitForFunction(()=>pet.fed);
  await floating.evaluate(()=>{press={dragged:false};actor.onpointerup()});
  assert(await floating.evaluate(()=>window.testMessages.includes('toggle') && !pet.fed && pet.affinity===0),'native double-click after first animation starts');
  await floating.evaluate(()=>{
    document.body.classList.add('mini');
    showBoard({cards:[{id:'cli',turn:'1',project:'示例项目',state:'waiting',detail:'长命令参数'.repeat(30)}]});
    cardFeedback('cli','codex resume '+('很长的路径和会话说明 '.repeat(16)),true,true);
  });
  const [card,copy,folder,actorBox]=await Promise.all(['#miniCard','#miniResume','#miniFolder','canvas'].map(q=>floating.locator(q).boundingBox()));
  assert(Math.abs(copy.y-folder.y)<1 && copy.x+copy.width<=folder.x && card.y+card.height<=actorBox.y+1 && actorBox.y+actorBox.height<=289,JSON.stringify({card,copy,folder,actorBox}));
  await floating.screenshot({path:path.join(shots,'mini-cli.png')});
  const reachable=await floating.evaluate(require("./mini_reachability.js"));
  await floating.close();
  console.log(JSON.stringify({...result,shadowGap:gap,dragDelta:moved.x-stage.x,clickMs,reachable,errors}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
