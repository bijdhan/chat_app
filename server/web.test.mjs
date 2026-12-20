import test from 'node:test';
import {once} from 'node:events';
import assert from 'node:assert/strict';
import {rooms} from './rooms.mjs';
import {serveWeb} from './preview.mjs';
import {existsSync} from 'node:fs';

test('Web and mobile clients share room history on one origin',
  {skip:!existsSync(new URL('../build/web/main.dart.js',import.meta.url))},async t=>{
    const server=rooms(':memory:',serveWeb).listen(0,'127.0.0.1');
    await once(server,'listening');
    t.after(()=>server.close());
    const origin='http://127.0.0.1:'+server.address().port;
    const request=async data=>(await fetch(origin+'/room',{
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)
    })).json();
    const a=await request({action:'create',title:'Hangout',name:'Anu'});
    const landing=await fetch(origin+'/?room='+a.code);
    assert.match(await landing.text(),/flutter_bootstrap.js/);
    assert.equal((await fetch(origin+'/main.dart.js',{method:'HEAD'})).status,200);
    assert.equal((await fetch(origin+'/server/hangout.sqlite')).status,404);
    await request({action:'say',code:a.code,token:a.token,body:'Ready?'});
    const b=await request({action:'join',code:a.code,name:'Sam'});
    assert.equal(b.messages[0].body,'Ready?');
    assert.deepEqual(b.people,['Anu','Sam']);
    assert.notEqual(a.token,b.token);
  });
