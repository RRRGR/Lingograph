import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {compile,languages} from "./compiler.mjs";
const read=p=>readFileSync(new URL(p,import.meta.url),"utf8");
const sources=Object.fromEntries(languages.map(l=>[l,read("core/"+l+".txt")]));
const evidence=JSON.parse(read("evidence/subtitle-ranks.json"));
test("all languages and levels, deterministic output, actual match counts",()=>{
 const r=compile(sources,evidence);
 assert.equal(r.entries.length,250);
 assert.deepEqual(r,compile(sources,evidence));
 assert.equal(r.report.matched.cantonese,0);
 assert.equal(Object.values(r.report.matched).reduce((a,b)=>a+b,0),188);
});
test("reject duplicate and incomplete rows",()=>{
 assert.throws(()=>compile({...sources,german:sources.german+"\n"+sources.german.trim().split("\n").at(-1)},evidence),/duplicate ID/);
 assert.throws(()=>compile({...sources,german:sources.german.replace("私はここにいます。","")},evidence),/missing content/);
});
test("reject invalid Cantonese tone or syllable count",()=>{
 assert.throws(()=>compile({...sources,cantonese:sources.cantonese.replace("ngo5|ngo5","ngo9|ngo5")},evidence),/Jyutping/);
 assert.throws(()=>compile({...sources,cantonese:sources.cantonese.replace("ngo5|ngo5","xyz3|ngo5")},evidence),/Jyutping/);
});
test("reject rank evidence not corresponding to listed form",()=>{
 const bad=structuredClone(evidence);
 bad.languages.german.ranks["ich.i"].form="wrong";
 assert.throws(()=>compile(sources,bad),/rank not a listed form/);
});

test("review reporting and corrected morphology preserve draft status",()=>{
 const r=compile(sources,evidence);
 assert.equal(r.report.independently_reviewed_entries,0);
 assert.equal(r.report.review_status_counts.ai_draft,250);
 assert.ok(Object.values(r.report.level_counts).every(b=>Object.values(b).every(n=>n===10)));
 const vara=r.entries.find(e=>e.id==="swedish.vara.be");
 assert.ok(vara.forms.find(f=>f.display==="varit").features.includes("スピーヌム"));
 const parempi=r.entries.find(e=>e.id==="finnish.parempi.better");
 assert.ok(!parempi.forms.some(f=>f.display==="paremmin"));
});

import {auditVocabulary} from "./audit.mjs";
const ledger=JSON.parse(read("review/records.json"));
test("review ledger covers current entries without upgrading draft status",()=>{
 const result=auditVocabulary(compile(sources,evidence).entries,ledger);
 assert.equal(result.review_report.screened,250);
 assert.equal(result.review_report.independently_reviewed,0);
 assert.ok(result.entries.every(e=>e.review_status==="ai_draft"&&e.editorial_review));
 assert.equal(result.lexicon.lexemes.flatMap(l=>l.senses).length,250);
 assert.deepEqual(result,auditVocabulary(compile(sources,evidence).entries,ledger));
});
test("review ledger rejects stale and orphaned reviews",()=>{
 const entries=compile(sources,evidence).entries;
 const stale=structuredClone(ledger);stale.records[0].snapshot.meaning_ja="changed";
 assert.throws(()=>auditVocabulary(entries,stale),/stale vocabulary review/);
 const orphan=structuredClone(ledger);orphan.records[0].id="unknown";
 assert.throws(()=>auditVocabulary(entries,orphan),/unknown or duplicate review ID/);
 const duplicate=structuredClone(ledger);duplicate.records.push(duplicate.records[0]);
 assert.throws(()=>auditVocabulary(entries,duplicate),/unknown or duplicate review ID/);
});

