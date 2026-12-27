// node run.js <dir> <prefijo> <segundos> [acciones json: [[t,'key','Enter'],[t,'shot','a'],[t,'click',x,y],[t,'down','KeyW']...]]
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
(async()=>{
 const [dir,pre,secs,acts,q='',vp='1280x720',mob='']=process.argv.slice(2);
 const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json'};
 const srv=http.createServer((r,s)=>{const f=path.join(dir,decodeURIComponent(r.url.split('?')[0]));fs.stat(f,(e,st)=>{if(e||!st.isFile()){s.writeHead(404);return s.end()}s.writeHead(200,{'content-type':T[path.extname(f)]||'application/octet-stream','content-length':st.size});fs.createReadStream(f).pipe(s)})}).listen(0);
 const url=(dir.endsWith('.html')?'file://'+dir:'http://127.0.0.1:'+srv.address().port+'/index.html')+q;
 const b=await chromium.launch({args:[...(process.env.HZ?['--audio-output-sample-rate='+process.env.HZ]:[]),'--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required']});
 const [w,h]=vp.split('x').map(Number);
 const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:1,hasTouch:!!mob,isMobile:!!mob,...(mob?{userAgent:'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36'}:{})});
 const t0=Date.now(),el=()=>((Date.now()-t0)/1000).toFixed(1);let n=0;const seen={};
 p.on('console',m=>{const t=m.text().slice(0,400);seen[t]=(seen[t]||0)+1;if(seen[t]===1&&n++<60)console.log(el(),m.type(),t)});
 p.on('download',async d=>{const f=pre+'bajada_'+d.suggestedFilename();await d.saveAs(f);console.log(el(),'DESCARGA',d.suggestedFilename(),fs.statSync(f).size)});p.on('pageerror',e=>console.log(el(),'PAGEERROR',String(e).slice(0,600)));
 p.on('response',r=>{if(r.status()>=400)console.log('HTTP',r.status(),r.url())});
 await p.addInitScript(()=>{const C=AudioNode.prototype.connect;AudioNode.prototype.connect=function(d,...a){const c=this.context;if(d===c.destination&&!(this instanceof AnalyserNode)){if(!c.__an){c.__an=c.createAnalyser();c.__an.fftSize=4096;c.__an.smoothingTimeConstant=0;C.call(c.__an,c.destination);window.__ac=c;}C.call(this,c.__an,...a);return d}return C.call(this,d,...a)};
  const S=AudioBufferSourceNode.prototype.start;AudioBufferSourceNode.prototype.start=function(...a){(window.__log=window.__log||[]).push([this.loop,+this.loopStart.toFixed(3),+this.loopEnd.toFixed(3),+this.buffer.duration.toFixed(3),this.buffer.sampleRate,this.context.sampleRate]);return S.apply(this,a)};window.__son=()=>{const c=window.__ac;if(!c)return 'sin contexto';const n=c.__an,t=new Float32Array(4096),f=new Float32Array(2048);n.getFloatTimeDomainData(t);n.getFloatFrequencyData(f);let r=0,k=3,mx=0;for(const v of t){r+=v*v;mx=Math.max(mx,Math.abs(v))}for(let i=3;i<700;i++)if(f[i]>f[k])k=i;return c.state+' rms '+Math.sqrt(r/4096).toFixed(4)+" cresta "+mx.toFixed(2)+" pico "+Math.round(k*c.sampleRate/4096)+' Hz'};});
 const cdp=await p.context().newCDPSession(p);await cdp.send('Performance.enable');const met=async()=>Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.map(m=>[m.name,m.value]));let m0;
 await p.goto(url);
 for(const a of JSON.parse(acts||'[]')){const d=a[0]*1000-(Date.now()-t0);if(d>0)await p.waitForTimeout(d);
  try{if(a[1]==='shot'){await p.screenshot({path:pre+a[2]+'.png',timeout:25000});console.log(el(),'captura',a[2])}
  else if(a[1]==='click')await p.mouse.click(a[2],a[3],{delay:120});
  else if(a[1]==='tdown')await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:a[2],y:a[3]}]});else if(a[1]==='tup')await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});else if(a[1]==='tap')await p.touchscreen.tap(a[2],a[3]);
  else if(a[1]==='recarga'){await p.reload();console.log(el(),'recargada')}else if(a[1]==='key')await p.keyboard.press(a[2],{delay:120});
  else if(a[1]==='down')await p.keyboard.down(a[2]);else if(a[1]==='up')await p.keyboard.up(a[2]);
  else if(a[1]==='son')console.log(el(),'sonido',await p.evaluate('__son()'));else if(a[1]==='m0')m0=await met();else if(a[1]==='m1'){const m=await met(),w=m.Timestamp-m0.Timestamp;console.log(el(),'hilo principal ocupado',(100*(m.TaskDuration-m0.TaskDuration)/w).toFixed(0)+'%','script',(100*(m.ScriptDuration-m0.ScriptDuration)/w).toFixed(0)+'%','heap JS',Math.round(m.JSHeapUsedSize/1048576))}else if(a[1]==='eval')console.log(el(),'eval',JSON.stringify(await p.evaluate(a[2])))}catch(e){console.log(el(),'fallo',a[1],String(e).slice(0,160))}}
 const d=secs*1000-(Date.now()-t0);if(d>0)await p.waitForTimeout(d);
 for(const k in seen)if(seen[k]>1)console.log('x'+seen[k],k.slice(0,120));
 await b.close();srv.close();
})();
