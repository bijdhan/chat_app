import {rooms} from '../server/rooms.mjs';
import {createServer} from 'node:http';
import {networkInterfaces} from 'node:os';
import {spawn} from 'node:child_process';
import {readFile} from 'node:fs/promises';
import {resolve,sep,extname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {once} from 'node:events';

const wifi=process.argv.includes('--wifi');
const local=process.argv.includes('--local');
const check=process.argv.includes('--check');
const root = fileURLToPath(new URL(local?'../local/':'../cloud/',import.meta.url));
const types={'.js':'text/javascript','.mjs':'text/javascript','.html':'text/html',
  '.css':'text/css','.json':'application/json','.wasm':'application/wasm',
  '.ttf':'font/ttf','.otf':'font/otf','.png':'image/png','.svg':'image/svg+xml'};
const ips=Object.values(networkInterfaces()).flat().filter(x=>x.family==='IPv4'&&!x.internal &&
  /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(x.address)).map(x=>x.address);
if(wifi&&!ips.length) throw Error('No private IPv4 address. Connect to trusted Wi-Fi first.');
const address=wifi?ips[0]:'127.0.0.1';
const serve=async(req,res)=>{
  try{
    const part=decodeURIComponent(new URL(req.url,'http://localhost').pathname);
    const filename=resolve(root,part==='/'?'index.html':part.slice(1));
    if(!filename.startsWith(resolve(root)+sep)||part.includes('\\')||part.includes(':')||!['GET','HEAD'].includes(req.method)) {
      res.writeHead(403).end();return;
    }
    const bytes=await readFile(filename);
    res.writeHead(200,{'Content-Type':types[extname(filename)]??'application/octet-stream',
      'Cache-Control':'no-store','Referrer-Policy':'no-referrer','X-Content-Type-Options':'nosniff',
      'X-Frame-Options':'DENY'}).end(bytes);
  }catch{res.writeHead(404).end()}
};
const server=local?rooms(check?':memory:':new URL('../server/test.sqlite',import.meta.url),serve):createServer(serve);
try {
  server.listen(check?0:local?8082:8081,address);
  await once(server,'listening');
} catch (err) {
  if(err.code!=='EADDRINUSE') throw err;
  server.listen(0,address);
  await once(server,'listening');
}
const url='http://'+address+':'+server.address().port;
try{
  for(const path of ['/','/flutter_bootstrap.js','/main.dart.js','/assets/assets/logo.png','/canvaskit/canvaskit.wasm']){
    const response=await fetch(url+path,{method:'HEAD'});
    if(!response.ok) throw Error('Missing file '+path);
  }
  for(const path of ['/server/test.sqlite','/hangout.local.json','/..%2fserver%2frooms.mjs']){
    const response=await fetch(url+path,{method:'HEAD'});
    if(response.ok) throw Error('Unexpected file access');
  }
  if(check&&local){
    const post=async data=>(await fetch(url+'/room',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})).json();
    const a=await post({action:'create',name:'Ada',title:'Test'});
    const b=await post({action:'join',code:a.code,name:'Ben'});
    await post({action:'say',code:a.code,token:a.token,body:'Hello'});
    const result=await post({action:'sync',code:b.code,token:b.token});
    if(result.people.length!==2||result.messages[0].body!=='Hello')throw Error('Test chat failed');
  }
  console.log('Hangout | '+(local?'Local test rooms':'Supabase rooms'));
  if(check) console.log('Package checks passed.');
  else {
    console.log('Open '+url);
    if(wifi) console.log('On your phone, connect to the same private Wi-Fi and open the address above.');
    console.log('Keep this window open. Press Ctrl+C when finished.');
    if(process.platform==='win32')spawn('explorer.exe',[url],{windowsHide:true});
  }
}finally{if(check)server.close()}
