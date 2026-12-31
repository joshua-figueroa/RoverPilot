// Generated from page.html by build_page.sh. Do not edit.
#pragma once
const char PAGE[] = R"HTML(<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,viewport-fit=cover">
<title>RoverPilot</title>
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="RoverPilot">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<style>
*{box-sizing:border-box;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none;-webkit-tap-highlight-color:transparent}
html,body{margin:0;height:100%;overflow:hidden;overscroll-behavior:none;touch-action:none;background:#14171a;color:#eef1f3;font:600 17px system-ui,sans-serif}
[hidden]{display:none!important}
#app{--w:100vw;--h:100vh;--low:max(16px,env(safe-area-inset-bottom));--side:max(20px,env(safe-area-inset-left),env(safe-area-inset-right));--short:var(--h);--long:var(--w);--pad:min(calc(var(--short) - 104px),210px,calc(var(--long)/2 - var(--side) - 114px));position:fixed;top:0;left:0;width:var(--w);height:var(--h)}
@supports(height:100dvh){#app{--w:100dvw;--h:100dvh}}
/* Rotate the controls when Safari cannot lock landscape. */
@media(orientation:portrait){
#app{--side:max(20px,env(safe-area-inset-top),env(safe-area-inset-bottom));--low:16px;--short:var(--w);--long:var(--h);width:var(--h);height:var(--w);left:100%;transform-origin:0 0;transform:rotate(90deg)}
}
#video{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;pointer-events:none}

#top{position:absolute;top:12px;left:var(--side);right:var(--side);display:grid;grid-template-columns:1fr auto 1fr;gap:12px;align-items:start}
#speeds{justify-self:start;display:grid;grid-template-columns:repeat(3,58px);border:2px solid #4a545b;border-radius:12px;overflow:hidden;background:#14171acc}
#status{display:flex;align-items:center;justify-content:center;gap:10px;min-height:44px;padding:6px 14px;border-radius:12px;background:#14171acc;text-align:center}
#status i{flex:none;width:12px;height:12px;border-radius:50%;background:#e5484d}
.ok #status i{background:#3dd68c}
.wait #status i{background:#ffb224}
button{border:0;color:#eef1f3;font:inherit;touch-action:none}
#speeds button{height:46px;background:none}
#speeds button[aria-pressed=true]{background:#eef1f3;color:#14171a}
#exit{justify-self:end;display:grid;place-items:center;width:50px;height:50px;border:2px solid #4a545b;border-radius:12px;background:#14171acc}

#middle{position:absolute;bottom:var(--low);left:calc(var(--side) + var(--pad) + 16px);right:calc(var(--side) + var(--pad) + 16px);display:grid;grid-template-columns:repeat(2,minmax(0,110px));justify-content:center;gap:12px}
#middle button{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;height:54px;border-radius:14px;font-size:13px;font-weight:750}
#middle button:disabled{opacity:.55}
#honk{background:#ffce63;color:#231d10}
#honk[aria-pressed=true]{background:#fff1be;box-shadow:0 0 0 4px #ffce6366}
#light{background:#14171acc;box-shadow:inset 0 0 0 2px #6b767e}
#light[aria-pressed=true]{background:#eef1f3;color:#14171a;box-shadow:0 0 0 4px #eef1f366}
#pan{grid-column:1/-1;justify-self:center;position:relative;width:100%;max-width:300px;height:52px;border-radius:26px;background:#1f242899;border:2px solid #6b767e;touch-action:none}
#pan:before{content:"";position:absolute;left:24px;right:24px;top:calc(50% - 2px);height:4px;border-radius:2px;background:#6b767e}
#pan:after{content:"";position:absolute;left:calc(50% - 1px);top:8px;bottom:8px;width:2px;background:#6b767e}
#pan .knob{display:grid;place-items:center;width:44px;margin:-22px;z-index:1;color:#14171a}
.pad{position:absolute;bottom:var(--low);width:var(--pad);aspect-ratio:1;border-radius:50%;background:#1f242899;border:2px solid #6b767e;touch-action:none}
#steer{left:var(--side)}
#drive{right:var(--side)}
.pad:before{content:"";position:absolute;background:#6b767e;border-radius:2px}
#drive:before{left:calc(50% - 2px);top:12%;bottom:12%;width:4px}
#steer:before{top:calc(50% - 2px);left:12%;right:12%;height:4px}
.knob{position:absolute;left:50%;top:50%;width:36%;aspect-ratio:1;margin:-18%;border-radius:50%;background:#8b969e;pointer-events:none}
.ok .knob{background:#eef1f3}

#welcome{position:fixed;inset:0;z-index:2;display:grid;overflow:auto;padding:max(16px,env(safe-area-inset-top)) max(20px,env(safe-area-inset-right)) max(16px,env(safe-area-inset-bottom)) max(20px,env(safe-area-inset-left));background:#14171ae6;touch-action:pan-y}
#card{margin:auto;width:100%;max-width:440px;padding:22px 24px;border:2px solid #4a545b;border-radius:20px;background:#1f2428;font-weight:500;font-size:16px;line-height:1.4}
#card h1{margin:0 0 4px;font-size:26px;line-height:1.2}
#card p{margin:0 0 12px;color:#c3cbd0}
#card ul,#card ol{margin:0 0 16px;padding-left:20px}
#card li{margin:3px 0}
#card button{display:block;width:100%;height:52px;margin-top:10px;border-radius:14px;font-weight:700;touch-action:manipulation}
@media(max-height:480px){#card{display:grid;grid-template-columns:1fr 1fr;gap:28px;align-items:center;max-width:640px}#card ul{margin-bottom:0}}
#enter{background:#eef1f3;color:#14171a}
#skip{background:#4a545b}
</style></head>
<body class="wait"><div id="app">
<canvas id="video"></canvas>
<div id="top">
<div id="speeds" role="group" aria-label="Speed"><button data-speed="40">Slow</button><button data-speed="70" aria-pressed="true">Mid</button><button data-speed="100">Fast</button></div>
<div id="status" role="status"><i></i><span id="text">Connecting</span></div>
<button id="exit" aria-label="Exit full screen" hidden>
<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3v6H3M15 3v6h6M9 21v-6H3M15 21v-6h6"/></svg></button>
</div>
<div class="pad" id="steer" aria-label="Steer left and right"><div class="knob"></div></div>
<div id="middle">
<button id="honk" aria-pressed="false" disabled>
<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 9h5l6-5v16l-6-5H3zM17 9q3 3 0 6M20 6q5 6 0 12"/></svg>HONK</button>
<button id="light" aria-pressed="false" disabled>
<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M13 5q-9 0-9 7t9 7zM17 7l4-1M17 12h4M17 17l4 1"/></svg>LIGHT</button>
<div id="pan" aria-label="Turn camera"><div class="knob">
<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 8h4l2-3h6l2 3h4v11H3z"/><circle cx="12" cy="13" r="3.5"/></svg></div></div>
</div>
<div class="pad" id="drive" aria-label="Drive forward and back"><div class="knob"></div></div>
</div>
<div id="welcome" role="dialog" aria-modal="true" aria-labelledby="hello"><div id="card">
<div>
<h1 id="hello">RoverPilot</h1>
<p>Drive your rover and see what it sees.</p>
<ul><li>Left joystick steers</li><li>Right joystick drives</li><li>Slider turns the camera</li></ul>
</div>
<div>
<div id="iphone" hidden>
<p>For full screen on iPhone:</p>
<ol><li>Open Safari’s <b>Share</b> menu</li><li>Tap <b>Add to Home Screen</b></li><li>Open RoverPilot from its new icon</li></ol>
</div>
<button id="enter">Drive in full screen</button>
<button id="skip" hidden>Drive in Safari for now</button>
</div>
</div></div>
<script>
const $=id=>document.getElementById(id);
const SEND_MS=50,LATE_MS=300,MAX_WAITING=4,VIDEO_LOST_MS=1000;
const portrait=matchMedia('(orientation:portrait)');
let started=false,ws,speed=70,blocked=false,waiting=0,lastOk=0,busy=false,lastFrame=0;

let pendingPan=null;
// Moves along one axis. value runs from -1 to 1, with right and up positive.
function control(id,{vertical=false,dead,reach,moved,released}){
  const pad=$(id),knob=pad.firstElementChild;
  const self={value:0,finger:null,
    center(){self.value=0;knob.style.transform=''},
    letGo(){self.finger=null;if(released)released(self)}
  };
  function move(e){
    const r=pad.getBoundingClientRect();
    const sx=e.clientX-r.left-r.width/2,sy=e.clientY-r.top-r.height/2;
    const along=portrait.matches?(vertical?sx:sy):(vertical?-sy:sx);
    const far=reach(pad,knob),v=Math.max(-1,Math.min(1,along/far));
    self.value=Math.sign(v)*Math.max(0,Math.abs(v)-dead)/(1-dead);
    const at=moved?self.value*far:v*far;
    knob.style.transform=vertical?'translateY('+-at+'px)':'translateX('+at+'px)';
    if(moved)moved(self.value);
  }
  function release(e){if(e.pointerId!==self.finger)return;self.letGo();if(!held())blocked=false}
  pad.addEventListener('pointerdown',e=>{if(self.finger!==null)return;self.finger=e.pointerId;pad.setPointerCapture(e.pointerId);move(e)});
  pad.addEventListener('pointermove',e=>{if(e.pointerId===self.finger)move(e)});
  for(const n of['pointerup','pointercancel','lostpointercapture'])pad.addEventListener(n,release);
  return self;
}
const stick={dead:.12,reach:pad=>pad.offsetWidth*.32,released:self=>self.center()};
const steer=control('steer',stick),drive=control('drive',{...stick,vertical:true});
// The camera slider stays where it is left and settles at the centre.
const pan=control('pan',{dead:.06,reach:(pad,knob)=>(pad.clientWidth-knob.offsetWidth)/2-2,moved:v=>pendingPan=Math.round(v*60)});
const held=()=>drive.finger!==null||steer.finger!==null;

function show(state,text){document.body.className=state;if($('text').textContent!==text)$('text').textContent=text}
function letGo(){drive.letGo();steer.letGo();pan.letGo()}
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
// Repeated so the headlight matches the button after the Mega or the link restarts.
const light=$('light');
let lightOn=false,nextLight=0;
light.addEventListener('pointerdown',()=>{
  if(light.disabled)return;
  lightOn=!lightOn;nextLight=0;
  light.setAttribute('aria-pressed',lightOn);
});
function halt(){releaseHorn();cancelPan();letGo();blocked=false;send('S')}

function connect(){
  releaseHorn();horn.disabled=light.disabled=true;
  cancelPan();
  if(document.hidden||!started)return;
  const s=ws=new WebSocket('ws://'+location.host+'/ws');
  waiting=0;lastOk=performance.now();
  s.onopen=()=>{if(s===ws){waiting=0;lastOk=performance.now()}};
  s.onmessage=e=>{if(s!==ws)return;waiting=Math.max(0,waiting-1);busy=e.data==='busy';lastOk=performance.now()};
  s.onclose=()=>{if(s!==ws)return;releaseHorn();horn.disabled=light.disabled=true;ws=null;blocked=held();setTimeout(()=>{if(!ws)connect()},500)};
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
  light.disabled=late||busy;
  if(horn.disabled)releaseHorn();
  if(late||busy||blocked||!lastFrame)cancelPan();
  if(waiting>=MAX_WAITING)return;
  // The speed limits driving only, so slow can still turn sharply.
  const go=blocked?0:1;
  send('D '+(Math.round(drive.value*speed*go)||0)+' '+(Math.round(steer.value*100*go)||0));
  if(pendingPan!==null&&waiting<MAX_WAITING){
    send('P '+pendingPan);
    pendingPan=null;
  }
  if(performance.now()>=nextLight&&waiting<MAX_WAITING-1){
    send('L '+(lightOn?1:0));
    nextLight=performance.now()+1000;
  }
  pulse();
},SEND_MS);

// One request at a time keeps latency bounded on slow links.
// A lost packet can stall a picture for over a second, so give up early and ask again.
let patience=400;
async function grab(){
  const abort=new AbortController(),timer=setTimeout(()=>abort.abort(),patience),asked=performance.now();
  try{
    const reply=await fetch('http://'+location.hostname+':81/frame',{signal:abort.signal,cache:'no-store'});
    if(!reply.ok)return null;
    const blob=await reply.blob();
    patience=Math.min(1500,Math.max(400,(performance.now()-asked)*3));
    return blob;
  }catch{
    if(!abort.signal.aborted)return null;
    patience=Math.min(1500,patience*2);
    return 'late';
  }
  finally{clearTimeout(timer)}
}
async function watch(){
  const video=$('video'),paint=video.getContext('2d'),wait=ms=>new Promise(r=>setTimeout(r,ms));
  let coming=null;
  for(;;){
    if(document.hidden){lastFrame=0;coming=null;await wait(200);continue}
    const blob=await(coming||grab());
    // Ask for the next picture while this one is being shown.
    if(blob==='late'){coming=null;continue}
    coming=blob&&!document.hidden?grab():null;
    if(!blob){await wait(500);continue}
    // Decode first, then draw over the old picture. Swapping an img flashes black in Safari.
    try{
      const next=await createImageBitmap(blob);
      if(video.width!==next.width||video.height!==next.height){video.width=next.width;video.height=next.height}
      paint.drawImage(next,0,0);
      next.close();
      lastFrame=performance.now();
    }catch{await wait(500)}
  }
}

for(const b of document.querySelectorAll('#speeds button'))b.addEventListener('pointerdown',()=>{
  speed=+b.dataset.speed;
  for(const o of document.querySelectorAll('#speeds button'))o.setAttribute('aria-pressed',o===b);
});
portrait.addEventListener('change',halt);
document.addEventListener('contextmenu',e=>e.preventDefault());
document.addEventListener('visibilitychange',()=>{if(document.hidden)halt();else if(!ws)connect()});
addEventListener('pagehide',halt);addEventListener('blur',halt);

// Safari on iPhone has no full screen for pages, only for apps on the Home Screen.
const welcome=$('welcome'),root=document.documentElement;
const installed=navigator.standalone===true||matchMedia('(display-mode:standalone)').matches;
const canFill=!installed&&document.fullscreenEnabled;
if(!canFill){
  $('enter').textContent='Start driving';
  if(!installed&&/iPhone|iPod/.test(navigator.userAgent)){$('iphone').hidden=$('skip').hidden=false;$('enter').hidden=true}
}
function start(){
  welcome.hidden=true;
  if(started)return;
  started=true;
  connect();
  watch();
}
// Lifting a finger off a joystick must not press a button that has just appeared under it.
function onPress(id,run){
  let began=false;
  $(id).addEventListener('pointerdown',()=>{began=true});
  $(id).addEventListener('click',e=>{if(began||e.detail===0)run();began=false});
}
onPress('enter',async()=>{
  if(!canFill)return start();
  try{await root.requestFullscreen({navigationUI:'hide'})}
  catch{$('skip').textContent='Drive without full screen';$('skip').hidden=false;return}
  try{await screen.orientation.lock('landscape')}catch{}
  start();
});
onPress('skip',start);
$('exit').addEventListener('click',()=>document.exitFullscreen());
// Leaving full screen by any route stops the rover and returns to the welcome screen.
document.addEventListener('fullscreenchange',()=>{
  const full=!!document.fullscreenElement;
  $('exit').hidden=!full;
  if(!full){halt();welcome.hidden=false}
});
</script></body></html>
)HTML";
