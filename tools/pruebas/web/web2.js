// node web2.js <pagina> <prefijo> <args extra> <segundos> [oculta] — dos contextos de Chromium; el segundo entra por el enlace de invitación
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
(async()=>{
 const [dir,pre,extra,secs,modo='']=process.argv.slice(2);
 const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json'};
 const srv=http.createServer((r,s)=>{const f=path.join(dir,decodeURIComponent(r.url.split('?')[0]));fs.stat(f,(e,st)=>{if(e||!st.isFile()){s.writeHead(404);return s.end()}s.writeHead(200,{'content-type':T[path.extname(f)]||'application/octet-stream','content-length':st.size});fs.createReadStream(f).pipe(s)})}).listen(0);
 const base=process.env.BASE||'http://127.0.0.1:'+srv.address().port+'/index.html';
 const t0=Date.now(),el=()=>((Date.now()-t0)/1000).toFixed(1);let link=null;
 const args='args='+encodeURIComponent('--autoprueba red '+extra+(process.env.REAL?'':' senal=ws://127.0.0.1:9000/peerjs?key=peerjs'));
 async function abre(n,q,mob){
  const b=await chromium.launch({...(process.env.REAL?{proxy:{server:process.env.HTTPS_PROXY,bypass:'127.0.0.1'}}:{}),args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required']});
  const c=await b.newContext({viewport:{width:640,height:360},hasTouch:mob,isMobile:mob});const p=await c.newPage();let k=0;const v={};
  p.on('console',m=>{const t=m.text().slice(0,300);v[t]=(v[t]||0)+1;const s=t.match(/^SALA (\w{5}) abierta/);if(s)link=s[1];if(v[t]===1&&!/GL Driver|gl_debug|leaked/.test(t)&&k++<30)console.log(el(),n,m.type(),t)});
  if(process.env.TRAMAS)p.on('websocket',w=>{const u=w.url().replace(/token=\w+/,'');console.log(el(),n,'WS',u);const f=(d,x)=>{const t=String(x.payload);if(!/HEARTBEAT/.test(t))console.log(el(),n,d,t.length,t.slice(0,230))};w.on('framesent',x=>f('→',x));w.on('framereceived',x=>f('←',x));w.on('socketerror',e=>console.log(el(),n,'WS error',e));w.on('close',()=>console.log(el(),n,'WS cerrado'))});
  p.on('pageerror',e=>console.log(el(),n,'PAGEERROR',String(e).slice(0,400)));
  if(modo==='oculta'&&n==='A')await p.addInitScript(()=>{const r=window.requestAnimationFrame.bind(window);let h=false;window.__ocultar=()=>{h=true;Object.defineProperty(document,'hidden',{get:()=>true});};window.requestAnimationFrame=f=>h?0:r(t=>{if(!h)f(t);else window.__perdido=(window.__perdido||0)+1});});
  await p.goto(base+q);await p.waitForSelector('#jugar:not([hidden])',{timeout:40000});await p.evaluate(()=>document.getElementById('jugar').click());return [b,p];
 }
 const [ba,A]=await abre('A','?'+args,false);
 while(!link&&Date.now()-t0<60000)await new Promise(r=>setTimeout(r,200));
 console.log(el(),'código',link);
 const [bb,B]=await abre('B','?sala='+link+'&'+args,true);
 if(modo==='oculta'){await new Promise(r=>setTimeout(r,9000));await A.evaluate(()=>window.__ocultar());console.log(el(),'pestaña A oculta');}
 for(const [t,s] of [[.55,'1'],[.95,'2']]){const d=secs*1000*t-(Date.now()-t0);if(d>0)await new Promise(r=>setTimeout(r,d));
  for(const [n,p] of [['A',A],['B',B]])try{await p.screenshot({path:pre+n+s+'.png',timeout:12000})}catch(e){console.log(el(),n,'sin captura',String(e).slice(0,80))}}
 const d=secs*1000-(Date.now()-t0);if(d>0)await new Promise(r=>setTimeout(r,d));
 await ba.close();await bb.close();srv.close();console.log(el(),'fin');
})();
