"use strict";
const assert = require("node:assert/strict");
const {parseAllowedSenders,readAllowedSenders,exactSender: rawExactSender,searchAliases: rawSearchAliases,batchCursor,parseCursor,checkpointStatus} = require("../home/qq-mail-poll.cjs");
assert.deepEqual(parseCursor(["1780012345:6"]),{validity:"1780012345",uid:6});
for (const args of [[],[""],["","extra"],["0:0"],["4294967296:0"],["1:4294967296"],["1:2","extra"],["-1:2"]]) assert.throws(()=>parseCursor(args), /invalid cursor/);
assert.equal(checkpointStatus(parseCursor(["123:6"]),"123",10),true);
assert.equal(checkpointStatus(parseCursor(["123:6"]),"124",10),false);
assert.equal(checkpointStatus(parseCursor(["123:6"]),"123",5),false);
assert.throws(()=>checkpointStatus(parseCursor(["123:6"]),"123",NaN));
const allowed = parseAllowedSenders("synthetic@qq.com\n1000000001@qq.com");
assert.deepEqual([...allowed],["synthetic@qq.com","1000000001@qq.com"]);
assert.deepEqual([...parseAllowedSenders("SYNTHETIC@QQ.COM\n1000000001@QQ.COM\n")],[...allowed]);
for (const invalid of ["", "synthetic@qq.com", "synthetic@qq.com\nSYNTHETIC@QQ.COM", "synthetic@qq.com\nother@evil.test", "synthetic@qq.com\n1000000001@qq.com\nthird@qq.com"]) assert.throws(()=>parseAllowedSenders(invalid),/invalid sender enrollment/);
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const dir=fs.mkdtempSync(path.join(os.tmpdir(),"qq-poll-test-"));
try {
  const file=path.join(dir,"aliases");
  fs.writeFileSync(file,"synthetic@qq.com\n1000000001@qq.com",{mode:0o600});
  assert.deepEqual([...readAllowedSenders(file)],[...allowed]);
  fs.chmodSync(file,0o644);
  assert.throws(()=>readAllowedSenders(file),/invalid sender enrollment file/);
  assert.throws(()=>readAllowedSenders(path.join(dir,"missing")));
} finally { fs.rmSync(dir,{recursive:true,force:true}); }
const exactSender=m=>rawExactSender(m,allowed);
const searchAliases=(client,previous,snapshot)=>rawSearchAliases(client,previous,snapshot,allowed);
const input = (...addresses) => ({envelope:{from:addresses.map(address=>({address}))}});
assert.equal(exactSender(input("synthetic@qq.com")), "synthetic@qq.com");
assert.equal(exactSender(input("1000000001@qq.com")), "1000000001@qq.com");
assert.equal(exactSender(input("SYNTHETIC@QQ.COM")), "synthetic@qq.com");
assert.equal(exactSender(input("1000000001@QQ.COM")), "1000000001@qq.com");
for (const spoof of ["synthetic@qq.com.example", "mysynthetic@qq.com", "1000000001@qq.com.evil", "01000000001@qq.com", "synthetic@qq.com "]) assert.equal(exactSender(input(spoof)), null);
assert.equal(exactSender(input("synthetic@qq.com","1000000001@qq.com")), null);
assert.equal(exactSender(input("1000000001@qq.com","unknown@qq.com")), null);
assert.equal(exactSender(input()), null);
assert.equal(exactSender({envelope:{from:[{name:"synthetic@qq.com",address:"unknown@qq.com"}]}}),null);
assert.deepEqual(batchCursor([6,8,7,8],6,10),{batch:[7,8],more:false,end:10});
assert.deepEqual(batchCursor([],6,10),{batch:[],more:false,end:10});
assert.deepEqual(batchCursor([6],6,6),{batch:[],more:false,end:6});
const pending=Array.from({length:22},(_,i)=>i+7);
assert.deepEqual(batchCursor(pending,6,32),{batch:pending.slice(0,20),more:true,end:26});
assert.deepEqual(batchCursor(pending,26,32),{batch:[27,28],more:false,end:32});
async function testSearch() {
  const queries=[];
  const fake={async search(query,options) {
    queries.push({query,options});
    // Reproduce QQ OR bug: OR would yield only UID 6.
    if (query.or) return [6];
    return query.from === "synthetic@qq.com" ? [5,5,7] : [6,6];
  }};
  assert.deepEqual(await searchAliases(fake,4,6),[5,6]);
  assert.deepEqual(queries,[
    {query:{from:"synthetic@qq.com",since:new Date("2027-01-02T13:35:20+08:00"),uid:"5:6"},options:{uid:true}},
    {query:{from:"1000000001@qq.com",since:new Date("2027-01-02T13:35:20+08:00"),uid:"5:6"},options:{uid:true}}
  ]);
  assert.deepEqual(await searchAliases(fake,6,6),[]);
  assert.equal(queries.length,2);
  await assert.rejects(searchAliases({async search(q) {return q.from==="synthetic@qq.com"?[5]:false;}},4,6),/search unavailable/);
  await assert.rejects(searchAliases({async search(q) {if(q.from==="synthetic@qq.com") return [5]; throw Error("connection lost");}},4,6),/connection lost/);
  console.log("QQ aliases, separate-search OR regression, snapshot, partial-failure rejection and cursor dedupe verified");
}
testSearch().catch(e=>{console.error(e);process.exitCode=1;});
