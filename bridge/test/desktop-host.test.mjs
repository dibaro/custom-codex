import test from 'node:test';
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {Broker} from '../broker.mjs';
import {createHost} from '../host.mjs';
import {WebSocket} from 'ws';
test('ambiguous native delivery closes transport instead of reporting a definitive rejection',async()=>{
 let broker;broker=new Broker({upstream:request=>{broker.receive({id:request.id,error:{code:-32098,message:'Delivery uncertain'}});return true;},desktop(){}});broker.ready=true;broker.initResult={};
 const token='a'.repeat(43);const host=createHost({broker,token,port:0,runtimeMode:'desktop-companion'});const port=await host.listen();
 const peer=new WebSocket('ws://127.0.0.1:'+port+'/v1/rpc',{headers:{Authorization:'Bearer '+token}});const errors=[];peer.on('message',raw=>{const frame=JSON.parse(raw.toString());if(frame.error)errors.push(frame.error);});
 try{await once(peer,'open');const closing=once(peer,'close');peer.send(JSON.stringify({id:1,method:'turn/start',params:{threadId:'fixture',input:[{type:'text',text:'hello'}]}}));const [code]=await closing;assert.equal(code,1011);assert.deepEqual(errors,[]);}finally{peer.close();host.close();}
});
