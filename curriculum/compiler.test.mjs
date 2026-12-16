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

import {extendCurriculum} from "./v4.mjs";
import {validJyutping} from "./jyutping.mjs";
test("Jyutping checks finals and checked tones without claiming lexical verification",()=>{
 for(const s of ["ngo5","m4","ng5","jyut6","sik1","aa3","oet6","gwong2"])assert.ok(validJyutping(s),s);
 for(const s of ["xyz3","ngqq5","sik2","jyut9","ngoo5",""])assert.ok(!validJyutping(s),s);
});
for(const language of languages){
 const fresh=()=>buildCurriculumV3(language,language==="finnish"?{}:buildCurriculum(language,read("v2/"+language+".txt")),read("v3/"+language+".txt"),read("v3/readers/"+language+".txt"));
 const source=read("v4/"+language+".txt"), readers=read("v4/readers/"+language+".txt");
 test(language+" - v4 concepts, controlled reading and deterministic practice",()=>{
   const {manifests}=fresh();
   const result=extendCurriculum(language,manifests,source,readers);
   assert.equal(result.stats.lessons,36);
   assert.equal(result.stats.readers,12);
   assert.equal(result.stats.dictations,90);
   assert.ok(result.stats.explicitNewGrammarEdges>0);
   assert.ok(result.stats.lexemes>15);
   assert.ok(result.stats.explicitVocabularyExamples>=result.stats.lexemes);
   assert.equal(result.stats.coverageMetric,"planned_surface_tokens_not_learner_mastery");
   assert.ok(result.stats.readerCoverage.every(r=>r.known===r.tokens));
   const seen=new Set(),words=new Set();
   for(const manifest of Object.values(result.manifests))for(const unit of manifest.units)for(const lesson of unit.lessons){
     for(const concept of lesson.learning_plan.grammar_concepts||[]){
       assert.ok(concept.prerequisite_ids.every(id=>seen.has(id)));
       assert.ok(!seen.has(concept.id));seen.add(concept.id);
     }
     for(const form of lesson.learning_plan.introduced_forms){assert.ok(!words.has(form.key));words.add(form.key)}
     for(const exercise of lesson.exercises){
       assert.ok((exercise.grammar_ids||[]).every(id=>seen.has(id)));
       if(exercise.type==="dictation")assert.ok(exercise.audio_text);
       if(exercise.type==="reading_comprehension")assert.ok(exercise.context_text);
     }
   }
   const twice=extendCurriculum(language,fresh().manifests,source,readers);
   assert.deepEqual(result,twice);
 });
 test(language+" - v4 rejects missing and unrelated vocabulary examples",()=>{
   assert.throws(()=>extendCurriculum(language,fresh().manifests,source.replace(/^X\|.*\n/m,""),readers),/missing explicit vocabulary example/);
   const wrong=source.replace(/^X\|[^|\n]+\|/m,"X|"+(language==="cantonese"?"我":"ZZZ unrelated")+"|");
   assert.throws(()=>extendCurriculum(language,fresh().manifests,wrong,readers),/vocabulary example|Jyutping/);
 });
 test(language+" - v4 rejects unlisted advanced reading tokens",()=>{
   const invalid=readers.replace(/R\|([^|\n]+)\|/,(_,s)=>"R|"+s+" "+(language==="cantonese"?"𠮶":"zzunknown")+"|");
   assert.throws(()=>extendCurriculum(language,fresh().manifests,source,invalid));
 });
 test(language+" - v4 rejects nonexistent concept dependencies",()=>{
   const invalid=source.replace(/^(@[^|\n]+\|[^|\n]+\|[^|\n]+\|[^|\n]+\|)[^|\n]+/m,"$1b2-99:1");
   assert.throws(()=>extendCurriculum(language,fresh().manifests,invalid,readers),/unknown concept prerequisite/);
 });
}