test("structured morphology preserves source labels and review snapshots",()=>{
 const raw=compile(sources,evidence).entries;
 const r=auditVocabulary(raw,ledger);
 assert.deepEqual(r.entries.map(e=>e.id),raw.map(e=>e.id));
 const book=r.entries.find(e=>e.id==="german.buch.book");
 assert.equal(book.lexical_features.gender,"neuter");
 assert.equal(book.forms[0].features,"複数");
 assert.equal(book.forms[0].morphology.analyses[0].number,"plural");
 assert.ok(r.entries.flatMap(e=>e.forms).every(f=>f.morphology.status==="mapped"));
});

import {mergeExpansion,annotateExpansion} from "./expansion.mjs";
const batch={id:"v6-01",sources:Object.fromEntries(languages.map(l=>[l,read("batches/v6-01/"+l+".txt")]))};
test("V6 batch adds 125 distinct beginner entries and preserves published content",()=>{
 const old=compile(sources,evidence),expansion=mergeExpansion(sources,[batch]),raw=compile(expansion.sources,evidence);
 assert.equal(raw.entries.length,375);
 assert.deepEqual(raw.report.matched,old.report.matched);
 const nextById=new Map(raw.entries.map(e=>[e.id,e]));
 for(const e of old.entries){const next=nextById.get(e.id);assert.ok(next);assert.deepEqual({...next,editorial_order:e.editorial_order},e);}
 for(const l of languages){assert.deepEqual(raw.report.level_counts[l],{a0:20,a1:25,a2:10,b1:10,b2:10});}
 const audited=auditVocabulary(raw.entries,ledger),report=annotateExpansion(audited,expansion.selections);
 assert.equal(report.added,125);
 assert.equal(audited.review_report.screened,250);
 assert.equal(audited.review_report.unscreened,125);
 const newEntries=audited.entries.filter(e=>e.selection);
 assert.equal(newEntries.length,125);
 assert.ok(newEntries.every(e=>e.editorial_review===null&&e.review_status==="ai_draft"&&e.selection.frequency_status==="not_checked"));
 assert.ok(newEntries.flatMap(e=>e.forms).every(f=>f.morphology.status==="mapped"));
 assert.equal(newEntries.find(e=>e.id==="german.bahnhof.station").lexical_features.gender,"masculine");
 const again=auditVocabulary(compile(mergeExpansion(sources,[batch]).sources,evidence).entries,ledger);
 assert.deepEqual(report,annotateExpansion(again,expansion.selections));assert.deepEqual(again,audited);
});
test("V6 rejects duplicates and invalid selection topics",()=>{
 const duplicate={...batch,sources:{...batch.sources,german:batch.sources.german+"\n"+batch.sources.german.trim().split("\n")[0]}};
 assert.throws(()=>mergeExpansion(sources,[duplicate]),/duplicate batch lemma/);
 const invalid={...batch,sources:{...batch.sources,german:batch.sources.german.replace("|interaction|","|unknown|")}};
 assert.throws(()=>mergeExpansion(sources,[invalid]),/invalid beginner batch row/);
});

