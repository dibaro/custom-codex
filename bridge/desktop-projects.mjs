import {DatabaseSync} from 'node:sqlite';
import path from 'node:path';
import {homedir} from 'node:os';
import {readProjects as legacyProjects} from './host.mjs';

export function parentThread(source){if(!source||typeof source!=='object')return null;for(const key of ['parentThreadId','parent_thread_id'])if(typeof source[key]==='string')return source[key];for(const value of Object.values(source)){const parent=parentThread(value);if(parent)return parent;}return null;}
export function mergeProjectMembership(nativeProjects,nativeThreads,legacy,rows){
 const projects=nativeProjects.filter(p=>p.projectKind==='local'&&p.hostId==='local'&&p.path).map(p=>({id:p.projectId,name:p.label||path.basename(p.path),rootPaths:[p.path]}));
 const byId=new Map(projects.map(p=>[p.id,p]));const canonical=new Map(projects.map(p=>[p.id,p.id]));
 for(const old of legacy.projects??[]){const match=projects.find(p=>p.rootPaths.includes(old.rootPaths?.[0]))??projects.find(p=>p.rootPaths.some(root=>(old.rootPaths??[]).includes(root)));if(match)canonical.set(old.id,match.id);}
 const assignments={};const explicitProjectless=new Set();
 for(const [id,p] of Object.entries(legacy.assignments??{}))if(canonical.has(p))assignments[id]=canonical.get(p);
 for(const row of rows)if(row.project_id&&canonical.has(row.project_id))assignments[row.id]=canonical.get(row.project_id);
 for(const thread of nativeThreads){if(thread.projectId&&byId.has(thread.projectId))assignments[thread.id]=thread.projectId;else if(thread.projectId===null){assignments[thread.id]=null;explicitProjectless.add(thread.id);}}
 const known=new Map(rows.map(row=>[row.id,row]));const roots=projects.flatMap(p=>p.rootPaths.map(root=>({id:p.id,root}))).sort((a,b)=>b.root.length-a.root.length);
 function infer(id,seen=new Set()){
   if(explicitProjectless.has(id))return null;if(assignments[id])return assignments[id];if(seen.has(id))return null;seen.add(id);
   const row=known.get(id);if(!row)return null;let source=row.source;try{if(typeof source==='string')source=JSON.parse(source);}catch{source=null;}
   const parent=row.attached_thread_parent_id||parentThread(source);const parentProject=parent?infer(parent,seen):null;
   const match=parentProject??roots.find(p=>row.cwd===p.root||row.cwd?.startsWith(p.root+'/'))?.id;
   if(match)assignments[id]=match;return match;
 }
 for(const row of rows)infer(row.id);
 return {projects,assignments};
}
export function createProjectCatalogue({home=path.join(homedir(),'.codex'),tools,legacyReader=legacyProjects,readRows}={}){
 let cache=null,loadedAt=0,pending=null;
 const tool=(name,args)=>tools.json(name,args);
 async function load(){const saved=await tool('list_projects',{});let cursor=null;const threads=[],seen=new Set();for(let n=0;n<40;n++){const page=await tool('list_threads',{mode:'history',source:'codex',hostId:'local',limit:50,...(cursor?{cursor}:{})});threads.push(...(page.threads??[]));if(!page.nextCursor||seen.has(page.nextCursor))break;cursor=page.nextCursor;seen.add(cursor);}
 let rows;if(readRows)rows=readRows();else{const db=new DatabaseSync(path.join(home,'state_5.sqlite'),{readOnly:true});try{rows=db.prepare('SELECT id,cwd,project_id,source,attached_thread_parent_id FROM threads').all();}finally{db.close();}}
 cache=mergeProjectMembership(saved.projects??[],threads,legacyReader(home),rows);loadedAt=Date.now();return cache;
 }
 return async function read(){if(cache){if(Date.now()-loadedAt>30000&&!pending)pending=load().catch(()=>cache).finally(()=>{pending=null;});return cache;}if(!pending)pending=load().finally(()=>{pending=null;});return pending;};
}
