import {mkdirSync,copyFileSync,readFileSync,writeFileSync,readdirSync} from 'node:fs';
import {resolve,dirname,join} from 'node:path';
const out=resolve(process.argv.includes('--beta')?'build/Hangout-Beta':process.argv.includes('--redesign')?'build/Hangout-Play':'build/Hangout-Test');
const config=JSON.parse(readFileSync('hangout.local.json','utf8'));
function copy(from,to){
  mkdirSync(dirname(to),{recursive:true});
  copyFileSync(from,to);
}
for(const [mode,src] of [['local','../work/test-release-local/web'],['cloud','build/web']]){
  const js=readFileSync(join(src,'main.dart.js'),'utf8');
  if(!js.includes('Start a chat') || !js.includes('Pick a game') || !js.includes('Word Chain') || js.includes(config.SUPABASE_PUBLISHABLE_KEY)!==(mode==='cloud'))throw Error('Unexpected '+mode+' build');
  for(const path of readdirSync(src,{recursive:true,withFileTypes:true})){
    if(!path.isFile() || path.name.startsWith('.') || /\.(map|symbols)$/.test(path.name))continue;
    const from=join(path.parentPath,path.name);
    const bytes=readFileSync(from);
    if(/sb_secret_|-----BEGIN [A-Z ]*PRIVATE KEY-----|github_pat_[\w]{16,}/.test(bytes.toString('utf8')) || /\.env|\.sqlite|\.local\.json|\.pem|\.pfx/i.test(path.name))throw Error('Unexpected sensitive file: '+path.name);
    copy(from,join(out,mode,from.slice(src.length)));
  }
}
copy('server/rooms.mjs',join(out,'server/rooms.mjs'));
copy('tool/test-server.mjs',join(out,'tool/test-server.mjs'));
for(const [label,args] of [['Start-Hangout','--local'],['Test-on-Phone','--local --wifi'],['Test-Supabase',''],['Test-Supabase-Phone','--wifi']]){
  writeFileSync(join(out,label+'.cmd'),[
    '@echo off','setlocal','cd /d "%~dp0"',
    'if not exist "tool\\test-server.mjs" (','  echo Right-click the ZIP and choose Extract All. Run this file from the extracted folder.','  pause','  exit /b 1',')',
    'node -e "process.exit(Number(process.versions.node.split(\x27.\x27)[0])>=24?0:1)"',
    'if errorlevel 1 (','  echo Install Node.js 24 or newer from https://nodejs.org then start this file again.','  pause','  exit /b 1',')',
    'node tool/test-server.mjs '+args,'if errorlevel 1 pause',''
  ].join('\r\n'));
}
copy('tool/TESTING.txt',join(out,'START-HERE.txt'));
console.log(out);
