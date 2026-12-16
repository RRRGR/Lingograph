// v4: authored lexical families and explicit grammar-item prerequisites.
// Augmentation preserves v3 lesson and question IDs.
import {validJyutping} from "./jyutping.mjs";

export function extendCurriculum(language, manifests, source, readerSource) {
 const yue=language==="cantonese", levels=["a0","a1","a2","b1","b2"];
 const normal=s=>s.normalize("NFC").toLowerCase();
 const assert=(v,msg)=>{if(!v)throw Error(language+": "+msg)};
 const tok=s=>normal(s).match(/[\p{L}\p{M}\p{N}]+(?:[-’'][\p{L}\p{M}\p{N}]+)*/gu)||[];
 const readingPattern=/^[a-z]+[1-6](?: [a-z]+[1-6])*$/;
 function reading(s,r){assert(validJyutping(r)&&r.split(" ").length===(s.match(/\p{Script=Han}/gu)||[]).length,"Jyutping mismatch: "+s+" / "+r)}
 const strip=s=>normal(s).replace(/[\p{P}\p{Z}\s]+/gu,"");
 const grammar=new Map(), byLabel=new Map(), lexical=new Map(), forms=new Map(), history=new Map();
 const stats={language,lessons:0,authoredNewLessons:0,readers:0,exercises:0,dictations:0,cloze:0,guidedWriting:0,grammarConcepts:0,explicitNewGrammarEdges:0,lexemes:0,lexicalForms:0,readerCoverage:[],explicitVocabularyExamples:0,coverageMetric:"planned_surface_tokens_not_learner_mastery"};
 const add=new Map();let item;
 function question(a){
   assert(a.length>=3&&a.slice(1).every(Boolean),"empty question");
   const answers=a.slice(2);
   if(yue){const w=answers.filter(x=>!readingPattern.test(x)),p=answers.filter(x=>readingPattern.test(x));assert(w.length===p.length,"answer without reading: "+a[1]);w.forEach((s,i)=>reading(s,p[i]));}
   return {prompt:a[1],answers,type:a[0]==="W"?"guided_writing":"handwriting_answer"};
 }
 for(const line of source.trim().split(/\r?\n/u)){
   const a=line.split("|").map(s=>s.trim());
   if(a[0].startsWith("@")){
     const level=a[0].slice(1);
     assert(levels.includes(level)&&a.length===7&&!add.has(level),"bad new lesson: "+line);
     item={level,title:a[1],goal:a[2],slug:a[3],deps:a[4].split(","),body:a[5],mistakes:a[6],lexemes:[],vocabExamples:new Map(),examples:[],questions:[]};add.set(level,item);
   }else if(a[0]==="V"){
     assert(item&&a.length===(yue?7:6)&&a.slice(1).every(Boolean),"bad lexical family "+line);
     const id=language+"."+normal(a[1])+"."+a[3];
     const entries=a[5].split(";").map(s=>s.split("="));
     assert(entries.every(e=>e.length===2&&e.every(Boolean)&&tok(e[0]).length===1),"bad lexical form "+line);
     if(yue){assert(entries.length===1,"multiple Yue forms without readings");reading(entries[0][0],a[6]);}
     item.lexemes.push({id,lemma:a[1],part_of_speech:a[2],sense_id:a[3],meaning_ja:a[4],forms:entries.map(([display,features])=>({key:normal(display),display,features,reading:a[6]||null}))});
   }else if(a[0]==="X"){
     const lex=item?.lexemes.at(-1);
     assert(lex&&a.length===(yue?4:3)&&a.slice(1).every(Boolean)&&!item.vocabExamples.has(lex.id),"bad or duplicate vocabulary example "+line);
     if(yue)reading(a[1],a[3]);
     const keys=[normal(lex.lemma),...lex.forms.map(f=>f.key)];
     const matches=keys.some(key=>yue?normal(a[1]).includes(key):tok(a[1]).includes(key));
     assert(matches,"vocabulary example lacks listed form: "+lex.id+" / "+a[1]);
     item.vocabExamples.set(lex.id,{text:a[1],translation_ja:a[2],reading:a[3]||null});
   }else if(a[0]==="E"){
     assert(item&&a.length===(yue?4:3),"bad example "+line);
     if(yue)reading(a[1],a[3]);
     item.examples.push({id:"example-"+(item.examples.length+1),text:a[1],translation_ja:a[2],reading:a[3]||null});
   }else if(a[0]==="P"||a[0]==="W"){assert(item,"question without lesson");item.questions.push(question(a));}
   else throw Error("unrecognized source row: "+line);
 }
 assert(add.size===5,"must author five additional lessons");
 function exercise(lesson,q,suffix,grammarIds,context=null,audio=null){
   return {id:lesson.id+"-v4-"+suffix,type:q.type||"handwriting_answer",language,level:lesson.level,
     prompt_ja:q.prompt,expected_answers:[q.answers[0]],acceptable_answers:q.answers.slice(1),
     grading:{checks:q.type==="guided_writing"?["課題達成・論理の一貫性・文法・語彙・文体","模範解答と異なる妥当な表現も許容"]:q.type==="dictation"?["音声の語句・語順・綴りを正確に再現"]:["指定された表現・文法・綴り・意味"],allow_minor_typos:false},
     target_vocab:[],target_grammar:lesson.target_grammar,grammar_ids:grammarIds,context_text:context,audio_text:audio};
 }
 function lexemeRows(lesson,items){
   for(const lex of items){
     const old=lexical.get(lex.id);
     if(old){
       assert(old.lemma===lex.lemma&&old.part_of_speech===lex.part_of_speech&&old.meaning_ja===lex.meaning_ja,"lexeme collision "+lex.id);
       for(const f of lex.forms){if(!old.forms.some(x=>x.key===f.key))old.forms.push(f)}
     }else lexical.set(lex.id,JSON.parse(JSON.stringify(lex)));
     for(const f of lex.forms){
       if(!forms.has(f.key)){
         const form={key:f.key,display:f.display,meaning_ja:lex.meaning_ja+"（"+f.features+"）",reading:f.reading,lexeme_ids:[lex.id]};
         forms.set(f.key,form);lesson.learning_plan.introduced_forms.push(form);
       }else{
         const form=forms.get(f.key);
         form.lexeme_ids=[...new Set([...(form.lexeme_ids||[]),lex.id])];
       }
     }
   }
   lesson.learning_plan.lexemes=items;
 }
 function registerForms(lesson){
   // A v3 form may have already been introduced explicitly by a v4 prior-level lesson.
   // Keep a single first introduction; retain contextual glosses inside readers.
   const p=lesson.learning_plan;
   p.introduced_forms=p.introduced_forms.filter(f=>{
     if(forms.has(f.key))return false;
     forms.set(f.key,f);return true;
   });
 }
 function augmentPractice(lesson){
   const examples=lesson.lesson_sections.flatMap(s=>s.examples);
   const seen=new Set();
   for(const [i,e] of examples.entries()){
     if(seen.has(strip(e.text))||!e.text.trim())continue;
     seen.add(strip(e.text));
     // Dictation is a different retrieval task; preserve existing translation questions.
     lesson.exercises.push(exercise(lesson,{type:"dictation",prompt:"音声を聞いて、聞こえた文を正確に書いてください。",answers:[e.text]},"dictation-"+(i+1),lesson.learning_plan.grammar_concepts?.map(g=>g.id)||[],null,e.text));
     stats.dictations++;
     if(yue)continue; // no automatic character-splitting cloze for Cantonese.
     const candidates=(lesson.learning_plan.introduced_forms||[]).filter(f=>f.key.length>2&&tok(e.text).filter(w=>w===f.key).length===1);
     const f=candidates.find(f=>e.text.split(/\s+/u).some(w=>normal(w.replace(/[.,!?;:]$/u,""))===f.key));
     if(!f)continue;
     const parts=e.text.split(/\s+/u),idx=parts.findIndex(w=>normal(w.replace(/[.,!?;:]$/u,""))===f.key);
     const word=parts[idx].replace(/[.,!?;:]$/u,"");
     parts[idx]=parts[idx].replace(word,"____");
     lesson.exercises.push(exercise(lesson,{type:"cloze",prompt:"空欄に入る語形を1語だけ書いてください。意味："+e.translation_ja,answers:[word]},"cloze-"+(i+1),lesson.learning_plan.grammar_concepts?.map(g=>g.id)||[],parts.join(" ")));
     stats.cloze++;
   }
 }
 function attachOldContext(lesson){
   for(const e of lesson.exercises){
     const key=JSON.stringify([e.prompt_ja.replace(/^(?:【[^】]+】)+/u,""),e.expected_answers[0]]);
     if(history.has(key))e.context_text=history.get(key);
     else if(lesson.learning_plan.readings.length){
       const idx=e.prompt_ja.includes("第1の")?0:e.prompt_ja.includes("第2の")?1:-1;
       if(idx>=0&&lesson.learning_plan.readings[idx])e.context_text=lesson.learning_plan.readings[idx].text;
     }
     if(e.context_text){e.type="reading_comprehension";history.set(key,e.context_text);}
     // Review labels can refer to older items. Resolve only labels already introduced.
     e.grammar_ids=[...new Set(e.target_grammar.map(g=>byLabel.get(g)).filter(Boolean))];
   }
 }
 for(const level of levels){
   const unit=manifests[level].units[0];
   for(const lesson of unit.lessons){
     registerForms(lesson);
     const p=lesson.learning_plan;
     // Existing concepts use stable item identifiers. Legacy course dependencies remain
     // cluster-level until reviewed individually; do not invent detailed dependencies.
     p.grammar_concepts=p.readings.length?[]:lesson.target_grammar.map((title,i)=>{
       const key=p.grammar_key+":"+(i+1),id=language+".legacy."+key;
       const node={id,title_ja:title,prerequisite_ids:[],dependency_status:"legacy_cluster"};
       grammar.set(key,{node,lessonId:lesson.id});byLabel.set(title,id);return node;
     });
     attachOldContext(lesson);augmentPractice(lesson);
   }
   const a=add.get(level);
   assert(a.lexemes.length>=3&&a.examples.length>=3&&a.questions.length>=3,"incomplete new lesson "+level);
   assert(a.lexemes.every(v=>a.vocabExamples.has(v.id)),"missing explicit vocabulary example "+level);
   const deps=a.deps.map(k=>{assert(grammar.has(k),"unknown concept prerequisite "+k);return grammar.get(k)});
   const concept={id:language+"."+a.slug,title_ja:a.title,prerequisite_ids:deps.map(d=>d.node.id),dependency_status:"explicit"};
   const lesson={id:language+"-"+level+"-v4-lesson-07",language,level,unit_id:unit.id,title_ja:"07 "+a.title,goal_ja:a.goal,
     lesson_sections:[{id:"model",title_ja:"1. 例文と音声",body_ja:"例文を読み、読み上げを聞き、意味を説明してください。",examples:a.examples},
     {id:"form",title_ja:"2. 仕組みと使い分け",body_ja:a.body,examples:[]},
     {id:"mistakes",title_ja:"3. よくある間違い",body_ja:a.mistakes,examples:[]},
     {id:"transfer",title_ja:"4. 応用と再想起",body_ja:"例文を閉じて、学んだ形式を別の人物・物・状況に変えて書き、音声で再確認してください。",examples:[]}],
     target_grammar:[a.title],target_vocab:[],exercises:[],learning_plan:{grammar_key:level+"-07",prerequisite_lesson_ids:[...new Set(deps.map(d=>d.lessonId))],introduced_forms:[],readings:[],grammar_concepts:[concept],lexemes:[]}};
   lexemeRows(lesson,a.lexemes);
   stats.explicitVocabularyExamples+=a.vocabExamples.size;
   lesson.target_vocab=a.lexemes.map((v,i)=>{
     const example=a.vocabExamples.get(v.id);
     return {id:lesson.id+"-vocab-"+(i+1),language,level,term:v.lemma,reading:yue?v.forms[0].reading:null,meaning_ja:v.meaning_ja,
       example:example.text,example_translation_ja:example.translation_ja,example_reading:example.reading};
   });
   for(const [i,q] of a.questions.entries())lesson.exercises.push(exercise(lesson,q,"question-"+(i+1),[concept.id]));
   for(const [i,v] of a.lexemes.entries()){
     // Explicit form contrasts, not automatically inferred from a dictionary.
     for(const [j,f] of v.forms.entries()){
       if(v.forms.length<2||j===0)continue;
       lesson.exercises.push(exercise(lesson,{type:"cloze",prompt:"原形「"+v.lemma+"」（"+v.meaning_ja+"）の指定された語形を書いてください："+f.features,answers:[f.display]},"form-"+(i+1)+"-"+(j+1),[concept.id]));
       stats.cloze++;
     }
   }
   // Include spaced review from the immediately preceding teaching cluster, with context.
   const prior=unit.lessons[4].exercises.find(e=>e.type==="handwriting_answer"&&!e.prompt_ja.startsWith("【"));
   if(prior){const copy=JSON.parse(JSON.stringify(prior));copy.id=lesson.id+"-v4-review";copy.prompt_ja="【累積復習："+unit.lessons[4].title_ja+"】"+copy.prompt_ja;lesson.exercises.push(copy);}
   grammar.set(level+"-07:1",{node:concept,lessonId:lesson.id});byLabel.set(a.title,concept.id);stats.explicitNewGrammarEdges+=concept.prerequisite_ids.length;
   augmentPractice(lesson);unit.lessons.push(lesson);stats.authoredNewLessons++;
   unit.title_ja=unit.title_ja.replace("（基礎・応用5課＋総合読解）","（基礎・応用・総合読解）");
   // Recalculate v3 reader counts against actual ordered first introductions after adding v4 earlier levels.
   // New reader compilation below never injects missing forms.
 }
 const unit=manifests.b2.units[0], last=unit.lessons[unit.lessons.length-1], readerLesson={
  id:language+"-b2-v4-lesson-08",language,level:"b2",unit_id:unit.id,title_ja:"08 情報源・留保・結論（発展読解）",goal_ja:"複数の文章を読み、情報源と根拠不足を区別して意見を書く",
  lesson_sections:[{id:"strategy",title_ja:"1. 読解の方略",body_ja:"訳を隠して、事実、伝聞、意見、条件に印をつけてください。",examples:[]},{id:"listen",title_ja:"2. 音声で理解する",body_ja:"音声だけで要点を再現してから本文と比較してください。",examples:[]},{id:"compare",title_ja:"3. 比較する",body_ja:"二つの文章の情報源、結論、判断に必要な材料を整理してください。",examples:[]},{id:"write",title_ja:"4. 記述",body_ja:"根拠を示しながら暫定的な結論を書いてください。",examples:[]}],
  target_grammar:["根拠・留保・結論の総合運用"],target_vocab:[],exercises:[],
  learning_plan:{grammar_key:"b2-08",prerequisite_lesson_ids:[last.id,unit.lessons[5].id],introduced_forms:[],readings:[],grammar_concepts:[],lexemes:[]}};
 const missing=new Set(), allTokens=[];
 for(const line of readerSource.trim().split(/\r?\n/u)){
   const a=line.split("|").map(s=>s.trim());
   if(a[0]==="R"){
     assert(a.length===(yue?4:3),"bad reader "+line);
     if(yue)reading(a[1],a[3]);
     const tokens=tok(a[1]),text=yue?a[1].replace(/\s+/gu,""):a[1];
     assert(tokens.length>=32,"extended reader too short "+tokens.length);
     const unknown=[...new Set(tokens.filter(w=>!forms.has(w)))];unknown.forEach(w=>missing.add(w));
     allTokens.push(...tokens);
     const known=tokens.filter(w=>forms.has(w)).length;
     readerLesson.learning_plan.readings.push({id:"reading-"+(readerLesson.learning_plan.readings.length+1),text,translation_ja:a[2],reading:a[3]||null,tokens,vocabulary:[...new Set(tokens)].map(w=>forms.get(w)).filter(Boolean),planned_known_tokens:known,before_prep_known_tokens:known});
     stats.readerCoverage.push({tokens:tokens.length,known,ratio:known/tokens.length,unknown});
   }else if(a[0]==="P"||a[0]==="W"){
     const q=question(a);
     if(a[0]==="P")q.type="reading_comprehension";
     const context=a[0]==="W"?readerLesson.learning_plan.readings.map(r=>r.text).join("\n\n"):readerLesson.learning_plan.readings.at(-1)?.text;
     readerLesson.exercises.push(exercise(readerLesson,q,"question-"+(readerLesson.exercises.length+1),last.learning_plan.grammar_concepts.map(g=>g.id),context));
   }else throw Error("bad extended reader row");
 }
 assert(!missing.size,"frozen syllabus lacks: "+[...missing].join(", "));
 assert(readerLesson.learning_plan.readings.length===2&&readerLesson.exercises.length>=3,"need two readers and three questions");
 const prev=last.exercises.find(e=>e.type==="handwriting_answer");
 if(prev){const copy=JSON.parse(JSON.stringify(prev));copy.id=readerLesson.id+"-v4-review";copy.prompt_ja="【累積復習："+last.title_ja+"】"+copy.prompt_ja;readerLesson.exercises.push(copy);}
 unit.lessons.push(readerLesson);stats.authoredNewLessons++;
 // Validate actual ordered course, references, IDs, and coverage.
 const seenLessons=new Set(),seenConcepts=new Set(),seenForms=new Set(),ids=new Set();
 for(const m of Object.values(manifests))for(const u of m.units){
   for(const l of u.lessons){
     const p=l.learning_plan;
     assert(p.prerequisite_lesson_ids.every(x=>seenLessons.has(x)),"forward lesson dependency "+l.id);
     for(const concept of p.grammar_concepts||[]){assert(!seenConcepts.has(concept.id)&&concept.prerequisite_ids.every(x=>seenConcepts.has(x)),"invalid concept dependency "+concept.id);seenConcepts.add(concept.id);}
     for(const r of p.readings){
       const count=r.tokens.filter(x=>seenForms.has(x)).length;
       assert(count===r.tokens.length,"reader has unintroduced form "+l.id);
       r.planned_known_tokens=count;
       stats.readers++;
     }
     for(const f of p.introduced_forms){assert(!seenForms.has(f.key),"duplicate form "+f.key);seenForms.add(f.key);}
     for(const id of [l.id,...l.exercises.map(e=>e.id),...l.target_vocab.map(v=>v.id)]){assert(!ids.has(id),"duplicate id "+id);ids.add(id);}
     for(const e of l.exercises){assert((e.grammar_ids||[]).every(x=>seenConcepts.has(x)),"invalid grammar reference "+e.id);if(e.type==="guided_writing")stats.guidedWriting++;}
     seenLessons.add(l.id);stats.lessons++;stats.exercises+=l.exercises.length;
   }
 }
 stats.grammarConcepts=seenConcepts.size;stats.lexemes=lexical.size;stats.lexicalForms=seenForms.size;
 return {manifests,stats,lexicon:[...lexical.values()]};
}
