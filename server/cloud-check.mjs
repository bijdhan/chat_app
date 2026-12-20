// Read client configuration from the ignored local file.
import {readFile} from 'node:fs/promises';
try {
  const {SUPABASE_URL:url,SUPABASE_PUBLISHABLE_KEY:apikey}=JSON.parse(
    await readFile(new URL('../hangout.local.json',import.meta.url),'utf8'));
  if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(url) || !apikey?.startsWith('sb_publishable_')) throw new Error('Invalid client configuration');
  const response=await fetch(url+'/rest/v1/rpc/hangout_play',{
    method:'POST',
    headers:{apikey,'Content-Type':'application/json'},
    signal:AbortSignal.timeout(8000),
    body:JSON.stringify({payload:{action:'join',name:'Connection check',code:'invalid'}})
  });
  if(!response.ok || (await response.json()).error!=='Room not found'){
    throw new Error('Unexpected response, HTTP '+response.status);
  }
  console.log('Supabase room API reachable. No rows created.');
} catch(error) {
  console.error('Cloud check failed:',error.cause?.code ?? error.message);
  process.exitCode=1;
}
