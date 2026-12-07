const {build}=require('esbuild');
const {chromium}=require('playwright-core');
const fs=require('node:fs/promises');
const path=require('node:path');
const http=require('node:http');
const assert=require('node:assert/strict');
(async()=>{
 const project=path.resolve(__dirname,'..');
 const output=await build({absWorkingDir:project,stdin:{contents:`import React from 'react';import {createRoot} from 'react-dom/client';import Settings from './src/ResponseNotificationSettings.native.jsx';import {Colors,palette} from './src/ui.jsx';createRoot(document.getElementById('root')).render(<Colors.Provider value={palette('binance','dark')}><Settings sound="spark" soundEnabled={true}/></Colors.Provider>);`,resolveDir:project,loader:'jsx'},bundle:true,write:false,platform:'browser',alias:{'react-native':'react-native-web'},define:{global:'globalThis','process.env.NODE_ENV':'"production"'},plugins:[{name:'native-boundary',setup(b){
  b.onResolve({filter:/^\.\/connection$/},args=>args.importer.endsWith('ResponseNotificationSettings.native.jsx')?{path:'connection',namespace:'fixture'}:undefined);
  b.onLoad({filter:/.*/,namespace:'fixture'},()=>({contents:'export const dispatch=(op,args)=>window.nativeDispatch(op,args);'}));
  b.onLoad({filter:/ResponseNotificationSettings\.native\.jsx$/},async({path:file})=>({contents:(await fs.readFile(file,'utf8')).replace('import { DeviceEventEmitter, Switch, View } from "react-native";','import {Switch,View} from "react-native";const DeviceEventEmitter=window.nativeEvents;'),loader:'jsx'}));
 }}]});
 const server=http.createServer((req,res)=>{res.setHeader('Content-Type',req.url==='/bundle.js'?'application/javascript':'text/html');res.end(req.url==='/bundle.js'?output.outputFiles[0].text:'<html><body style="background:#171b1f;color:white"><div id="root"></div><script src="/bundle.js"></script></body></html>');});
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN||'/usr/bin/google-chrome',headless:true,args:['--no-sandbox']});
 try{
  const page=await browser.newPage({viewport:{width:390,height:844}});const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>{
   window.calls=[];window.listeners={};
   window.nativeEvents={addListener(name,fn){window.listeners[name]=fn;return{remove(){delete window.listeners[name];}};}};
   window.alertSettingsFixture={supported:true,requested:false,enabled:false,headsUpAllowed:true};
   window.nativeDispatch=async(op,args)=>{window.calls.push({op,args});if(op==='setResponseNotifications')window.alertSettingsFixture={...window.alertSettingsFixture,requested:args.enabled,enabled:false};return op==='responseNotificationSettings'?null:window.alertSettingsFixture;};
  });
  await page.goto('http://127.0.0.1:'+server.address().port);
  const toggle=page.getByRole('switch',{name:'Pop-up when a response finishes'});
  await toggle.waitFor();assert.equal(await toggle.isChecked(),false);
  await toggle.click();await page.getByText('Allow notifications in Android settings to see response alerts.').waitFor();
  assert.equal(await page.getByRole('button',{name:'Test pop-up',exact:true}).isDisabled(),true);
  await page.getByRole('button',{name:'Android notification settings',exact:true}).click();
  await page.waitForFunction(()=>window.calls.some(c=>c.op==='responseNotificationSettings'));
  await page.evaluate(()=>{window.alertSettingsFixture={supported:true,requested:true,enabled:true,headsUpAllowed:true};window.listeners.responseNotificationStatus(JSON.stringify(window.alertSettingsFixture));});
  await page.getByRole('button',{name:'Test pop-up',exact:true}).click();
  assert.equal(await page.evaluate(()=>window.calls.filter(c=>c.op==='previewResponseNotification').length),1);
  await page.evaluate(()=>window.listeners.responseNotificationStatus(JSON.stringify({...window.alertSettingsFixture,headsUpAllowed:false})));
  await page.getByText('Enable “Pop on screen” for the selected response sound in Android notification settings.').waitFor();
  await toggle.click();await page.waitForFunction(()=>window.calls.some(c=>c.op==='setResponseNotifications'&&c.args.enabled===false));
  assert.deepEqual(errors,[]);
  console.log('PASS native notification settings: opt-in, permission denial, Android settings operation, permission refresh, one preview, muted channel guidance and disable.');
 }finally{await browser.close();await new Promise(r=>server.close(r));}
})().catch(e=>{console.error(e);process.exitCode=1;});