import {extendGrammarGraph} from "./grammar-graph.mjs";
import {morphologyForForm} from "./morphology.mjs";
for(const language of languages){
 const fresh=()=>extendCurriculum(language,buildCurriculumV3(language,language==="finnish"?{}:buildCurriculum(language,read("v2/"+language+".txt")),read("v3/"+language+".txt"),read("v3/readers/"+language+".txt")).manifests,read("v4/"+language+".txt"),read("v4/readers/"+language+".txt")).manifests;
 test(language+" - explicit draft prerequisites preserve IDs",()=>{
   const m=fresh(),source=read("grammar/"+language+".txt");
   const ids=x=>Object.values(x).flatMap(m=>m.units.flatMap(u=>u.lessons.flatMap(l=>[l.id,...l.exercises.map(e=>e.id),...l.learning_plan.grammar_concepts.map(c=>c.id)])));
   const old=ids(m),graph=extendGrammarGraph(language,m,source);
   assert.deepEqual(ids(m),old);
   assert.ok(graph.report.editorial_draft>10);
   assert.equal(graph.report.concepts,graph.report.editorial_draft+graph.report.explicit+graph.report.legacy_cluster);
   assert.deepEqual(graph,extendGrammarGraph(language,fresh(),source));
   const row=source.split("\n")[0].split("|");
   assert.throws(()=>extendGrammarGraph(language,fresh(),row[0]+"|"+row[0]+"|self"),/forward grammar prerequisite/);
   assert.throws(()=>extendGrammarGraph(language,fresh(),row[0]+"|no-such-key|unknown"),/forward grammar prerequisite/);
 });
}
test("morphological projections retain alternative readings and unknown labels",()=>{
 assert.deepEqual(morphologyForForm("german","1・3人称単数").analyses,[{person:1,number:"singular"},{person:3,number:"singular"}]);
 assert.deepEqual(morphologyForForm("finnish","複数部分格").analyses,[{case:"partitive",number:"plural"}]);
 assert.equal(morphologyForForm("swedish","スピーヌム（ha と完了時制を作る形）").analyses[0].verb_form,"supine");
 assert.equal(morphologyForForm("korean","主題").analyses[0].discourse_role,"topic");
 assert.equal(morphologyForForm("cantonese","方向補語").analyses[0].construction,"directional_complement");
 assert.deepEqual(morphologyForForm("german","unknown").unmapped_labels,["unknown"]);
});

import {attachSkills} from "./skills.mjs";
for(const language of languages){
 test(language+" - skill plan and self-check tasks preserve exercise IDs",()=>{
   const fresh=()=>extendCurriculum(language,buildCurriculumV3(language,language==="finnish"?{}:buildCurriculum(language,read("v2/"+language+".txt")),read("v3/"+language+".txt"),read("v3/readers/"+language+".txt")).manifests,read("v4/"+language+".txt"),read("v4/readers/"+language+".txt")).manifests;
   const source=JSON.parse(read("skills/"+language+".json"));
   const m=fresh(),lessons=Object.values(m).flatMap(m=>m.units.flatMap(u=>u.lessons));
   const before=lessons.map(l=>l.exercises.map(e=>e.id));
   const report=attachSkills(language,m,source);
   assert.equal(report.lessons,36);assert.equal(report.transfer_tasks,5);assert.equal(report.pronunciation_activities,3);
   assert.deepEqual(lessons.map(l=>l.exercises.map(e=>e.id)),before);
   for(const lesson of lessons){
     const plan=lesson.learning_plan.skill_plan;
     assert.deepEqual(plan.practice_groups.flatMap(g=>g.exercise_ids).sort(),lesson.exercises.map(e=>e.id).sort());
     assert.ok(plan.unassessed_skills.includes("spoken_interaction"));
   }
   const bad=structuredClone(source);bad.tasks[0].lesson_key="unknown";
   assert.throws(()=>attachSkills(language,fresh(),bad),/invalid transfer task/);
   const duplicate=structuredClone(source);duplicate.pronunciation.push(duplicate.pronunciation[0]);
   assert.throws(()=>attachSkills(language,fresh(),duplicate),/invalid skills ID/);
 });
}
