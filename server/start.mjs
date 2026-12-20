import {rooms} from './rooms.mjs';
import {once} from 'node:events';
import {spawn} from 'node:child_process';

import {serveWeb} from './preview.mjs';
const server=rooms(new URL('./hangout.sqlite',import.meta.url),serveWeb);
server.listen(8080,'127.0.0.1');
await once(server,'listening');
const url='http://127.0.0.1:8080';
for(const path of ['/','/main.dart.js','/assets/assets/logo.png']) {
  const result=await fetch(url+path,{method:'HEAD'});
  if(!result.ok) throw new Error('Missing Flutter build file '+path);
}
const api=await fetch(url+'/room',{method:'OPTIONS'});
if(api.status!==204) throw new Error('Room service unavailable');
console.log('Hangout ready at '+url+'. Press Ctrl+C to stop.');
if(process.platform==='win32' && !process.argv.includes('--no-open')) {
  spawn('explorer.exe',[url],{windowsHide:true});
}
