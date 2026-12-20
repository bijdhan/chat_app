import {createServer} from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {randomBytes} from 'node:crypto';
import {pathToFileURL} from 'node:url';

const lines = ['012','345','678','036','147','258','048','246'];
const questions = [
  ['Midnight chai', 'Sunrise coffee'],
  ['Beach day', 'Mountain trek'],
  ['Road trip', 'Movie marathon'],
  ['Time travel', 'Teleportation'],
  ['Never lose a game', 'Never forget a song'],
  ['Play in the rain', 'Stay in with snacks'],
];
const reset = () => ({board:Array(9).fill(''), turn:'X', result:''});
function check(ok, message) {
  if (!ok) throw new Error(message);
}
function clean(value, limit) {
  check(typeof value === 'string' && value.trim() && value.length <= limit, 'Check the text length');
  return value.trim();
}

export function rooms(file = ':memory:', serveWeb) {
  const db = new DatabaseSync(file);
  db.exec(`CREATE TABLE IF NOT EXISTS rooms(code TEXT PRIMARY KEY, title TEXT);
    CREATE TABLE IF NOT EXISTS messages(id INTEGER PRIMARY KEY, code TEXT, name TEXT, body TEXT);
    CREATE INDEX IF NOT EXISTS history ON messages(code,id);`);
  const active = new Map();
  function exit(room,id) {
    room.people.delete(id);
    room.votes.delete(id);
    if (room.seats.includes(id)) {
      room.seats[room.seats.indexOf(id)] = null;
      Object.assign(room, reset());
    }
  }
  function expire() {
    for (const [code,r] of active) {
      for (const [id,p] of r.people) if (Date.now()-p.last > 45000) exit(r,id);
      if (!r.people.size) active.delete(code);
    }
  }
  const timer = setInterval(expire,15000);
  function update({action,code,token,name,title,body,index,round,revision,word}) {
    expire();
    const joining = action === 'join' || action === 'create';
    if (joining) name = clean(name,32);
    if (action === 'create') {
      code = randomBytes(5).toString('hex').toUpperCase();
      db.prepare('INSERT INTO rooms VALUES (?,?)').run(code,clean(title,40));
    }
    check(typeof code === 'string' && /^[A-F0-9]{10}$/.test(code),'Check the room code');
    const row = db.prepare('SELECT title FROM rooms WHERE code=?').get(code);
    check(row,'Room not found');
    const r = active.get(code) ?? {people:new Map(),seats:[null,null],round:0,votes:new Map(),chain:[],revision:0,...reset()};
    if (joining) {
      check(r.people.size < 16,'Room full');
      check(![...r.people.values()].some(p=>p.name.toLowerCase()===name.toLowerCase()),'Name taken. Choose another or wait 45 seconds');
      token = randomBytes(24).toString('hex');
      r.people.set(token,{name,last:Date.now()});
      active.set(code,r);
    }
    const p = r.people.get(token);
    if (!p) return {expired:true,error:'Session expired. Rejoin with the code'};
    p.last = Date.now();
    if (action === 'leave') {
      exit(r,token);
      return {};
    }
    if (action === 'word' || action === 'restart_chain') {
      check(revision === r.revision,'The chain changed. Try again.');
      const prior = r.chain.at(-1);
      if (action === 'restart_chain') {
        check(r.chain.length===10 || (r.people.size===1 && prior?.name===p.name),'Finish this chain first.');
        r.chain=[];
      } else {
        check(r.chain.length<10,'Start a new chain.');
        word=clean(word,24).toLowerCase();
        check(/^[a-z]{2,24}$/.test(word),'Use 2 to 24 English letters.');
        check(prior?.name.toLowerCase()!==p.name.toLowerCase(),'Let a friend play next.');
        if (prior) check(word.startsWith(prior.word.at(-1)),'Start with '+prior.word.at(-1).toUpperCase());
        check(!r.chain.some(t=>t.word===word),'That word was already played.');
        r.chain.push({name:p.name,word});
      }
      r.revision++;
    } else if (action === 'say') {
      db.prepare('INSERT INTO messages(code,name,body) VALUES(?,?,?)').run(code,p.name,clean(body,500));
    } else if (action === 'vote') {
      check(round === r.round && (index===0 || index===1),'Pick an option for the current round');
      r.votes.set(token,index);
    } else if (action === 'next') {
      check(round === r.round && r.votes.has(token) && r.votes.size >= Math.min(2,r.people.size),'Wait for another vote');
      r.round++;
      r.votes.clear();
    } else if (action === 'sit') {
      check(!r.seats.includes(token) && r.seats.includes(null),'No free seat');
      r.seats[r.seats.indexOf(null)] = token;
    } else if (action === 'stand') {
      check(r.seats.includes(token),'Spectator');
      r.seats[r.seats.indexOf(token)] = null;
      Object.assign(r,reset());
    } else if (action === 'again') {
      check(r.result && r.seats.includes(token),'Finish this round first');
      r.seats.reverse();
      Object.assign(r,reset());
    } else if (action === 'move') {
      check(!r.result && !r.seats.includes(null) && r.seats['XO'.indexOf(r.turn)]===token,'Wait for your turn');
      check(Number.isInteger(index) && r.board[index]==='','Choose an empty square');
      r.board[index]=r.turn;
      if (lines.some(line=>[...line].every(i=>r.board[i]===r.turn))) r.result=r.turn;
      else if (!r.board.includes('')) r.result='draw';
      else r.turn=r.turn==='X'?'O':'X';
    } else check(joining || action==='sync','Unknown action');
    return {code,token,title:row.title,people:[...r.people.values()].map(x=>x.name),
      chain:r.chain,revision:r.revision,
      round:r.round, choices:questions[r.round % questions.length], vote:r.votes.get(token)??null,
      counts:[0,1].map(i=>[...r.votes.values()].filter(v=>v===i).length),
      seats:r.seats.map(id=>r.people.get(id)?.name??null),board:r.board,turn:r.turn,result:r.result,
      messages:db.prepare('SELECT id,name,body FROM messages WHERE code=? ORDER BY id DESC LIMIT 60').all(code)};
  }
  const server = createServer(async (req,res)=>{
    if (serveWeb && ['GET','HEAD'].includes(req.method)) {
      res.setHeader('Referrer-Policy','no-referrer');
      return serveWeb(req,res);
    }
    const origin=req.headers.origin;
    if (origin && /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) {
      res.setHeader('Access-Control-Allow-Origin',origin);
      res.setHeader('Access-Control-Allow-Headers','content-type');
      res.setHeader('Access-Control-Allow-Methods','POST, OPTIONS');
    }
    if(req.method==='OPTIONS') return res.writeHead(204).end();
    res.setHeader('Content-Type','application/json');
    res.setHeader('Cache-Control','no-store');
    try {
      check(req.method==='POST' && req.url==='/room' && req.headers['content-type']?.startsWith('application/json'),'Use JSON POST /room');
      let payload='';
      req.setEncoding('utf8');
      for await (const chunk of req) {
        payload+=chunk;
        check(payload.length<=8192,'Request too large');
      }
      res.end(JSON.stringify(update(JSON.parse(payload))));
    } catch(e) {
      res.statusCode=400;
      res.end(JSON.stringify({error:e.code || e instanceof SyntaxError?'Unable to process request':e.message}));
    }
  });
  server.on('close',()=>{clearInterval(timer);db.close()});
  return server;
}

if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  const host=process.env.ROOM_HOST || '127.0.0.1';
  rooms(new URL('./hangout.sqlite',import.meta.url)).listen(8787,host,()=>console.log('Hangout listening on',host,8787));
}
