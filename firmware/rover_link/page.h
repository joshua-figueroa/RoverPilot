// Generated from page.html by build_page.sh. Do not edit.
#pragma once
const char PAGE[] = R"HTML(<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,viewport-fit=cover">
<title>RoverPilot</title>
<style>
*{box-sizing:border-box;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none;-webkit-tap-highlight-color:transparent}
html,body{margin:0;height:100%;overflow:hidden;overscroll-behavior:none;touch-action:none;background:#14171a;color:#eef1f3;font:600 17px system-ui,sans-serif}
#app{--w:100vw;--h:100vh;--side:max(20px,env(safe-area-inset-left),env(safe-area-inset-right));--short:var(--h);position:fixed;top:0;left:0;width:var(--w);height:var(--h)}
@supports(height:100dvh){#app{--w:100dvw;--h:100dvh}}
/* Rotate the controls when Safari cannot lock landscape. */
@media(orientation:portrait){
#app{--side:max(20px,env(safe-area-inset-top),env(safe-area-inset-bottom));--short:var(--w);width:var(--h);height:var(--w);left:100%;transform-origin:0 0;transform:rotate(90deg)}
}
#video{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;pointer-events:none}
#video:not([src]){display:none}

#top{position:absolute;top:12px;left:var(--side);right:var(--side);display:grid;grid-template-columns:1fr auto 1fr;gap:12px;align-items:start}
#speeds{justify-self:start;display:grid;grid-template-columns:repeat(3,58px);border:2px solid #4a545b;border-radius:12px;overflow:hidden;background:#14171acc}
#status{display:flex;align-items:center;justify-content:center;gap:10px;min-height:44px;padding:6px 14px;border-radius:12px;background:#14171acc;text-align:center}
#status i{flex:none;width:12px;height:12px;border-radius:50%;background:#e5484d}
.ok #status i{background:#3dd68c}
.wait #status i{background:#ffb224}
button{border:0;color:#eef1f3;font:inherit;touch-action:none}
#speeds button{height:46px;background:none}
#speeds button[aria-pressed=true]{background:#eef1f3;color:#14171a}
#stop{justify-self:end;width:min(100%,178px);height:56px;border-radius:12px;background:#d13438;color:#fff;font-size:22px;font-weight:700}
#stop:active{background:#a8272b}

#honk{position:absolute;bottom:22px;left:50%;transform:translateX(-50%);display:flex;align-items:center;justify-content:center;gap:7px;height:50px;padding:0 16px;border-radius:25px;background:#ffce63;color:#231d10;font-weight:750}
#honk[aria-pressed=true]{background:#fff1be;box-shadow:0 0 0 4px #ffce6366}
#honk:disabled{opacity:.55}
.pad{position:absolute;bottom:16px;width:min(calc(var(--short) - 104px),220px,calc(50% - var(--side) - 70px));aspect-ratio:1;border-radius:50%;background:#1f242899;border:2px solid #6b767e;touch-action:none}
#pan{left:var(--side)}
#drive{right:var(--side)}
.pad:before{content:"";position:absolute;background:#6b767e;border-radius:2px}
#drive:before{left:calc(50% - 2px);top:12%;bottom:12%;width:4px}
#drive{background:linear-gradient(#6b767e,#6b767e) center/76% 4px no-repeat,#1f242899}
#pan:before{top:calc(50% - 2px);left:12%;right:12%;height:4px}
.knob{position:absolute;left:50%;top:50%;width:36%;aspect-ratio:1;margin:-18%;border-radius:50%;background:#8b969e;pointer-events:none}
.ok .knob{background:#eef1f3}
</style></head>
<body class="wait"><div id="app">
<img id="video" alt="">
<div id="top">
<div id="speeds" role="group" aria-label="Speed"><button data-speed="40">Slow</button><button data-speed="70" aria-pressed="true">Mid</button><button data-speed="100">Fast</button></div>
<div id="status" role="status"><i></i><span id="text">Connecting</span></div>
<button id="stop">STOP</button>
</div>
<button id="honk" aria-pressed="false" disabled>
<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 9h5l6-5v16l-6-5H3zM17 9q3 3 0 6M20 6q5 6 0 12"/></svg>HONK</button>
<div class="pad" id="pan" aria-label="Camera pan"><div class="knob"></div></div>
<div class="pad" id="drive" aria-label="Drive and steer"><div class="knob"></div></div>
</div>
<script>
const $=id=>document.getElementById(id);
const SEND_MS=50,LATE_MS=300,MAX_WAITING=4,VIDEO_LOST_MS=1000;
const portrait=matchMedia('(orientation:portrait)');
let ws,speed=70,blocked=false,waiting=0,lastOk=0,busy=false,lastFrame=0;

let pendingPan=null;
function stick(id,isDrive){
  const pad=$(id),knob=pad.firstElementChild;
  const self={x:0,y:0,finger:null,center(){
    self.finger=null;
    if(isDrive){self.x=self.y=0;knob.style.transform=''}
  }};
  function axis(v){
    const dead=.12;
    return Math.sign(v)*Math.max(0,Math.abs(v)-dead)/(1-dead);
  }
  function move(e){
    const r=pad.getBoundingClientRect(),reach=r.width*.32;
    const sx=e.clientX-r.left-r.width/2,sy=e.clientY-r.top-r.height/2;
    const x=(portrait.matches?sy:sx)/reach;
    const y=isDrive?(portrait.matches?sx:-sy)/reach:0;
    const scale=Math.max(1,Math.hypot(x,y));
    self.x=axis(x/scale);
    self.y=axis(y/scale);
    knob.style.transform='translate('+x/scale*reach+'px,'+(-y/scale*reach)+'px)';
    if(!isDrive)pendingPan=Math.round(self.x*60);
  }
  function release(e){if(e.pointerId!==self.finger)return;self.center();if(!held())blocked=false}
  pad.addEventListener('pointerdown',e=>{if(self.finger!==null)return;self.finger=e.pointerId;pad.setPointerCapture(e.pointerId);move(e)});
  pad.addEventListener('pointermove',e=>{if(e.pointerId===self.finger)move(e)});
  for(const n of['pointerup','pointercancel','lostpointercapture'])pad.addEventListener(n,release);
  return self;
}
const drive=stick('drive',true),pan=stick('pan',false);
const held=()=>drive.finger!==null||pan.finger!==null;

function show(state,text){document.body.className=state;if($('text').textContent!==text)$('text').textContent=text}
function center(){drive.center();pan.center()}
function send(text){if(ws&&ws.readyState===1){ws.send(text);waiting++}}
function cancelPan(){pendingPan=null}
const horn=$('honk');
let hornFinger=null,nextPulse=0;
function releaseHorn(){
  hornFinger=null;
  horn.setAttribute('aria-pressed','false');
}
function pulse(){
  if(hornFinger===null||performance.now()<nextPulse||waiting>=MAX_WAITING-1)return;
  send('H');
  nextPulse=performance.now()+150;
}
horn.addEventListener('pointerdown',e=>{
  if(horn.disabled||hornFinger!==null||e.button!==0)return;
  hornFinger=e.pointerId;
  horn.setPointerCapture(e.pointerId);
  horn.setAttribute('aria-pressed','true');
  nextPulse=0;
  pulse();
});
for(const n of ['pointerup','pointercancel','lostpointercapture'])
  horn.addEventListener(n,e=>{if(e.pointerId===hornFinger)releaseHorn()});
function halt(){releaseHorn();cancelPan();center();blocked=false;send('S')}

function connect(){
  releaseHorn();horn.disabled=true;
  cancelPan();
  if(document.hidden)return;
  const s=ws=new WebSocket('ws://'+location.host+'/ws');
  waiting=0;lastOk=performance.now();
  s.onopen=()=>{if(s===ws){waiting=0;lastOk=performance.now()}};
  s.onmessage=e=>{if(s!==ws)return;waiting=Math.max(0,waiting-1);busy=e.data==='busy';lastOk=performance.now()};
  s.onclose=()=>{if(s!==ws)return;releaseHorn();horn.disabled=true;ws=null;blocked=held();setTimeout(()=>{if(!ws)connect()},500)};
}

// Bound unacknowledged commands to prevent delayed motion.
setInterval(()=>{
  if(document.hidden)return;
  const retry=()=>{const old=ws;ws=null;old.close();connect()};
  if(!ws||ws.readyState!==1){show('wait','Connecting');if(ws&&performance.now()-lastOk>4000)retry();return}
  const late=performance.now()-lastOk>LATE_MS;
  if(late&&held())blocked=true;
  if(lastFrame&&performance.now()-lastFrame>VIDEO_LOST_MS){lastFrame=0;if(held())blocked=true}
  if(performance.now()-lastOk>2000){retry();return}
  if(busy)show('wait','Another phone is driving');
  else if(late)show('wait','Weak connection');
  else if(blocked)show('wait','Let go of both joysticks to continue');
  else show('ok',lastFrame?'Connected':'Connected, no video');
  horn.disabled=late||busy||blocked;
  if(horn.disabled)releaseHorn();
  if(late||busy||blocked||!lastFrame)cancelPan();
  if(waiting>=MAX_WAITING)return;
  const k=blocked?0:speed;
  send('D '+(Math.round(drive.y*k)||0)+' '+(Math.round(drive.x*k)||0));
  if(pendingPan!==null&&waiting<MAX_WAITING){
    send('P '+pendingPan);
    pendingPan=null;
  }
  pulse();
},SEND_MS);

// One frame in flight keeps latency bounded on slow links.
async function watch(){
  const video=$('video'),wait=ms=>new Promise(r=>setTimeout(r,ms));
  let shown;
  for(;;){
    if(document.hidden){lastFrame=0;await wait(200);continue}
    const abort=new AbortController(),timer=setTimeout(()=>abort.abort(),1500);
    try{
      const reply=await fetch('http://'+location.hostname+':81/frame',{signal:abort.signal,cache:'no-store'});
      if(!reply.ok)throw 0;
      const next=URL.createObjectURL(await reply.blob());
      video.src=next;
      await video.decode();
      if(shown)URL.revokeObjectURL(shown);
      shown=next;
      lastFrame=performance.now();
    }catch{await wait(500)}
    clearTimeout(timer);
  }
}

$('stop').addEventListener('pointerdown',halt);
for(const b of document.querySelectorAll('#speeds button'))b.addEventListener('pointerdown',()=>{
  speed=+b.dataset.speed;
  for(const o of document.querySelectorAll('#speeds button'))o.setAttribute('aria-pressed',o===b);
});
portrait.addEventListener('change',halt);
document.addEventListener('contextmenu',e=>e.preventDefault());
document.addEventListener('visibilitychange',()=>{if(document.hidden)halt();else if(!ws)connect()});
addEventListener('pagehide',halt);addEventListener('blur',halt);
connect();
watch();
</script></body></html>
)HTML";
