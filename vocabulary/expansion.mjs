// Versioned, independently authored beginner batches. No corpus rank is inferred.
const topics = {
 interaction:"日常の挨拶・自己紹介・意思の伝達",
 questions:"身近な人・物・場所・量の質問",
 numbers:"数量を伝える",
 food:"食事・飲み物の選択",
 shopping:"値段・買い物・注文",
 time:"日付や時点について話す",
 people:"家族・友人について話す",
 places:"身近な場所を尋ねる・伝える",
 transport:"移動手段を伝える",
 body:"体の部位・体調を伝える",
 routine:"毎日の動作・生活習慣を伝える",
 function:"基本文をつなぐ・関係を表す",
 description:"物の性質・値段・状態を表す"
};
const gender = {
 german:{Entschuldigung:"feminine",Geld:"neuter",Brot:"neuter",Familie:"feminine",Bahnhof:"masculine",Bus:"masculine",Montag:"masculine",Dienstag:"masculine",Mittwoch:"masculine",Donnerstag:"masculine",Freitag:"masculine",Samstag:"masculine",Sonntag:"masculine",Uhr:"feminine",Vater:"masculine",Mutter:"feminine",Bruder:"masculine",Schwester:"feminine",Hand:"feminine",Auge:"neuter",Kopf:"masculine",Januar:"masculine",Februar:"masculine",März:"masculine",April:"masculine",Mai:"masculine",Juni:"masculine",Juli:"masculine",August:"masculine",September:"masculine",Oktober:"masculine",November:"masculine",Dezember:"masculine",Minute:"feminine",Stunde:"feminine",Woche:"feminine",Jahr:"neuter",Reis:"masculine",Ei:"neuter",Milch:"feminine",Tee:"masculine",Kaffee:"masculine",Fleisch:"neuter",Fisch:"masculine",Gemüse:"neuter",Obst:"neuter",Restaurant:"neuter",Supermarkt:"masculine",Krankenhaus:"neuter",Toilette:"feminine",Fahrkarte:"feminine",Zug:"masculine",Flughafen:"masculine"},
 swedish:{bröd:"neuter",familj:"common",station:"common",buss:"common",måndag:"common",tisdag:"common",onsdag:"common",torsdag:"common",fredag:"common",lördag:"common",söndag:"common",klocka:"common",pappa:"common",mamma:"common",bror:"common",syster:"common",hand:"common",öga:"neuter",huvud:"neuter",minut:"common",timme:"common",vecka:"common",år:"neuter",ris:"neuter",ägg:"neuter",mjölk:"common",te:"neuter",kaffe:"neuter",kött:"neuter",fisk:"common",grönsak:"common",frukt:"common",restaurang:"common",mataffär:"common",sjukhus:"neuter",toalett:"common",biljett:"common",tåg:"neuter",flygplats:"common"}
};
const levels=["a0","a1","a2","b1","b2"];
const nonempty=s=>typeof s==="string"&&s.trim().length>0;
const normalized=s=>s.normalize("NFC").trim();
const lemmaKey=s=>normalized(s).toLowerCase().replace(/\s+/gu,"-");
export function mergeExpansion(core, batches) {
 const sources={}, selections={};
 const names=Object.keys(core);
 if(!Array.isArray(batches)||new Set(batches.map(b=>b.id)).size!==batches.length)throw Error("invalid or duplicate vocabulary batch");
 for(const b of batches)if(!/^v[0-9]+-[0-9]+$/.test(b.id)||!b.sources||Object.keys(b.sources).length!==names.length||names.some(l=>typeof b.sources[l]!=="string"))throw Error("invalid vocabulary batch "+b.id);
 for(const language of names){
  const oldRows=core[language].trim().split(/\r?\n/u).filter(Boolean);
  const seen=new Set(oldRows.map(r=>lemmaKey(r.split("|")[1])));
  const byLevel=new Map(levels.map(l=>[l,oldRows.filter(r=>r.split("|")[0]===l)]));
  for(const b of batches)for(const row of b.sources[language].trim().split(/\r?\n/u).filter(Boolean)){
   const parts=row.split("|").map(normalized);
   const [level,topic,lemma,pos,sense]=parts;
   if(!["a0","a1"].includes(level)||!Object.hasOwn(topics,topic)||!nonempty(lemma)||!nonempty(sense)||parts.length!==(language==="cantonese"?12:10))throw Error("invalid beginner batch row "+language+" "+row);
   const key=lemmaKey(lemma);
   if(seen.has(key))throw Error("duplicate batch lemma "+language+" "+lemma);
   seen.add(key);
   const id=language+"."+key+"."+sense;
   selections[id]={batch:b.id,topic,reason_ja:topics[topic],selection_method:"editorial_can_do",frequency_status:"not_checked",level_status:"provisional",review_status:"ai_draft"};
   byLevel.get(level).push([level,...parts.slice(2)].join("|"));
  }
  sources[language]=levels.flatMap(l=>byLevel.get(l)).join("\n")+"\n";
 }
 return {sources,selections};
}
export function annotateExpansion(audited,selections){
 const byId=new Map(audited.entries.map(e=>[e.id,e]));
 const counts={},topicCounts={},batchCounts={};
 for(const [id,selection] of Object.entries(selections)){
  const e=byId.get(id);
  if(!e||e.review_status!=="ai_draft")throw Error("unknown expansion entry "+id);
  e.selection=selection;
  const g=e.part_of_speech==="noun"?gender[e.language]?.[e.lemma]:undefined;
  if(g)e.lexical_features={...e.lexical_features,gender:g};
  const c=counts[e.language]??={added:0,a0:0,a1:0};
  c.added++;c[e.level]++;
  topicCounts[selection.topic]=(topicCounts[selection.topic]??0)+1;
  const batch=batchCounts[selection.batch]??={total:0,languages:{}};
  batch.total++;batch.languages[e.language]=(batch.languages[e.language]??0)+1;
 }
 for(const lex of audited.lexicon.lexemes)for(const sense of lex.senses){
  const e=byId.get(sense.id);
  if(e.selection){sense.selection=e.selection;lex.lexical_features=e.lexical_features;}
 }
 return {version:1,scope:"original editorial beginner vocabulary; frequency and independent review not verified",added:Object.keys(selections).length,languages:counts,topics:topicCounts,batches:batchCounts};
}
