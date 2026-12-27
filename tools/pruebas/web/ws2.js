const {chromium}=require('playwright'),http=require('http');
(async()=>{const srv=http.createServer((r,s)=>s.end('<html></html>')).listen(0);const b=await chromium.launch({proxy:{server:process.env.HTTPS_PROXY,bypass:'127.0.0.1'}});const p=await b.newPage();
await p.goto('http://127.0.0.1:'+srv.address().port+'/');
const r=await p.evaluate(async()=>{
 const pc=new RTCPeerConnection();pc.createDataChannel('x');const of=await pc.createOffer();const sdp=of.sdp;
 const h=()=>'vertice-t'+Math.random().toString(16).slice(2);
 const abre=id=>new Promise(r=>{const t0=performance.now(),l=[];const w=new WebSocket('wss://0.peerjs.com/peerjs?key=peerjs&id='+id+'&token='+Math.random().toString(16).slice(2)+'&version=1.5.4');const e=()=>Math.round(performance.now()-t0);
  w.onmessage=m=>{l.push([e(),'msg',m.data.length,m.data.slice(0,160)]);if(/"OPEN"/.test(m.data))r({w,l,id,e})};w.onclose=c=>l.push([e(),'close',c.code,c.reason]);w.onerror=()=>{l.push([e(),'error']);r({w,l,id,e})}});
 const espera=ms=>new Promise(r=>setTimeout(r,ms));
 const caso=async(n,f)=>{const [x,y]=await Promise.all([abre(h()),abre(h())]);f(x,y);await espera(6000);x.w.onclose=y.w.onclose=null;x.w.close();y.w.close();return {n,envia:x.l,recibe:y.l}};
 const nuestro=y=>JSON.stringify({dst:y.id,payload:{id:123,sdp},type:'OFFER'});
 const oficial=y=>JSON.stringify({type:'OFFER',payload:{sdp:{type:'offer',sdp},type:'data',connectionId:'dc_'+Math.random().toString(36).slice(2),label:'x',reliable:true,serialization:'binary'},dst:y.id});
 return await Promise.all([caso('nuestro',(x,y)=>x.w.send(nuestro(y))),caso('oficial',(x,y)=>x.w.send(oficial(y))),caso('latido',(x,y)=>x.w.send('{"type":"HEARTBEAT"}')),caso('binario',(x,y)=>x.w.send(new TextEncoder().encode(nuestro(y))))]);
});
for(const c of r){console.log('==',c.n);for(const k of['envia','recibe'])for(const l of c[k])console.log('  ',k,l.join(' '))}
await b.close();srv.close()})();