const batch2={id:"v6-02",sources:Object.fromEntries(languages.map(l=>[l,read("batches/v6-02/"+l+".txt")]))};
test("V6 batch 02 adds 150 entries without changing prior content or review records",()=>{
 const first=mergeExpansion(sources,[batch]),second=mergeExpansion(sources,[batch,batch2]);
 const old=auditVocabulary(compile(first.sources,evidence).entries,ledger),raw=compile(second.sources,evidence);
 annotateExpansion(old,first.selections);
 const next=auditVocabulary(raw.entries,ledger),report=annotateExpansion(next,second.selections);
 assert.equal(next.entries.length,525);
 assert.equal(report.batches["v6-01"].total,125);
 assert.equal(report.batches["v6-02"].total,150);
 assert.equal(next.review_report.screened,250);
 assert.equal(next.review_report.unscreened,275);
 assert.equal(Object.values(raw.report.matched).reduce((a,b)=>a+b,0),188);
 const byId=new Map(next.entries.map(e=>[e.id,e]));
 for(const e of old.entries)assert.deepEqual({...byId.get(e.id),editorial_order:e.editorial_order},e);
 for(const l of languages)assert.deepEqual(raw.report.level_counts[l],{a0:35,a1:40,a2:10,b1:10,b2:10});
 const added=next.entries.filter(e=>e.selection?.batch==="v6-02");
 assert.equal(added.length,150);
 assert.ok(added.every(e=>e.review_status==="ai_draft"&&!e.editorial_review&&e.selection.frequency_status==="not_checked"));
 assert.ok(added.flatMap(e=>e.forms).every(f=>f.morphology.status==="mapped"));
 assert.equal(byId.get("finnish.maanantai.weekday").forms[0].morphology.analyses[0].case,"essive");
 assert.equal(byId.get("korean.셋.number").forms[0].display,"세");
 const again=auditVocabulary(compile(second.sources,evidence).entries,ledger);
 assert.deepEqual(annotateExpansion(again,second.selections),report);
 assert.deepEqual(again,next);
});
test("V6 rejects a duplicate from a previously published batch",()=>{
 const duplicate={...batch2,sources:{...batch2.sources,german:batch2.sources.german+"\n"+batch.sources.german.trim().split("\n")[0]}};
 assert.throws(()=>mergeExpansion(sources,[batch,duplicate]),/duplicate batch lemma/);
});

const batch3={id:"v6-03",sources:Object.fromEntries(languages.map(l=>[l,read("batches/v6-03/"+l+".txt")]))};
test("V6 batch 03 extends calendar, numbers and daily-life vocabulary without replacing prior entries",()=>{
 const first=mergeExpansion(sources,[batch,batch2]),second=mergeExpansion(sources,[batch,batch2,batch3]);
 const old=auditVocabulary(compile(first.sources,evidence).entries,ledger),raw=compile(second.sources,evidence);
 annotateExpansion(old,first.selections);
 const next=auditVocabulary(raw.entries,ledger),report=annotateExpansion(next,second.selections);
 assert.equal(next.entries.length,775);
 assert.equal(report.batches["v6-01"].total,125);
 assert.equal(report.batches["v6-02"].total,150);
 assert.equal(report.batches["v6-03"].total,250);
 assert.equal(next.review_report.screened,250);
 assert.equal(next.review_report.unscreened,525);
 assert.equal(Object.values(raw.report.matched).reduce((a,b)=>a+b,0),188);
 const byId=new Map(next.entries.map(e=>[e.id,e]));
 for(const e of old.entries)assert.deepEqual({...byId.get(e.id),editorial_order:e.editorial_order},e);
 for(const l of languages)assert.deepEqual(raw.report.level_counts[l],{a0:55,a1:70,a2:10,b1:10,b2:10});
 const added=next.entries.filter(e=>e.selection?.batch==="v6-03");
 assert.equal(added.length,250);
 assert.ok(added.every(e=>e.review_status==="ai_draft"&&!e.editorial_review&&e.selection.frequency_status==="not_checked"));
 assert.ok(added.flatMap(e=>e.forms).every(f=>f.morphology.status==="mapped"));
 for(const l of ["german","swedish","finnish"])assert.equal(added.filter(e=>e.language===l&&e.sense_id==="month-name").length,12);
 assert.equal(added.filter(e=>e.language==="korean"&&e.sense_id.startsWith("sino-")).length,10);
 assert.equal(byId.get("finnish.tammikuu.month-name").forms[0].morphology.analyses[0].case,"partitive");
 assert.equal(byId.get("german.flughafen.airport").lexical_features.gender,"masculine");
 const again=auditVocabulary(compile(second.sources,evidence).entries,ledger);
 assert.deepEqual(annotateExpansion(again,second.selections),report);
 assert.deepEqual(again,next);
});
test("V6 batch 03 rejects a duplicate from batch 02",()=>{
 const duplicate={...batch3,sources:{...batch3.sources,german:batch3.sources.german+"\n"+batch2.sources.german.trim().split("\n")[0]}};
 assert.throws(()=>mergeExpansion(sources,[batch,batch2,duplicate]),/duplicate batch lemma/);
});
