import test from 'node:test';
import assert from 'node:assert/strict';
import net from 'node:net';
import {mkdtempSync,rmSync,writeFileSync,symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';
import path from 'node:path';
import {desktopSockets,desktopAppToolRequest,createDesktopTools} from '../desktop-app-tools.mjs';
async function socketFixture(t,handler){
 const dir=mkdtempSync(path.join(tmpdir(),'desktop-socket-')),pipe=path.join(dir,'app.sock');
 const peers=new Set();const server=net.createServer(socket=>{peers.add(socket);socket.on('close',()=>peers.delete(socket));socket.on('error',()=>{});handler(socket);});
 await new Promise(r=>server.listen(pipe,r));t.after(async()=>{for(const peer of peers)peer.destroy();await new Promise(r=>server.close(r));rmSync(dir,{recursive:true,force:true});});return {dir,pipe};
}
const frame=value=>{const body=Buffer.from(JSON.stringify(value)),head=Buffer.alloc(4);head.writeUInt32LE(body.length);return Buffer.concat([head,body]);};
test('validates owned Unix sockets and excludes files and symlinks',async t=>{const {dir,pipe}=await socketFixture(t,()=>{});assert.deepEqual(desktopSockets(pipe),[pipe]);const file=path.join(dir,'file');writeFileSync(file,'x');assert.throws(()=>desktopSockets(file));const link=path.join(dir,'link');symlinkSync(pipe,link);assert.throws(()=>desktopSockets(link));});
test('reads fragmented LE frames and preserves request payload',async t=>{let seen;const {pipe}=await socketFixture(t,s=>s.once('data',bytes=>{seen=JSON.parse(bytes.subarray(4).toString());const bytesOut=frame({id:1,jsonrpc:'2.0',result:{ok:true}});s.write(bytesOut.subarray(0,2));setTimeout(()=>s.write(bytesOut.subarray(2)),5);}));assert.deepEqual(await desktopAppToolRequest('tools/list',{threadStartKind:'all'},1000,pipe),{ok:true});assert.equal(seen.method,'tools/list');});
test('connected timeout and disconnect are never automatically retried',async t=>{let received=0;const {pipe}=await socketFixture(t,s=>s.once('data',()=>{received++;s.destroy();}));await assert.rejects(desktopAppToolRequest('tools/call',{},100,pipe));assert.equal(received,1);});
test('rejects oversized frame headers',async t=>{const {pipe}=await socketFixture(t,s=>s.once('data',()=>{const head=Buffer.alloc(4);head.writeUInt32LE(9*1024*1024);s.write(head);}));await assert.rejects(desktopAppToolRequest('tools/list',{},1000,pipe),/size/);});
test('control tools use the configured caller and local host',async()=>{let request;const tools=createDesktopTools({callerThreadId:'11111111-1111-4111-8111-111111111111',request:async(method,params)=>{request={method,params};return {success:true,contentItems:[{type:'inputText',text:'{"projects":[]}'}]};}});assert.deepEqual(await tools.json('list_projects',{}),{projects:[]});assert.equal(request.params.hostId,'local');assert.equal(request.params.namespace,'codex_app');assert.throws(()=>createDesktopTools({callerThreadId:'invalid'}));});
