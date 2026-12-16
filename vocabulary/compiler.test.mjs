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
