const {chromium}=require('playwright'),http=require('http');
(async()=>{const srv=http.createServer((r,s)=>s.end('<html></html>')).listen(0);const b=await chromium.launch({proxy:{server:process.env.HTTPS_PROXY,bypass:'127.0.0.1'}});const p=await b.newPage();p.on('console',m=>console.log('consola',m.text().slice(0,250)));
await p.goto('http://127.0.0.1:'+srv.address().port+'/');
console.log(JSON.stringify(await p.evaluate(async()=>{
 const abre=(id,ms,corta)=>new Promise(r=>{const t0=performance.now(),l=[];const w=new WebSocket('wss://0.peerjs.com/peerjs?key=peerjs&id='+id+'&token='+Math.random().toString(16).slice(2)+'&version=1.5.4');const e=()=>Math.round(performance.now()-t0);
  w.onopen=()=>l.push([e(),'open']);w.onmessage=m=>l.push([e(),'msg',m.data.slice(0,200)]);w.onerror=()=>l.push([e(),'error']);w.onclose=c=>{l.push([e(),'close',c.code,c.reason]);};if(corta)setTimeout(()=>w.close(),corta);setTimeout(()=>{w.close();r([id,l])},ms)});
 const h=()=>'vertice-t'+Math.random().toString(16).slice(2);
 const o=[];o.push(await abre(h(),3000));o.push(...await Promise.all([abre(h(),4000),abre(h(),4000)]));o.push(await abre(h(),300,30));o.push(await abre(h(),9000));o.push(await abre(h(),6000));return o})).replace(/\],\["vertice/g,'],\n["vertice'));
await b.close();srv.close()})();
