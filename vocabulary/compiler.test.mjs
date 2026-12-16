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
