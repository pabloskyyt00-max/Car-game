// puente local → servidor real, a través del proxy de esta máquina (Godot no usa HTTPS_PROXY)
import http from 'http'; const U='https://vertice-nube.vertice-juego.workers.dev';
http.createServer((q,s)=>{const c=[];q.on('data',d=>c.push(d)).on('end',async()=>{const h={};for(const k of ['authorization','content-type'])if(q.headers[k])h[k]=q.headers[k];
 try{const r=await fetch(U+q.url,{method:q.method,headers:h,body:c.length?Buffer.concat(c):undefined});const b=Buffer.from(await r.arrayBuffer());console.log(q.method,q.url,r.status,b.length);s.writeHead(r.status,{'content-type':'application/json'});s.end(b)}catch(e){console.log('ERR',e.message,e.cause&&e.cause.message);s.writeHead(502);s.end()}})}).listen(8790,()=>console.log('escuchando'));
