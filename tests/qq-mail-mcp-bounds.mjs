import assert from "node:assert/strict";
import {join} from "node:path";
import {pathToFileURL} from "node:url";

const dist = process.argv[2];
const {ImapAdapter} = await import(pathToFileURL(join(dist,"adapters/imap-adapter.js")));
const {MailService} = await import(pathToFileURL(join(dist,"mail/mail-service.js")));
const {encodeMessageRef} = await import(pathToFileURL(join(dist,"domain/message-ref.js")));

const raw = Buffer.from("From: synthetic-sender@example.test\r\nTo: synthetic-owner@example.test\r\nSubject: synthetic subject\r\nMessage-ID: <synthetic@example.test>\r\nDate: Thu, 1 Jan 2026 12:00:00 +0000\r\n\r\nA synthetic body.");
const header = raw.subarray(0, raw.indexOf("\r\n\r\n")+4);
const structure = {type:"multipart/mixed",childNodes:[{type:"text/plain",part:"1"},{type:"application/octet-stream",part:"2",disposition:"attachment"}]};
const calls=[];
let advertised=raw.length, partial=raw;
const fake={
  on(){},
  async fetchOne(uid, query, options) {
    assert.equal(options.uid,true); calls.push({uid, query});
    if (query.headers) {
      assert.equal(query.source,undefined); assert.equal(query.bodyParts,undefined);
      return {uid:+uid,headers:header,bodyStructure:structure,flags:new Set(),internalDate:new Date()};
    }
    if (query.source) {
      assert.equal(typeof query.source,"object");
      assert.equal(query.source.maxLength,advertised+1);
      return {uid:+uid,size:advertised,source:partial,flags:new Set(),bodyStructure:structure};
    }
    assert.deepEqual(query,{uid:true,size:true});
    return {uid:+uid,size:advertised};
  },
  async fetchAll(uids, query, options) {
    assert.equal(options.uid,true); calls.push({uids,query});
    assert.equal(query.source,undefined);
    return uids.map(uid=>({uid,size:advertised}));
  }
};
const imap = new ImapAdapter({host:"unused.invalid",port:993,secure:true,user:"synthetic",password:"synthetic"},()=>fake);
imap.run = async fn=>fn();
imap.openFolder = async ()=>({path:"INBOX",exists:1,uidValidity:"123",uidNext:2});
const config={permissions:{read:true,draft:false,update:false,send:false},security:{attachmentDir:"/unused",allowRemoteImages:false}};
const service = new MailService({config,imap,smtp:{},audit:{write:async()=>{}}});
const ref=encodeMessageRef({folder:"INBOX",uidValidity:"123",uid:1});
const meta=await service.get({messageRef:ref,mode:"metadata"});
assert.equal(meta.subject,"synthetic subject"); assert.equal(meta.hasAttachments,true);
assert.equal(meta.attachmentCount,1); assert.deepEqual(meta.attachments,[]);
assert.equal(calls.length,1); assert.ok(calls[0].query.headers);
assert.equal(meta.text,undefined);
calls.length=0;
const text=await service.get({messageRef:ref,mode:"text"});
assert.equal(text.text,"A synthetic body.");
assert.equal(calls.length,2);
assert.deepEqual(calls[0].query,{uid:true,size:true});
assert.equal(calls[1].query.source.maxLength,raw.length+1);
calls.length=0;
advertised=2*1024*1024+1;
await assert.rejects(()=>service.get({messageRef:ref,mode:"agent"}),/budget/);
assert.equal(calls.length,1); assert.equal(calls[0].query.source,undefined);
calls.length=0;
await assert.rejects(()=>service.get({messageRef:ref,mode:"thread"}),/budget/);
assert.equal(calls.length,1);
calls.length=0;
advertised=2*1024*1024;
await assert.rejects(()=>imap.fetchMessages([1,2,3,4]),/budget/);
assert.equal(calls.length,1); assert.equal(calls[0].query.source,undefined);
advertised=raw.length;
partial=raw.subarray(0,raw.length-1);
await assert.rejects(()=>imap.fetchMessage(1),/source incomplete/);
partial=raw;
advertised=undefined;
await assert.rejects(()=>imap.fetchMessage(1),/size unavailable/);
advertised=raw.length;
imap.search=async ()=>[1];
calls.length=0;
const thread=await service.get({messageRef:ref,mode:"thread"});
assert.equal(thread.messages.length,1);
assert.equal(calls.filter(c=>c.query.source).length,1);
// Header-only mode cannot fall back to fetching the full source.
const saved=imap.fetchMetadata; imap.fetchMetadata=undefined;
await assert.rejects(()=>service.get({messageRef:ref,mode:"metadata"}), /Header-only/);
imap.fetchMetadata=saved;
console.log("Synthetic metadata-only, raw-size preflight, bounded PEEK, fail-closed oversized/missing/mismatch and thread no-double-fetch passed");
