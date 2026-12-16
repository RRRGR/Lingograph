import {validJyutping} from "../curriculum/jyutping.mjs";
export const languages=["cantonese","german","korean","swedish","finnish"];
export const levels=["a0","a1","a2","b1","b2"];
const assert=(ok,message)=>{if(!ok)throw Error(message)};
const normalized=s=>s.normalize("NFC").trim();
function checkJyut(text,reading){
 assert(validJyutping(reading),"bad Jyutping: "+text);
 assert((text.match(/\p{Script=Han}/gu)||[]).length===reading.split(" ").length,"Jyutping length: "+text);
}
export function compile(sources,evidence) {
 const entries=[],ids=new Set(),counts={},matched={};
 for(const language of languages){
  const yue=language==="cantonese";
  let order=0,last=-1;counts[language]=0;matched[language]=0;
  for(const [index,row] of sources[language].trim().split(/\r?\n/u).entries()){
   if(!row.trim())continue;
   const [level,lemma,pos,sense,meaning,forms,usage,example,translation,reading,exampleReading]=row.split("|").map(normalized);
   assert(row.split("|").length===(yue?11:9),language+":"+ (index+1)+" wrong fields");
   assert(levels.includes(level)&&levels.indexOf(level)>=last,language+" invalid level order");
   last=levels.indexOf(level);
   assert([lemma,pos,sense,meaning,usage,example,translation].every(Boolean),"missing content "+language+":"+index);
   assert(/^[a-z][a-z-]*$/u.test(sense)&&/^[a-z-]+$/u.test(pos),"invalid sense or POS "+lemma);
   const id=language+"."+lemma.toLowerCase().replace(/\s+/gu,"-")+"."+sense;
   assert(!ids.has(id),"duplicate ID "+id);ids.add(id);
   const map=new Map();
   for(const f of forms?forms.split(";"):[]){
    const parts=f.split("=").map(normalized);
    assert(parts.length===2&&parts.every(Boolean),"bad form "+lemma+" "+f);
    map.set(parts[0],map.has(parts[0])?map.get(parts[0])+" / "+parts[1]:parts[1]);
   }
   const inflections=[...map].map(([display,features])=>({display,features}));
   if(yue){checkJyut(lemma,reading);checkJyut(example,exampleReading);}
   entries.push({id,language,level,lemma,part_of_speech:pos,sense_id:sense,meaning_ja:meaning,forms:inflections,usage_ja:usage,example,example_translation_ja:translation,reading:reading||null,example_reading:exampleReading||null,editorial_order:++order,review_status:"ai_draft",origin:"original"});
   counts[language]++;
   const hit=evidence.languages[language]?.ranks[lemma+"."+sense];
   if(hit){assert(Number.isInteger(hit.rank)&&hit.rank>0&&hit.rank<=50000,"invalid rank "+lemma);assert([lemma,...inflections.map(f=>f.display)].map(s=>s.toLowerCase()).includes(hit.form),"rank not a listed form "+lemma);matched[language]++;}
  }
  assert(levels.every(l=>entries.some(e=>e.language===language&&e.level===l)),"missing level "+language);
 }
 const levelCounts=Object.fromEntries(languages.map(language=>[language,Object.fromEntries(levels.map(level=>[level,entries.filter(e=>e.language===language&&e.level===level).length]))]));
 return {entries,report:{version:1,counts,matched,total:entries.length,review_status:"ai_draft",corpus_match_kind:"subtitle surface form, not lemma rank; Cantonese not bundled",level_counts:levelCounts,review_status_counts:{ai_draft:entries.length},independently_reviewed_entries:0,pronunciation_check:"Jyutping spelling and syllable count only; lexical readings not verified"}};
}
