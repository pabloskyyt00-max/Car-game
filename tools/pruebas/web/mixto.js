// node mixto.js <pagina> <archivo código> <captura> <secs>: un Chromium que entra por enlace en la sala de la versión de escritorio
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
(async()=>{const [dir,cod,shot,secs]=process.argv.slice(2);const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm'};
 const srv=http.createServer((r,s)=>{const f=path.join(dir,decodeURIComponent(r.url.split('?')[0]));fs.stat(f,(e,st)=>{if(e||!st.isFile()){s.writeHead(404);return s.end()}s.writeHead(200,{'content-type':T[path.extname(f)]||'application/octet-stream','content-length':st.size});fs.createReadStream(f).pipe(s)})}).listen(0);
 const t0=Date.now(),el=()=>((Date.now()-t0)/1000).toFixed(1);while(!fs.existsSync(cod))await new Promise(r=>setTimeout(r,200));
 const c=fs.readFileSync(cod,'utf8');const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required']});
 const p=await b.newPage({viewport:{width:640,height:360}});p.on('console',m=>{const t=m.text().slice(0,300);if(/SALA|RED|ERROR|SCRIPT/.test(t)&&!/GL Driver|leaked/.test(t))console.log(el(),'web',t)});
 await p.goto('http://127.0.0.1:'+srv.address().port+'/index.html?sala='+c+'&args='+encodeURIComponent('--autoprueba red segundos=20 senal=ws://127.0.0.1:9000/peerjs?key=peerjs'));
 await p.waitForSelector('#jugar:not([hidden])',{timeout:40000});await p.evaluate(()=>document.getElementById('jugar').click());
 const d=secs*1000-(Date.now()-t0);await new Promise(r=>setTimeout(r,d));await p.screenshot({path:shot,timeout:12000}).catch(()=>{});await b.close();srv.close();})();
