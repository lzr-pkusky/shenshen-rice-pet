const $ = selector => document.querySelector(selector);
const bridge = window.webkit?.messageHandlers?.desktop;
const titles = {idle:'空手待机',walkR:'向右走',walkL:'向左走',wave:'挥手',happy:'空手欢呼',failed:'报错受惊',waiting:'举手等你',chew:'持续干饭',review:'检查工作',look:'跟随光标',take:'端起饭碗',coding:'电脑上工作',pauseBowl:'停筷等候',think:'抬眼思考',fullMeal:'吃大白饭',feed:'正在喂饭',workBite:'接你喂的一口',finish:'咽下收碗',waitingBowl:'抱碗等你',failedBowl:'扶稳饭碗',failedHold:'报错待处理',failedBowlHold:'持碗报错待处理',waitingHold:'安静等你',waitingBowlHold:'抱碗等你',sway:'轻摆鲸尾',hum:'小声哼歌',dance:'原地跳舞',nap:'蜷起来睡',wake:'睡醒起身',drag:'拎起',land:'落地回弹'};
Object.assign(titles,{reviewBowl:'持碗核对',petBowl:'抱碗笑眯眼',dragBowl:'抱碗拎起',landBowl:'护碗落地'});
const groups = {'招牌':['fullMeal','chew','happy','workBite'],'提醒':['failed','failedBowl','failedHold','failedBowlHold','waiting','waitingBowl'],'日常':['idle','sway','walkL','walkR','wave','hum','dance','nap','wake','look'],'工作':['think','coding','pauseBowl','review','reviewBowl','finish'],'拖动':['drag','land','dragBowl','landBowl']};
const captions={idle:'眨眨眼，尾巴轻轻晃。',feed:'接碗、扒两口，再把碗收好。',chew:'低头扒饭，抬眼慢嚼。',happy:'屈膝小跳，双臂举成 V 字，双脚向外展开。',failed:'吓了一跳，回头看看哪里出错。',waiting:'举起手，等你回应。',failedBowl:'先把碗扶稳，再看向你。',waitingBowl:'把筷子搁在碗沿，抱好饭碗等你回复。',workBite:'这口是你喂的。',think:'停一下，想一想。',review:'看一眼笔记本，点头勾掉核对项。',reviewBowl:'先停筷，逐项核对读到的内容。'};
Object.assign(captions,{petBowl:'抱紧银碗，被你摸得眯起眼睛笑。',dragBowl:'双手护住白饭，筷子收在碗边。',landBowl:'托稳饭碗，屈膝站好。',fullMeal:'接过银碗，扒饭、慢嚼，最后弯下腰把碗放好。',take:'双手接碗，把饭端到胸前。',coding:'捧起笔记本，专心处理工具任务。',pauseBowl:'把饭端稳，停筷等工具返回。',sway:'站稳脚跟，轻轻甩一下鲸尾。',hum:'轻声哼唱，跟着拍子换气。',dance:'脚步交替，转动肩膀。',nap:'侧身蜷起，安静睡一会儿。',wake:'揉揉眼睛，伸腰站起来。',walkL:'收起裙摆，向左迈步。',walkR:'收起裙摆，向右迈步。',wave:'抬手向你打个招呼。',drag:'衣领被拎起，双脚悬空轻晃。',land:'脚先着地，屈膝缓冲再站稳。',finish:'把碗缓缓放下，空手站好。',look:'在深深周围移动指针，改变她的视线。',failed:'听到报错，转过头来，收紧眉头。'});
let hostCards=[], hostKey='', shownId='', demoBoard=false, liveBoard=null;
let touring=false, tourAffinity=0;
const feedbacks=new Map();
let saved=0;
try{saved=Math.max(0,Number.parseInt(localStorage.getItem('shenshen.affinity.v1'),10)||0)}catch{}
let previousAffinity=saved;
function paintInfo(pet){
  $('#scrub').hidden=pet.mode!=='preview'||pet.action==='look';
  $('#state').textContent=titles[pet.action.replace(/Ack$/, 'Hold')]||pet.action;
  $('#caption').textContent=captions[pet.action]||({working:'陪你继续工作。',tool:'等工具返回。',stale:'等下一条工作进展。',waiting:'等你确认后再继续。',failed:'准备好时可以重试。',idle:'陪你待一会儿。',preview:'动作图鉴 · 循环预览'}[pet.mode]||'');
  const stateMap={working:pet.workEating?'token':'start',idle:'cancel',tool:'tool',review:'review',waiting:'waiting',failed:'failed'};
  for(const b of document.querySelectorAll('[data-event]')){
    const blocked=pet.mode==='waiting' && ['token','tool','review'].includes(b.dataset.event);
    b.disabled=blocked;b.title=blocked?'先点击「继续 / 重试」回应当前请求':'';
    const signal=pet.mode==='preview'?null:(pet.lastSignal||stateMap[pet.mode]);
    const selected=b.dataset.event===signal;
    b.classList.toggle('active',selected);b.setAttribute('aria-pressed',String(selected));
  }
  $('#affinity').textContent='好感 '+pet.affinity;
  if(!touring && previousAffinity!==pet.affinity){
    try{localStorage.setItem('shenshen.affinity.v1',String(pet.affinity))}catch{}
    if(bridge && pet.affinity>previousAffinity)bridge.postMessage({kind:'feedCredit'});previousAffinity=pet.affinity;
  }
  document.querySelectorAll('[data-clip]').forEach(b=>b.classList.toggle('active',b.dataset.clip===pet.action));
}
const pet=new Shenshen(ART.clips,saved,paintInfo);
const canvas=$('canvas'),ctx=canvas.getContext('2d');
let gaze=null,gazeUntil=0;
function pointAt(dx,dy,linger=1100){
  const distance=Math.hypot(dx,dy);
  if(distance<14 || (pet.action!=='look' && distance>190))return;
  const angle=(Math.atan2(dx,-dy)*180/Math.PI+360)%360;
  if(gaze===null || Math.abs(((angle-gaze*22.5+540)%360)-180)>15)gaze=Math.round(angle/22.5)%16;
  gazeUntil=performance.now()+linger;
}
window.pointAt=pointAt;
document.addEventListener('keydown',e=>{
  if(pet.action!=='look')return;
  const angles={ArrowUp:0,ArrowRight:4,ArrowDown:8,ArrowLeft:12};
  if(e.key in angles){gaze=angles[e.key];e.preventDefault()}
});
window.turnFromEdge=k=>{if(pet.mode==='idle' && ['walkR','walkL'].includes(pet.action) && ['walkR','walkL'].includes(k)){pet.action=k;paintInfo(pet)}};
let lastPointer=null;
document.addEventListener('pointermove',e=>{
  if(lastPointer && e.screenX===lastPointer.x && e.screenY===lastPointer.y)return;
  lastPointer={x:e.screenX,y:e.screenY};
  const r=$('#pet').getBoundingClientRect(),dx=e.clientX-(r.left+r.width/2),dy=e.clientY-(r.top+r.height*.42);
  if(pet.action==='look'||e.target.closest('.stage'))pointAt(dx,dy);
});
const sheets={}; let frozen=null,position=0; let ready=false,lastFrame=-1,raf=0,lastStep=0,lastPaint=0;
async function loadArt(){
  await Promise.all(ART.images.map((uri,i)=>new Promise((resolve,reject)=>{const img=new Image();img.onload=()=>{sheets[i]=img;resolve()};img.onerror=reject;img.src=uri})));
  // Materialize the shared-body gaze poses once, so the live draw path and
  // frame-by-frame preview both read an ordinary 192 × 208 cell.
  const source={...sheets}, canvases=new Map();
  for(const [frame,parent,l,t,r,b] of ART.patches){
    const [i,x,y]=ART.coords[frame],[pi,px,py]=ART.coords[parent];
    if(!canvases.has(i)){
      const sheet=document.createElement('canvas');sheet.width=source[i].width;sheet.height=source[i].height;
      sheet.getContext('2d').drawImage(source[i],0,0);canvases.set(i,sheet);
    }
    const target=canvases.get(i).getContext('2d');
    target.clearRect(x,y,192,208);target.drawImage(source[pi],px,py,192,208,x,y,192,208);
    target.clearRect(x+l,y+t,r-l,b-t);
    target.drawImage(source[i],x+l,y+t,r-l,b-t,x+l,y+t,r-l,b-t);
  }
  for(const [i,sheet] of canvases)sheets[i]=sheet;
  ready=true;draw(performance.now());
}
// A nonactivating WKWebView can throttle requestAnimationFrame. Reuse the
// native pointer timer when a visible floating pet misses a paint interval.
window.miniPulse=(dx,dy)=>{
  if(!ready || !document.body.classList.contains('mini'))return;
  if(dx!==undefined)pointAt(dx,dy);
  const now=performance.now();
  if(now-lastPaint>=95){cancelAnimationFrame(raf);draw(now)}
};
function draw(t){
  lastPaint=t;
  let frame=pet.tick(t);
  if(pet.mode==='preview'){
    const clip=ART.clips[pet.action];
    if(frozen!==null){position=frozen;frame=clip.frames[position]}
    else{
      let cursor=(t-pet.started)%clip.duration;
      position=0;
      while(position<clip.times.length-1 && cursor>=clip.times[position])cursor-=clip.times[position++];
    }
    $('#counter').textContent=(position+1)+' / '+clip.frames.length+' 帧';
  }
  if(pet.action==='look' || (pet.action==='idle' && gaze!==null && t<gazeUntil)){
    frame=ART.clips.look.frames[gaze??0];
  }
  const tracking=pet.action==='look'||(pet.action==='idle' && t<gazeUntil && gaze!==null);
  canvas.style.setProperty('--breath',tracking ? String(1+0.006*Math.sin(t/510)) : '1');
  if(frame!==lastFrame){
    const [sheet,x,y]=ART.coords[frame];
    ctx.clearRect(0,0,192,208);
    ctx.drawImage(sheets[sheet],x,y,192,208,0,0,192,208);
    lastFrame=frame;
  }
  if(bridge && document.body.classList.contains('mini') && pet.mode==='idle' && ['walkL','walkR'].includes(pet.action) && t-lastStep>65){
    bridge.postMessage({kind:'walk',x:pet.action==='walkL'?-2:2});lastStep=t;
  }
  raf=requestAnimationFrame(draw);
}
let scenario=[];
function clearBoardDemo(){
  if(!demoBoard)return;
  demoBoard=false;hostKey='';shownId='';feedbacks.clear();pet.resetSession();
  showBoard(liveBoard||{cards:[],connected:false});
}
function stopTour(){
  scenario.forEach(clearTimeout);scenario=[];$('#tour').textContent='播放验收流程';
  if(!touring)return;
  touring=false;pet.affinity=tourAffinity;pet.resetSession();clearBoardDemo();
  if(liveBoard){hostKey='';showBoard(liveBoard)}
}
function trigger(kind){
  stopTour();
  if(kind==='feed' && (pet.fed||pet.action==='finish'||pet.action==='take'))$('#note').textContent='等深深咽完这一口再喂。';
  if(demoBoard && !['feed','pet','drag','land'].includes(kind))clearBoardDemo();
  pet.event(kind);
}
const events={start:'开始思考',token:'生成中',review:'只读核对',tool:'执行工具',waiting:'等待用户',failed:'报错',resume:'继续 / 重试',done:'完成'};
function newButton(parent,text,key,value){
  const b=document.createElement('button');b.textContent=text;b.dataset[key]=value;parent.append(b);return b;
}
for(const [k,v] of Object.entries(events))newButton($('#events'),v,'event',k);
for(const [title,items] of Object.entries(groups)){
  const g=document.createElement('div'),l=document.createElement('label'),c=document.createElement('div');g.className='group';l.textContent=title;c.className='chips';g.append(l,c);
  for(const k of items)newButton(c,titles[k],'clip',k);
  $('#catalog').append(g);
}
$('#clipcount').textContent='逐帧预览 · 方向跟随';paintInfo(pet);
document.addEventListener('click',e=>{
  const b=e.target.closest('button');if(!b)return;
  if(b.dataset.event==='cancel'){returnToIdle();return}
  if(b.dataset.event)trigger(b.dataset.event);
  if(b.dataset.clip==='idle'){returnToIdle();return}
  if(b.dataset.clip){stopTour();clearBoardDemo();frozen=null;$('#pause').textContent='暂停';if(pet.mode!=='preview')previewBowl=pet.bowl?shownId:null;pet.preview(b.dataset.clip)}
});
function scrub(delta){
  const clip=ART.clips[pet.action];frozen=(position+delta+clip.frames.length)%clip.frames.length;
  position=frozen;$('#pause').textContent='播放';
}
$('#prev').onclick=()=>scrub(-1);$('#next').onclick=()=>scrub(1);
$('#pause').onclick=()=>{
  if(frozen===null){scrub(0);return}
  pet.started=performance.now()-ART.clips[pet.action].times.slice(0,frozen).reduce((sum,n)=>sum+n,0);
  frozen=null;$('#pause').textContent='暂停';
};
$('#tour').onclick=()=>{
  if(touring){stopTour();return}
  clearBoardDemo();frozen=null;tourAffinity=pet.affinity;touring=true;pet.resetSession();
  const steps=[[0,'start'],[650,'review'],[1900,'tool'],[2900,'token'],[5350,'feed'],[7370,'pet'],[8470,'tool'],[9750,'review'],[11250,'resume'],
    [12400,'waiting'],[14700,'resume'],[16300,'failed'],[18500,'resume'],[19800,'done']];
  $('#tour').textContent='停止演示';
  scenario=steps.map(([ms,k])=>setTimeout(()=>pet.event(k),ms));
  scenario.push(setTimeout(()=>{pet.preview('happy')},21400),setTimeout(showExample,23200),setTimeout(stopTour,29700));
};
const actor=$('#pet');let press=null,pendingClick=0,firstNativeClick=null;
window.petAtPoint=(x,y)=>{
  if(document.body.classList.contains('mini') && actor.contains(document.elementFromPoint(x,y)))trigger('pet');
};
actor.oncontextmenu=e=>{if(bridge && document.body.classList.contains('mini')){e.preventDefault();trigger('pet')}};
actor.onpointerdown=e=>{if(e.button!==0 || e.ctrlKey)return;actor.classList.remove('returning');press={x:e.screenX,y:e.screenY,totalX:0,totalY:0,dragged:false};actor.setPointerCapture(e.pointerId)};
actor.onpointermove=e=>{
  if(!press)return;
  const dx=e.screenX-press.x,dy=e.screenY-press.y;
  if(!press.dragged && Math.hypot(dx,dy)>6){press.dragged=true;clearTimeout(pendingClick);pendingClick=0;firstNativeClick=null;stopTour();pet.event('drag')}
  if(press.dragged){if(bridge&&document.body.classList.contains('mini'))bridge.postMessage({kind:'drag',x:dx,y:dy});if(!bridge || !document.body.classList.contains('mini')){
      const stage=$('.stage').getBoundingClientRect(),r=actor.getBoundingClientRect();
      press.totalX+=Math.max(stage.left-r.left,Math.min(dx,stage.right-r.right));
      press.totalY+=Math.max(stage.top-r.top,Math.min(dy,stage.bottom-r.bottom));
      actor.parentElement.style.setProperty('--shadow-alpha',String(Math.max(.18,1+Math.min(0,press.totalY)/85)));
      actor.style.setProperty('--drag-x',press.totalX+'px');actor.style.setProperty('--drag-y',press.totalY+'px');
    }
    press.x=e.screenX;press.y=e.screenY}
};
actor.onpointerup=()=>{
  actor.parentElement.style.removeProperty('--shadow-alpha');
  if(!press)return;const dragged=press.dragged;press=null;
  if(dragged){actor.classList.add('returning');actor.style.removeProperty('--drag-x');actor.style.removeProperty('--drag-y');pet.event('land');return}
  if(!bridge){trigger('feed');return}
  const now=performance.now(), interval=window.doubleClickMs || 260;
  if(firstNativeClick && now-firstNativeClick.at<=interval){
    clearTimeout(pendingClick);pendingClick=0;
    const prior=firstNativeClick;firstNativeClick=null;
    // The first tap may already be animating. Withdraw only that tap, never
    // override a more recent task, reminder or independently earned credit.
    if(prior.played && prior.key===hostKey && prior.played===pet.action && prior.started===pet.started){
      pet.fed=false;pet.bowl=prior.bowl;pet.settle();
    }
    bridge.postMessage({kind:'toggle'});return;
  }
  const click={at:now};firstNativeClick=click;
  pendingClick=setTimeout(()=>{
    pendingClick=0;
    const before=pet.action,wasFeeding=pet.fed;
    click.bowl=pet.bowl;click.key=hostKey;trigger('feed');
    if(!wasFeeding && before!==pet.action && (pet.fed || pet.action.endsWith('Ack'))){
      click.played=pet.action;click.started=pet.started;
    }
  },Math.min(interval,260));
};
actor.onpointercancel=()=>{actor.parentElement.style.removeProperty('--shadow-alpha');actor.style.removeProperty('--drag-x');actor.style.removeProperty('--drag-y');if(press?.dragged)pet.event('land');press=null};
actor.onclick=e=>{if(e.detail===0)trigger('feed')};
document.addEventListener('keydown',e=>{if(e.code==='Space' && (e.target===document.body||e.target===actor)){e.preventDefault();trigger('pet')}});
window.receiveHost=event=>{stopTour();pet.event(event)};
const stateText={waiting:'待回应',failed:'报错',stale:'久无更新',token:'生成中',review:'只读核对',tool:'工具执行',start:'开始思考',resume:'继续工作',done:'已完成',cancel:'已取消'};
function stats(c){
  const secs=c.elapsed??0;
  return Math.floor(secs/60)+'分'+String(secs%60).padStart(2,'0')+'秒 · '+(c.tokens?c.tokens.toLocaleString()+' tokens':'用量待上报')+(c.pressure==null?'':' · 上下文 '+c.pressure+'%');
}
function cardFeedback(id,message,folder=false,resume=false){
  const c=hostCards.find(c=>c.id===id);
  if(!c)return;
  feedbacks.set(id,{turn:c.turn,message,folder,resume});
  paintFeedback(c);
}
function paintFeedback(c){
  const f=feedbacks.get(c.id),valid=f?.turn===c.turn;
  const message=valid?f.message:'',folder=valid && f.folder;
  const entry=[...$('#queue').children].find(el=>el.dataset.id===c.id);
  if(entry){
    entry.querySelector('[role=status]').textContent=message;
    entry.querySelector('[data-folder]').hidden=!folder;
    entry.querySelector('[data-resume]').hidden=!(valid && f.resume);
    entry.querySelector('[data-copy]').textContent=message==='已复制'?'已复制':'复制错误';
  }
  if(hostCards[0]?.id===c.id){
    $('#miniFeedback').textContent=message;$('#miniFolder').hidden=!folder;$('#miniResume').hidden=!(valid && f.resume);
  }
}
async function hostAction(kind,id){
  const c=hostCards.find(x=>x.id===id);if(!c)return;
  if(bridge && !demoBoard){bridge.postMessage({kind,id,state:c.state,turn:c.turn});return}
  if(kind==='copyError'){
    try{await navigator.clipboard.writeText(c.error);cardFeedback(id,'已复制')}
    catch{cardFeedback(id,'可选中复制：'+c.error)}
  }else if(kind==='openChat')cardFeedback(id,'示例会话 · '+c.project+' · '+c.detail);
}
const dismissible=c=>bridge && !demoBoard && ['stale','waiting','failed'].includes(c.state);
function showBoard(board){
  hostCards=board.cards||[];
  const c=hostCards[0];
  const sample=$('[data-demo=queue]');
  if(sample){sample.classList.toggle('active',demoBoard);sample.setAttribute('aria-pressed',String(demoBoard))}
  $('#connection').textContent=demoBoard?'模拟会话':board.connected?'已连接本机 Codex 日志':bridge?'未连接本机日志':'本地验收';
  $('#sessions').hidden=!c;$('#miniCard').hidden=!c;
  if(c){
    const count=hostCards.filter(t=>['waiting','failed','stale'].includes(t.state)).length;
    $('#miniOpen').textContent=(count>1?count+' 条提醒 · ':'')+c.project+' · '+(c.detail||stateText[c.state]);
    $('#miniStats').textContent=stats(c);$('#miniDismiss').hidden=!dismissible(c);
  }
  const queue=$('#queue');
  const ids=new Set(hostCards.map(c=>c.id));
  for(const el of [...queue.children])if(!ids.has(el.dataset.id)){feedbacks.delete(el.dataset.id);el.remove()}
  hostCards.forEach((c,index)=>{
    let el=[...queue.children].find(a=>a.dataset.id===c.id);
    if(!el){
      el=document.createElement('article');el.dataset.id=c.id;
      for(const tag of ['strong','small','small'])el.append(document.createElement(tag));
      for(const [kind,label] of [['openChat','打开会话'],['copyError','复制错误'],['dismissAlert','收起提醒'],['openProject','打开项目目录'],['copyResume','复制命令']]){
        const b=document.createElement('button');b.textContent=label;if(kind==='openProject')b.dataset.folder='';if(kind==='copyResume')b.dataset.resume='';if(kind==='copyError')b.dataset.copy='';b.onclick=()=>hostAction(kind,c.id);el.append(b);
      }
      const status=document.createElement('small');status.setAttribute('role','status');el.append(status);
    }
    if(queue.children[index]!==el)queue.insertBefore(el,queue.children[index]||null);
    const [label,detail,time,open,copy,dismiss]=el.children;
    label.textContent=c.project+' · '+(c.agent||c.id.slice(0,8))+' · '+(stateText[c.state]||c.state);
    detail.textContent=c.detail||'';time.textContent=stats(c);
    copy.hidden=!c.error;dismiss.hidden=!dismissible(c);paintFeedback(c);open.title='切回对应的 Codex 会话';
  });
  const key=c?[c.id,c.turn,c.state].join('/'):'';
  if(key!==hostKey){
    manualIdle=false;
    if(c){if(shownId!==JSON.stringify([c.id,c.turn]))pet.resetSession();if(pet.mode==='waiting' && ['tool','review','token'].includes(c.state))pet.event('resume');pet.event(c.state)}
    else if(hostKey)pet.event('cancel');
    hostKey=key;shownId=c?JSON.stringify([c.id,c.turn]):'';
  }
}
$('#miniOpen').onclick=()=>{if(hostCards[0])hostAction('openChat',hostCards[0].id)};
$('#miniDismiss').onclick=()=>{if(hostCards[0])hostAction('dismissAlert',hostCards[0].id)};
$('#miniResume').onclick=()=>{if(hostCards[0])hostAction('copyResume',hostCards[0].id)};
$('#miniFolder').onclick=()=>{if(hostCards[0])hostAction('openProject',hostCards[0].id)};
window.receiveBoard=board=>{liveBoard=board;if(!touring && !demoBoard)showBoard(board)};
function showExample(){
  demoBoard=true;showBoard({cards:[
    {id:'demo-a',project:'图谱分析',turn:'a',state:'waiting',detail:'等待命令审批 · pytest -q',elapsed:83,tokens:1932,pressure:18},
    {id:'demo-b',project:'数据清洗',agent:'校验',turn:'b',state:'failed',detail:'测试退出码 1',error:'pytest · 退出码 1',elapsed:46,tokens:711}
  ],connected:false});
}
const sample=newButton($('#events'),'双会话示例','demo','queue');
sample.setAttribute('aria-pressed','false');
sample.onclick=()=>{const active=demoBoard;stopTour();if(active)clearBoardDemo();else showExample()};
let previewBowl=null,manualIdle=false;
function returnToIdle(){
  if(pet.mode!=='preview')previewBowl=pet.bowl?shownId:null;
  stopTour();clearBoardDemo();manualIdle=true;frozen=null;gazeUntil=0;
  $('#pause').textContent='暂停';pet.resetSession();
}
window.setNativeLayout=mini=>{
  if(mini && (pet.mode==='preview'||manualIdle||touring||demoBoard)){
    const held=previewBowl;stopTour();clearBoardDemo();pet.resetSession();
    frozen=null;gazeUntil=0;$('#pause').textContent='暂停';
    const board=liveBoard||{cards:[],connected:false},c=board.cards[0];
    shownId=c?JSON.stringify([c.id,c.turn]):'';pet.bowl=Boolean(c && held===shownId);
    hostKey='';showBoard(board);previewBowl=null;manualIdle=false;
  }
  document.body.classList.toggle('mini',mini);$('#float').hidden=!bridge;};
window.setNativeStatus=msg=>{$('#connection').textContent=msg};
window.syncAffinity=(n,earned=false)=>{
  if(!Number.isSafeInteger(n)||n<0)return;
  if(touring){tourAffinity=n;previousAffinity=n;return}
  const milestone=earned && Math.floor(n/5)>Math.floor(pet.affinity/5);
  previousAffinity=pet.affinity=n;
  if(milestone)pet.celebrate=true;
  paintInfo(pet);
};
$('#float').onclick=()=>bridge?.postMessage({kind:'toggle'});
if(bridge){window.setNativeLayout(true);bridge.postMessage({kind:'ready'})}
loadArt().catch(()=>{$('#note').textContent='动画加载失败，请重新打开本文件。'});
