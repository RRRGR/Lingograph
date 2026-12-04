// Run: node --test curriculum/compiler.test.mjs
import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {buildCurriculum} from "./legacy.mjs";
import {buildCurriculumV3} from "./compiler.mjs";

const languages=["cantonese","german","korean","swedish","finnish"];
const read=path=>readFileSync(new URL(path,import.meta.url),"utf8");
for(const language of languages){
 const base=language==="finnish"?{}:buildCurriculum(language,read("v2/"+language+".txt"));
 const source=read("v3/"+language+".txt");
 const readers=read("v3/readers/"+language+".txt");
 test(language+" - grammar graph and prior vocabulary coverage",()=>{
   const {manifests,report}=buildCurriculumV3(language,base,source,readers);
   const introduced=new Set(),seen=new Set();
   assert.equal(report.grammar_nodes,30);
   assert.equal(report.readings.length,10);
   for(const manifest of Object.values(manifests))for(const unit of manifest.units)for(const lesson of unit.lessons){
     const plan=lesson.learning_plan;
     assert.ok(plan.prerequisite_lesson_ids.every(id=>seen.has(id)));
     for(const reading of plan.readings){
       const count=reading.tokens.filter(w=>introduced.has(w)).length;
       assert.equal(count,reading.planned_known_tokens);
       assert.ok(count/reading.tokens.length>=.98);
       const glosses=new Set(reading.vocabulary.map(x=>x.key));
       assert.ok(reading.tokens.every(w=>glosses.has(w)));
     }
     for(const word of plan.introduced_forms){assert.ok(!introduced.has(word.key));introduced.add(word.key);}
     seen.add(lesson.id);
   }
 });
 test(language+" - rejects a forward prerequisite",()=>{
   assert.throws(()=>buildCurriculumV3(language,base,source.replace(/D\|[^\n]*/,"D|b2-06"),readers),/unknown\/future prerequisite/);
 });
 test(language+" - rejects an unlisted reader token",()=>{
   const bad=readers.replace(/R\|([^|\n]+)\|/,(_,s)=>"R|"+s+" "+(language==="cantonese"?"𠮶":"zzunknown")+"|");
   assert.throws(()=>buildCurriculumV3(language,base,source,bad));
 });
}
