const dailyCycles={walkR:4,walkL:4,sway:2,hum:2,dance:3};
class Shenshen {
  constructor(clips,affinity,notify) {
    this.clips=clips;this.affinity=affinity;this.notify=notify;
    this.time=0;this.started=0;this.idleSince=0;this.lastIdle='';
    this.mode='idle';this.bowl=false;this.fed=false;this.workEating=false;
    this.celebrate=false;this.alertSince=0;this.play('idle');
  }
  play(action) {
    this.action=action;this.started=this.time;this.notify?.(this);
  }
  resetSession() {
    this.mode='idle';this.bowl=false;this.fed=false;this.workEating=false;
    this.celebrate=false;this.lastSignal=null;this.idleSince=this.time;this.play('idle');
  }
  settle() {
    if(['waiting','failed'].includes(this.mode)) {
      this.alertSince=this.time;
      this.play(this.mode+(this.bowl?'BowlHold':'Hold'));
    } else if(this.mode==='working') {
      if(this.workEating && !this.bowl){this.bowl=true;this.play('take')}
      else this.play(this.workEating?'chew':this.bowl?'pauseBowl':'think');
    } else if(this.mode==='review' || this.mode==='tool' || this.mode==='stale') {
      if(this.mode==='review')this.play(this.bowl?'reviewBowl':'review');
      else this.play(this.bowl?'pauseBowl':this.mode==='tool'?'coding':'think');
    } else if(this.bowl) {
      this.play('finish');
    } else {
      this.mode='idle';this.idleSince=this.time;this.play('idle');
    }
  }
  event(kind) {
    if(this.mode==='preview' && ['pet','feed','drag'].includes(kind)){
      this.mode='idle';this.bowl=false;this.settle();
    }
    if(kind==='feed' || kind==='pet'){
      if(['waiting','failed'].includes(this.mode)){
        this.play(this.mode+(this.bowl?'BowlAck':'Ack'));return;
      }
      if(this.fed || ['happy','finish','take'].includes(this.action))return;
      if(kind==='pet'){this.play(this.bowl?'petBowl':'wave');return}
      this.fed=true;
      const wasHolding=this.bowl;this.bowl=true;
      this.play(wasHolding?'workBite':'feed');return;
    }
    if(['start','resume','review','tool','token','done','cancel','waiting','failed','stale'].includes(kind) && !(this.mode==='waiting' && ['review','tool','token'].includes(kind)))this.lastSignal=kind;
    if(kind==='waiting' || kind==='failed'){
      if(this.mode!==kind){
        this.mode=kind;this.fed=false;this.workEating=false;
        this.play(kind+(this.bowl?'Bowl':''));
      }
      return;
    }
    if(kind==='drag' || kind==='land'){
      this.fed=false;this.play(kind+(this.bowl?'Bowl':''));return;
    }
    if(kind==='start'||kind==='resume'||kind==='token'){
      if(kind==='token' && this.mode==='waiting')return;
      this.mode='working';this.workEating=kind==='token' || (kind==='resume' && this.bowl);
      if(this.fed || ['happy','finish','take'].includes(this.action))return;
      if(this.workEating && this.action==='chew')return;
      this.settle();return;
    }
    if(kind==='review'||kind==='tool'||kind==='stale'){
      if(this.mode==='waiting' && ['tool','review'].includes(kind))return;
      this.mode=kind;this.workEating=false;
      if(!this.fed&&!['happy','take','finish'].includes(this.action))this.settle();
    } else if(kind==='done'||kind==='cancel'){
      this.mode='idle';this.workEating=false;
      if(kind==='cancel')this.fed=false;
      if(!this.fed && !['happy','finish'].includes(this.action))this.settle();
    }
  }
  preview(action) {
    this.mode='preview';this.bowl=this.workEating=this.fed=false;this.play(action);
  }
  tick(now) {
    this.time=now;const elapsed=now-this.started;
    if(this.celebrate && this.mode==='idle' && this.action==='idle' && !this.fed){
      this.celebrate=false;this.play('happy');
      return this.clips.happy.frames[0];
    }
    const cycles=this.mode==='idle' ? (dailyCycles[this.action]??1) : 1;
    if(this.mode!=='preview' && elapsed>=this.clips[this.action].duration*cycles) {
      if(this.fed && ['feed','workBite'].includes(this.action)){
        this.fed=false;this.affinity++;
        if(this.affinity%5===0){this.celebrate=true;this.play('finish')}else this.settle();
      } else if(this.action==='finish'){
        this.bowl=false;
        if(this.celebrate){this.celebrate=false;this.play('happy')}else this.settle();
      } else if(this.action.endsWith('Ack') || ['waiting','failed','waitingBowl','failedBowl','happy','take','land','landBowl','petBowl','wave'].includes(this.action)){
        this.settle();
      } else if(this.mode==='waiting' && this.action.endsWith('Hold') && now-this.alertSince>15000){
        this.play('waiting'+(this.bowl?'Bowl':''));
      } else if(this.mode==='idle' && this.action==='idle' && now-this.idleSince>8500){
        const options=['sway','hum','dance','nap','walkR','walkL'].filter(k=>k!==this.lastIdle);
        this.lastIdle=options[Math.floor(Math.random()*options.length)];this.play(this.lastIdle);
      } else if(this.mode==='idle' && this.action==='nap')this.play('wake');
      else if(this.mode==='idle' && !['idle','drag','dragBowl'].includes(this.action))this.settle();
    }
    const c=this.clips[this.action];return this.frame(c,now-this.started,this.mode==='preview'||c.loop||(this.mode==='idle' && Boolean(dailyCycles[this.action])));
  }
  frame(clip,elapsed,loop){
    let t=loop?Math.max(0,elapsed)%clip.duration:Math.min(Math.max(0,elapsed),clip.duration-1);
    for(let i=0;i<clip.times.length;i++){if(t<clip.times[i])return clip.frames[i];t-=clip.times[i]}
    return clip.frames.at(-1);
  }
}
