"use strict";
const fs = require("node:fs");
const path = require("node:path");
const start = new Date("2027-01-02T13:35:20+08:00");
const maxBatch = 20;

// Only direct body text; never visit attachments or nested forwarded messages.
function textPart(node) {
  if (!node || node.disposition === "attachment" || node.dispositionParameters?.filename || node.parameters?.name) return [];
  if (node.type.startsWith("multipart/")) return (node.childNodes || []).flatMap(textPart);
  if (node.type === "text/plain" || node.type === "text/html") return [node];
  return [];
}
function parseAllowedSenders(text) {
  const addresses = text.trim().split(/\r?\n/).map(a=>a.toLowerCase());
  const allowed = new Set(addresses);
  if (addresses.length !== 2 || allowed.size !== 2 || addresses.some(a=>!(/^[A-Za-z0-9._+-]+@qq\.com$/i.test(a)))) {
    throw Error("invalid sender enrollment");
  }
  return allowed;
}
function readAllowedSenders(file) {
  const st = fs.statSync(file);
  if (!st.isFile() || st.uid !== process.getuid() || (st.mode & 0o077) !== 0 || st.size > 1024) throw Error("invalid sender enrollment file");
  return parseAllowedSenders(fs.readFileSync(file,"utf8"));
}
function exactSender(m, allowedSenders) {
  const from = m.envelope?.from;
  if (!Array.isArray(from) || from.length !== 1 || typeof from[0]?.address !== "string") return null;
  const address = from[0].address.toLowerCase();
  return allowedSenders.has(address) ? address : null;
}
async function searchAliases(client, previous, snapshot, allowedSenders) {
  // QQ's IMAP OR may omit matches. Query both addresses separately on one
  // connection. Freeze the upper UID bound so a message arriving between
  // the two searches is neither skipped nor mistakenly checkpointed.
  if (snapshot <= previous) return [];
  const results = new Set();
  for (const from of allowedSenders) {
    const query = {from,since:start,uid:`${previous+1}:${snapshot}`};
    const found = await client.search(query,{uid:true});
    if (!Array.isArray(found)) throw Error("search unavailable");
    for (const uid of found) {
      if (!Number.isSafeInteger(uid)) throw Error("invalid search UID");
      if (uid > previous && uid <= snapshot) results.add(uid);
    }
  }
  return [...results];
}
function batchCursor(uids, previous, snapshot) {
  const pending = [...new Set(uids.filter(uid=>uid>previous))].sort((a,b)=>a-b);
  const batch = pending.slice(0,maxBatch);
  const more = batch.length < pending.length;
  const end = more ? batch.at(-1) : Math.max(snapshot,previous,...batch);
  return {batch,more,end};
}
// Results are observations only: mailbox headers do not prove exact sender authorization.
function evidence(headers) {
  const raw = (headers || Buffer.alloc(0)).toString("utf8").replace(/\r?\n[ \t]+/g," ");
  const results = raw.split(/\r?\n/).filter(s=>/^Authentication-Results:/i.test(s));
  return {
    status:"unverified",
    authentication_results_present:results.length>0,
    reported_authserv_ids:results.map(s=>s.slice(s.indexOf(":")+1).trim().split(";")[0].trim()).filter(s=>/^[a-zA-Z0-9.-]{1,120}$/.test(s)).slice(0,4),
    reported_dkim_pass:results.some(s=>/\bdkim=pass\b/i.test(s)),
    reported_spf_pass:results.some(s=>/\bspf=pass\b/i.test(s)),
    reported_dmarc_pass:results.some(s=>/\bdmarc=pass\b/i.test(s)),
    qq_internal_header_present:/^X-QQ-(?:MAIL|SSF|MID|FEMD|SENT|FROM|SENDER|PRECELI|CHECK)/im.test(raw)
  };
}
function parseCursor(args) {
  if (args.length !== 1 || !/^[1-9]\d{0,9}:\d{1,10}$/.test(args[0])) throw Error("invalid cursor");
  const [validity, num] = args[0].split(":");
  const uid = Number(num);
  if (Number(validity) > 4294967295 || !Number.isSafeInteger(uid) || uid > 4294967295) throw Error("invalid cursor");
  return {validity,uid};
}
function checkpointStatus(checkpoint, validity, snapshot) {
  if (!/^[1-9]\d{0,9}$/.test(validity) || Number(validity)>4294967295 ||
      !Number.isSafeInteger(snapshot) || snapshot < 0 || snapshot > 4294967295) throw Error("UID snapshot unavailable");
  return checkpoint.validity === validity && checkpoint.uid <= snapshot;
}
async function main() {
  const args = process.argv.slice(5);
  if (args.length === 1 && args[0] === "--help") {
    console.log("Usage: qq-mail-poll UIDVALIDITY:UID (JSON result; preserve cursor on error)");
    return;
  }
  let checkpoint;
  try { checkpoint = parseCursor(args); }
  catch { console.error("Usage: qq-mail-poll UIDVALIDITY:UID"); process.exitCode=2; return; }
  const {ImapFlow} = require(path.join(process.argv[2], "imapflow"));
  const {convert} = require(path.join(process.argv[2], "html-to-text"));
  // The runtime fallback preserves old in-flight launcher calls during migration.
  const aliasesPath = process.env.QQ_MAIL_ALIASES_FILE || `/run/user/${process.getuid()}/qq-mail-now/aliases`;
  const allowedSenders = readAllowedSenders(aliasesPath);
  const address = fs.readFileSync(process.argv[3],"utf8").trim();
  const auth = fs.readFileSync(process.argv[4],"utf8").trim();
  if (!/^[A-Za-z0-9._+-]+@(?:qq\.com|foxmail\.com|vip\.qq\.com)$/i.test(address) || !/^[A-Za-z0-9]{16}$/.test(auth)) throw Error("invalid credentials");
  const client = new ImapFlow({host:"imap.qq.com",port:993,secure:true,auth:{user:address,pass:auth,loginMethod:"LOGIN"},clientInfo:{name:"qq-email-mcp",version:"0.1.0"},disableAutoIdle:true,logger:false,connectionTimeout:20000,greetingTimeout:20000,socketTimeout:40000,tls:{rejectUnauthorized:true}});
  client.on("error",()=>{});
  try {
    await client.connect();
    await client.mailboxOpen("INBOX",{readOnly:true});
    const validity=String(client.mailbox.uidValidity);
    const snapshot=client.mailbox.uidNext-1;
    if (!checkpointStatus(checkpoint,validity,snapshot)) {
      console.log(JSON.stringify({status:"reset_required",cursor:args[0],observed_uidvalidity:validity,more:false,messages:[]}));
      console.error("Mailbox cursor no longer matches; manual reconciliation required. No mail searched.");
      process.exitCode=3;
      return;
    }
    const previous=checkpoint.uid;
    const uids=await searchAliases(client,previous,snapshot,allowedSenders);
    const {batch,more,end}=batchCursor(uids,previous,snapshot);
    const messages=[];
    for (const uid of batch) {
      const m=await client.fetchOne(String(uid),{uid:true,envelope:true,internalDate:true,bodyStructure:true,headers:["authentication-results","x-qq-mailer","x-qq-ssf","x-qq-mid","x-qq-femd","x-qq-sent","x-qq-from","x-qq-sender","x-qq-preceli","x-qq-check"]},{uid:true});
      if (!m || m.uid !== uid) throw Error("message metadata unavailable");
      const sender = exactSender(m,allowedSenders);
      if (!sender) continue;
      if (!m.internalDate || !Number.isFinite(new Date(m.internalDate).getTime())) throw Error("message date unavailable");
      if (new Date(m.internalDate)<start) continue;
      const parts=textPart(m.bodyStructure);
      const part=parts.find(n=>n.type==="text/plain") || parts.find(n=>n.type==="text/html");
      let body="", truncated=false;
      if (part) {
        const data=await client.download(String(uid),part.part || "1",{uid:true,maxBytes:16384,chunkSize:16384});
        if (!data.content) throw Error("text unavailable");
        const chunks=[];
        for await (const chunk of data.content) chunks.push(chunk);
        const bytes=Buffer.concat(chunks);
        body=bytes.toString("utf8");
        if (part.type==="text/html") body=convert(body,{wordwrap:false,selectors:[{selector:"img",format:"skip"},{selector:"a",options:{ignoreHref:true}}]});
        truncated=bytes.length>=16384 || body.length>8000;
        body=body.slice(0,8000);
      }
      messages.push({id:`${validity}:${uid}`,message_id:m.envelope.messageId||null,sender,received_at:new Date(m.internalDate).toISOString(),subject:(m.envelope.subject||"").slice(0,500),authentication:evidence(m.headers),body,body_truncated:truncated,is_untrusted:true});
    }
    console.log(JSON.stringify({cursor:`${validity}:${end}`,more,messages}));
  } finally {client.close();}
}
if (require.main === module) {
  main().catch(()=>{console.error("QQ poll could not complete; preserve previous cursor and retry later.");process.exitCode=1;});
} else {
  module.exports = {parseAllowedSenders,readAllowedSenders,exactSender,searchAliases,batchCursor,parseCursor,checkpointStatus};
}
