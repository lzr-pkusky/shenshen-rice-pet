// Executed inside the packaged mini page. Drive the same events as native controls.
function verifyMiniReachability(){
  const seen=new Set(['idle']);
  const previous=pet.notify;
  pet.notify=p=>{seen.add(p.action);previous(p)};
  const check=(condition,message)=>{if(!condition)throw Error(message)};
  const end=()=>pet.tick(pet.started+ART.clips[pet.action].duration+1);
  const right=()=>actor.dispatchEvent(new MouseEvent('contextmenu',{button:2,bubbles:true,cancelable:true}));
  const board=state=>receiveBoard({connected:true,cards:state?[{id:'test',turn:'turn',project:'fixture',state}]:[]});
  const click=sel=>document.querySelector(sel).click();
  const originalRandom=Math.random;
  try{
    setNativeLayout(true);board(null);pet.resetSession();
    right();check(pet.action==='wave'&&!pet.fed,'right-click pets without feeding');end();
    trigger('drag');trigger('land');end();
    trigger('feed');end();end();
    board('review');board('tool');board('start');board('token');end();right();
    check(pet.action==='petBowl','right-click pets while holding bowl');end();
    trigger('drag');trigger('land');end();
    trigger('feed');end();board('tool');board('review');
    for(const state of ['waiting','failed']){
      board(state);end();right();end();board('resume');
    }
    board(null);end();
    for(const state of ['waiting','failed']){
      board(state);end();right();end();board(null);
    }
    pet.affinity=4;trigger('feed');end();end();end();
    board('stale');board(null);
    setNativeLayout(false);click('[data-clip=look]');setNativeLayout(true);
    check(pet.mode==='idle'&&pet.action==='idle','leaving gaze gallery restores idle');
    for(const button of ['[data-clip=idle]','[data-event=cancel]']){
      click('[data-clip=dance]');click(button);check(pet.mode==='idle','idle button exits preview');
    }
    board('token');end();board('waiting');setNativeLayout(false);click('[data-clip=dance]');setNativeLayout(true);
    check(pet.action==='waitingBowl','restore live alert and held bowl with unchanged card');board(null);end();
    pointAt(95,0);cancelAnimationFrame(raf);draw(performance.now());
    check(lastFrame===ART.clips.look.frames[gaze],'mini renders directional gaze');seen.add('look');
    const deadline=gazeUntil;cancelAnimationFrame(raf);lastPaint=performance.now()-200;miniPulse();check(performance.now()-lastPaint<90&&gazeUntil===deadline,'mini fallback repaints without cursor movement');pointAt(550,0);check(gazeUntil===deadline,'distant pointer ignored');
    for(const key of ['walkL','walkR','dance','sway','hum','nap']){
      const choices=['sway','hum','dance','nap','walkR','walkL'].filter(k=>k!==pet.lastIdle);
      Math.random=()=>(choices.indexOf(key)+.5)/choices.length;
      pet.tick(pet.idleSince+8501);check(pet.action===key,'daily activity '+key);
      const start=pet.started,clip=ART.clips[key];
      if(key==='nap'){end();check(pet.action==='wake','nap wakes');end();continue}
      const cycles={walkL:4,walkR:4,sway:2,hum:2,dance:3}[key];
      const second=pet.tick(start+clip.duration+1);
      check(second===clip.frames[0]&&pet.action===key,'second cycle plays '+key);
      if(key.startsWith('walk')){
        turnFromEdge(key==='walkL'?'walkR':'walkL');
        check(pet.started===start&&pet.action!==key,'edge reversal retains phase and deadline');
      }
      pet.tick(start+cycles*clip.duration-1);check(pet.action!=='idle','full dwell '+key);
      pet.tick(start+cycles*clip.duration+1);check(pet.action==='idle','daily ends on time '+key);
    }
    const expected=Object.keys(ART.clips).filter(k=>k!=='fullMeal');
    check(expected.length===38 && expected.every(k=>seen.has(k)),'unreached: '+expected.filter(k=>!seen.has(k)));
    return expected.length;
  } finally{
    Math.random=originalRandom;pet.notify=previous;pet.time=performance.now();pet.resetSession();
  }
}
module.exports=verifyMiniReachability;
