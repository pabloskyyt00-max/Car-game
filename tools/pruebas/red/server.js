// Servidor PeerJS local que, como el público, corta a quien manda algo que no tiene el formato oficial
const { PeerServer } = require(process.argv[2]);const s=PeerServer({ port: 9000, host: '127.0.0.1', path: '/' });
const only=(o,ks)=>o&&typeof o==='object'&&Object.keys(o).every(k=>ks.includes(k));
const ok=m=>{if(!only(m,['type','dst','payload','src']))return false;const p=m.payload;switch(m.type){case'HEARTBEAT':return true;case'LEAVE':case'EXPIRE':return true;
 case'OFFER':return only(p,['sdp','type','connectionId','metadata','label','reliable','serialization'])&&only(p.sdp,['type','sdp'])&&p.sdp.type==='offer'&&p.type==='data'&&!!p.connectionId;
 case'ANSWER':return only(p,['sdp','type','connectionId'])&&only(p.sdp,['type','sdp'])&&p.sdp.type==='answer'&&p.type==='data'&&!!p.connectionId;
 case'CANDIDATE':return only(p,['candidate','type','connectionId'])&&only(p.candidate,['candidate','sdpMid','sdpMLineIndex','usernameFragment'])&&p.type==='data'&&!!p.connectionId}return false};
s.on('message',(c,m)=>{if(!ok(m)){console.log('RECHAZADO',JSON.stringify(m).slice(0,200));c.getSocket()?.close(1000)}});
