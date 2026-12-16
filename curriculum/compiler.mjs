// Deterministic authoring and validation; no network or AI calls.
import {validJyutping} from "./jyutping.mjs";
export function buildCurriculumV3(language, baseManifests, additions, readerSource) {
  const levels=["a0","a1","a2","b1","b2"];
  const label={a0:"入門",a1:"日常の基礎",a2:"生活と経験",b1:"経験と意見",b2:"情報・議論・書面"};
  const isYue=language==="cantonese";
  const assert=(ok,msg)=>{if(!ok)throw Error(language+": "+msg);};
  const jyutping=/^[a-z]+[1-6](?: [a-z]+[1-6])*$/;
  const normal=s=>s.normalize("NFC").toLowerCase();
  const letterTokens=s=>normal(s).match(/[\p{L}\p{M}\p{N}]+(?:[-’'][\p{L}\p{M}\p{N}]+)*/gu)||[];
  const tokenize=s=>isYue?s.split(/\s+/u).flatMap(x=>letterTokens(x)):letterTokens(s);
  const readingText=s=>isYue?s.replace(/\s+/gu,""):s;
  const deps=s=>s?s.split(",").map(x=>x.trim()):[];
  function checkReading(s,r) {
    assert(validJyutping(r),"invalid Jyutping: "+s+" / "+r);
    assert((s.match(/\p{Script=Han}/gu)||[]).length===r.split(" ").length,"Jyutping syllable count: "+s+" / "+r);
  }
  function parseQuestion(a,where) {
    assert(a.length>=3&&a.slice(1).every(Boolean),"invalid question "+where);
    const answers=a.slice(2);
    assert(!jyutping.test(answers[0]),"first answer must be written "+where);
    assert(new Set(answers).size===answers.length,"duplicate answer "+where);
    if(isYue){
      const written=answers.filter(x=>!jyutping.test(x)), readings=answers.filter(x=>jyutping.test(x));
      assert(written.length===readings.length,"missing full answer Jyutping "+where);
      written.forEach((x,i)=>checkReading(x,readings[i]));
    }
    return {prompt:a[1],answers};
  }
  const extra=Object.fromEntries(levels.map(l=>[l,[]]));
  let current;
  for(const [i,line] of additions.trim().split(/\r?\n/u).entries()){
    if(!line.trim())continue;
    const a=line.split("|").map(x=>x.trim()), where="additions line "+(i+1);
    if(a[0].startsWith("@")){
      const level=a[0].slice(1);
      assert(levels.includes(level)&&a.length===6&&a.every(Boolean),"invalid lesson "+where);
      current={level,title:a[1],goal:a[2],grammar:a[3].split("・").map(x=>x.trim()),body:a[4],mistakes:a[5],deps:null,examples:[],questions:[]};
      extra[level].push(current);
    } else if(a[0]==="D"){
      assert(current&&a.length===2&&current.deps===null,"invalid prerequisite row "+where);
      current.deps=deps(a[1]);
    } else if(a[0]==="E"){
      assert(current&&a.length===(isYue?7:5)&&a.slice(1).every(Boolean),"invalid example "+where);
      if(isYue){checkReading(a[1],a[5]);checkReading(a[3],a[6]);}
      current.examples.push({term:a[1],meaning:a[2],text:a[3],translation:a[4],reading:a[5]||null,exampleReading:a[6]||null});
    } else if(a[0]==="P"){
      assert(current,"question before lesson "+where);
      current.questions.push(parseQuestion(a,where));
    } else throw Error(language+": unexpected row "+where);
  }
  const reader={}; current=undefined;
  for(const [i,line] of readerSource.trim().split(/\r?\n/u).entries()){
    if(!line.trim())continue;
    const a=line.split("|").map(x=>x.trim()), where="readers line "+(i+1);
    if(a[0].startsWith("@")){
      const level=a[0].slice(1);
      assert(levels.includes(level)&&!reader[level]&&a.length===4&&a.every(Boolean),"invalid reader header "+where);
      current={level,title:a[1],goal:a[2],deps:deps(a[3]),glossary:new Map(),texts:[],questions:[]};
      reader[level]=current;
    } else if(a[0]==="V"){
      assert(current&&a.length===2&&a[1],"invalid glossary "+where);
      for(const item of a[1].split(";")){
        const p=item.split("~").map(x=>x.trim());
        assert(p.length===(isYue?3:2)&&p.every(Boolean),"invalid gloss "+item+" "+where);
        const key=normal(p[0]);
        assert(tokenize(key).length===1&&tokenize(key)[0]===key,"gloss is not one token "+key+" "+where);
        if(isYue)checkReading(key,p[1]);
        const prior=current.glossary.get(key);
        const meaning=p[isYue?2:1];
        if(prior){
          assert(prior.reading===(isYue?p[1]:null),"conflicting pronunciation "+key);
          if(!prior.meaning_ja.split("／").includes(meaning))prior.meaning_ja+="／"+meaning;
        } else current.glossary.set(key,{key,display:p[0],meaning_ja:meaning,reading:isYue?p[1]:null});
      }
    } else if(a[0]==="R"){
      assert(current&&a.length===(isYue?4:3)&&a.every(Boolean),"invalid reading "+where);
      if(isYue)checkReading(a[1],a[3]);
      current.texts.push({text:readingText(a[1]),tokens:tokenize(a[1]),translation_ja:a[2],reading:a[3]||null});
    } else if(a[0]==="P"){
      assert(current,"reader question before header "+where);
      current.questions.push(parseQuestion(a,where));
    } else throw Error(language+": unexpected reader row "+where);
  }
  // Explicit prerequisites for inherited v2 lessons. The keys denote a concrete lesson/grammar cluster.
  const inherited={
    german:{"a0-01":[],"a0-02":["a0-01"],"a0-03":["a0-02"],"a1-01":["a0-01","a0-05"],"a1-02":["a0-02","a0-03","a1-01"],"a1-03":["a1-01","a0-04"],"a2-01":["a1-01","a1-03"],"a2-02":["a1-01","a2-01"],"a2-03":["a1-02","a1-03"],"b1-01":["a2-01","a2-02"],"b1-02":["a2-03","b1-01"],"b1-03":["a2-02","b1-01"],"b2-01":["a2-01","a2-02"],"b2-02":["b1-01","a2-04"],"b2-03":["b1-01","b1-03"]},
    cantonese:{"a0-01":[],"a0-02":["a0-01"],"a0-03":["a0-01","a0-02"],"a1-01":["a0-02","a0-03"],"a1-02":["a1-01"],"a1-03":["a1-01"],"a2-01":["a1-01","a1-03"],"a2-02":["a2-01","a1-01"],"a2-03":["a0-03","a0-05"],"b1-01":["a1-03","a2-01"],"b1-02":["a2-01","a2-02"],"b1-03":["a2-01","a2-03"],"b2-01":["a2-02","b1-03"],"b2-02":["a2-01","b1-02"],"b2-03":["b2-01","b1-02"]},
    korean:{"a0-01":[],"a0-02":["a0-01"],"a0-03":["a0-01","a0-02"],"a1-01":["a0-03"],"a1-02":["a1-01"],"a1-03":["a1-01","a1-02"],"a2-01":["a1-01","a1-03"],"a2-02":["a2-01","a1-03"],"a2-03":["a2-01","a0-04"]},
    swedish:{"a0-01":[],"a0-02":["a0-01"],"a0-03":["a0-01","a0-02"],"a1-01":["a0-01","a0-05"],"a1-02":["a0-02","a1-01"],"a1-03":["a0-04","a1-01"],"a2-01":["a1-01","a1-02"],"a2-02":["a1-01","a2-01"],"a2-03":["a0-02","a1-02"]}
  }[language]||{};
  const manifests={}, seenKeys=new Map(), allLessons=[], ledger=new Map(), globalIds=new Set(), report={language,levels:{},readings:[]};
  const pad=n=>String(n).padStart(2,"0");
  function id(s){assert(!globalIds.has(s),"duplicate id "+s);globalIds.add(s);return s;}
  function addIDs(lesson){
    id(lesson.id);for(const e of lesson.exercises)id(e.id);for(const v of lesson.target_vocab)id(v.id);
  }
  function makePlan(key, prerequisites) {
    assert(!seenKeys.has(key),"duplicate grammar key "+key);
    assert(Array.isArray(prerequisites),"missing prerequisites "+key);
    assert(new Set(prerequisites).size===prerequisites.length,"duplicate prerequisites "+key);
    for(const p of prerequisites)assert(seenKeys.has(p),"unknown/future prerequisite "+p+" -> "+key);
    if(key!=="a0-01")assert(prerequisites.length>0,"non-root grammar node lacks prerequisites: "+key);
    return {grammar_key:key,prerequisite_lesson_ids:prerequisites.map(p=>seenKeys.get(p).id),introduced_forms:[],readings:[]};
  }
  const normAnswer=s=>normal(s).replace(/[\p{P}\p{Z}\s]+/gu,"");
  const rawQuestions=l=>l.exercises.filter(e=>!e.prompt_ja.startsWith("【復習：")&&!e.prompt_ja.startsWith("【累積復習：")&&!e.prompt_ja.startsWith("【再想起】"));
  function exercise(lesson,q,suffix,grammar,prefix="",targetVocab=[]) {
    return {id:id(lesson.id+"-v3-"+suffix),type:"handwriting_answer",language,level:lesson.level,
      prompt_ja:prefix+q.prompt,expected_answers:[q.answers[0]],acceptable_answers:q.answers.slice(1),
      grading:{checks:["問題の意味と指定を満たす","語順・文法・綴り",...(isYue?["口語広東語の繁体字または全文Jyutping（声調を含む）"]:[])],allow_minor_typos:false},
      target_vocab:targetVocab,target_grammar:grammar};
  }
  function appendPractice(lesson){
    const existing=new Set(lesson.exercises.flatMap(e=>e.expected_answers.map(normAnswer)));
    if(!lesson.learning_plan.readings.length){
      for(const s of lesson.lesson_sections)for(const e of s.examples){
        if(existing.has(normAnswer(e.text)))continue;
        const answers=[e.text];if(isYue&&e.reading)answers.push(e.reading);
        lesson.exercises.push(exercise(lesson,{prompt:"例文を見ずに「"+e.translation_ja+"」を学習言語で書いてください。",answers},"recall-"+pad(lesson.exercises.length+1),lesson.target_grammar,"【再想起】"));
        existing.add(normAnswer(e.text));
      }
    }
    // Review by lesson distance, not wall-clock spacing. Use only authored exercises, not copies of copies.
    for(const distance of [1,3,7,14]){
      const previous=allLessons[allLessons.length-distance];if(!previous)continue;
      const originals=rawQuestions(previous);
      const src=originals[(distance===1?0:distance===3?1:distance===7?2:3)%originals.length];
      if(!src||existing.has(normAnswer(src.expected_answers[0])))continue;
      const p="【累積復習："+previous.level.toUpperCase()+" "+previous.title_ja+"】";
      lesson.exercises.push(exercise(lesson,{prompt:src.prompt_ja,answers:[...src.expected_answers,...src.acceptable_answers]},"review-"+pad(distance),src.target_grammar,p,src.target_vocab));
      existing.add(normAnswer(src.expected_answers[0]));
    }
  }
  function trackTerms(lesson) {
    for(const v of lesson.target_vocab){
      const tokens=tokenize(v.term);
      if(tokens.length!==1)continue;
      const key=tokens[0];
      if(ledger.has(key))continue;
      const form={key,display:v.term,meaning_ja:v.meaning_ja,reading:v.reading};
      ledger.set(key,form);lesson.learning_plan.introduced_forms.push(form);
    }
  }
  function record(lesson,key,prerequisites,track=true){
    lesson.learning_plan=makePlan(key,prerequisites);
    seenKeys.set(key,lesson);
    if(track)trackTerms(lesson);
    appendPractice(lesson);
    allLessons.push(lesson);
  }
  const failures=[];
  for(const level of levels){
    const inheritedUnit=baseManifests[level]?.units[0];
    assert(!baseManifests[level]||baseManifests[level].units.length===1,"expected one legacy unit "+level);
    const unitId=id(inheritedUnit?.id||language+"-"+level+"-v3-unit-01");
    const unit={id:unitId,language,level,title_ja:label[level]+"（基礎・応用5課＋総合読解）",lessons:[]};
    manifests[level]={language,level,units:[unit]};
    const old=inheritedUnit?.lessons||[];
    assert(old.length+extra[level].length===5,"expected five authored teaching lessons "+level+"; "+old.length+"+"+extra[level].length);
    for(const l of old){
      const lesson=JSON.parse(JSON.stringify(l));
      addIDs(lesson);
      const key=level+"-"+pad(unit.lessons.length+1);
      record(lesson,key,inherited[key]);unit.lessons.push(lesson);
    }
    for(const entry of extra[level]){
      assert(entry.deps!==null&&entry.examples.length>=3&&entry.questions.length>=3,"missing lesson material "+entry.title);
      const n=unit.lessons.length+1,key=level+"-"+pad(n);
      const lesson={id:id(language+"-"+level+"-v3-lesson-"+pad(n)),language,level,unit_id:unitId,title_ja:pad(n)+" "+entry.title,goal_ja:entry.goal,lesson_sections:[],target_grammar:entry.grammar,target_vocab:[],exercises:[]};
      const examples=entry.examples.map((e,i)=>({id:"example-"+pad(i+1),text:e.text,translation_ja:e.translation,reading:e.exampleReading}));
      lesson.target_vocab=entry.examples.map((e,i)=>({id:id(lesson.id+"-vocab-"+pad(i+1)),language,term:e.term,reading:e.reading,meaning_ja:e.meaning,example:e.text,example_translation_ja:e.translation,level,example_reading:e.exampleReading}));
      lesson.lesson_sections=[
        {id:"model",title_ja:"1. 場面と例文",body_ja:"例文を聞いて読み、訳を隠して意味を説明しましょう。",examples},
        {id:"form",title_ja:"2. 形と使い分け",body_ja:entry.body,examples:[]},
        {id:"mistakes",title_ja:"3. 日本語話者の注意点",body_ja:entry.mistakes,examples:[]},
        {id:"transfer",title_ja:"4. 実際に使う",body_ja:"例文の人・物・時を自分の状況に変えて声に出し、記述問題で確認しましょう。間違えた語句は復習カードに追加してください。",examples:[]}
      ];
      lesson.exercises=entry.questions.map((q,i)=>exercise(lesson,q,"question-"+pad(i+1),entry.grammar,"",lesson.target_vocab.filter(v=>q.answers[0].includes(v.term)).map(v=>v.term)));
      record(lesson,key,entry.deps);unit.lessons.push(lesson);
    }
    const r=reader[level];
    assert(r&&r.texts.length>=2&&r.questions.length>=3&&r.glossary.size>=10,"missing reader material "+level);
    const beforePrep=new Set(ledger.keys());
    // Independently authored glossary forms are distributed across the five teaching lessons.
    // Prefer an existing example that actually uses the form, then the lightest remaining lesson.
    // The reading vocabulary is not automatically harvested or silently marked as learned.
    for(const [key,form] of r.glossary){
      if(ledger.has(key))continue;
      const matching=unit.lessons.filter(l=>l.lesson_sections.some(s=>s.examples.some(e=>
        isYue?e.text.includes(key):letterTokens(e.text).includes(key))));
      const pool=matching.length?matching:unit.lessons;
      const prep=pool.reduce((best,l)=>l.learning_plan.introduced_forms.length<best.learning_plan.introduced_forms.length?l:best);
      ledger.set(key,form);
      prep.learning_plan.introduced_forms.push(form);
    }
    const key=level+"-06";
    const lesson={id:id(language+"-"+level+"-v3-lesson-06"),language,level,unit_id:unitId,title_ja:"06 "+r.title+"（総合読解）",goal_ja:r.goal,lesson_sections:[
      {id:"overview",title_ja:"1. 読解の準備",body_ja:"このレベルの先行課で導入した語形を確認してください。初めて見る語は既知に登録せず、音声と文脈から意味を確かめましょう。",examples:[]},
      {id:"strategy",title_ja:"2. 全体を読む・聞く",body_ja:"最初は訳を隠し、文章全体の目的・状況を把握します。次に事実と意見、時間・人物・理由などを見分け、2本目にも挑戦します。",examples:[]},
      {id:"retell",title_ja:"3. 要点を再現する",body_ja:"本文を閉じて、誰が・何を・なぜ行ったかを学習言語で声に出しましょう。中級では情報源や立場、対立する理由も整理します。",examples:[]},
      {id:"writing",title_ja:"4. 記述・応用",body_ja:"内容確認問題と新しい場面の記述問題を解きます。例文や解答をそのまま暗記するのではなく、意味の通る文を組み立てましょう。",examples:[]}
    ],target_grammar:["既習文法の総合運用"],target_vocab:[],exercises:[]};
    const plan=makePlan(key,r.deps);
    assert(r.deps.includes(level+"-05"),"reader missing final teaching lesson prerequisite "+level);
    for(const [i,t] of r.texts.entries()){
      assert(t.tokens.length>=(level==="a0"?10:level==="a1"?15:level==="a2"?18:22),"reader too short "+level+" "+(i+1)+" ("+t.tokens.length+")");
      const missing=[...new Set(t.tokens.filter(w=>!ledger.has(w)))];
      const known=t.tokens.filter(w=>ledger.has(w)).length, prior=t.tokens.filter(w=>beforePrep.has(w)).length;
      // All forms must have explicit prior glosses; no fallback that promotes unknowns into known words.
      if(missing.length||known/t.tokens.length<0.98)failures.push(level+" text "+(i+1)+": uncovered "+missing.join(", ")+" ("+known+"/"+t.tokens.length+")");
      const forms=[...new Set(t.tokens)].map(w=>r.glossary.get(w)||ledger.get(w)||{key:w,display:w,meaning_ja:"未導入",reading:null});
      const rid="reading-"+pad(i+1);
      plan.readings.push({id:rid,text:t.text,translation_ja:t.translation_ja,reading:t.reading,tokens:t.tokens,vocabulary:forms,planned_known_tokens:known,before_prep_known_tokens:prior});
      report.readings.push({level,lesson_id:lesson.id,reading_id:rid,tokens:t.tokens.length,known_before_prep:prior,known_after_prep:known,coverage:known/t.tokens.length,unknown:missing});
    }
    lesson.learning_plan=plan;
    seenKeys.set(key,lesson);
    lesson.exercises=r.questions.map((q,i)=>exercise(lesson,q,"question-"+pad(i+1),r.deps.flatMap(p=>seenKeys.get(p).target_grammar).filter((x,i,a)=>a.indexOf(x)===i)));
    appendPractice(lesson);allLessons.push(lesson);unit.lessons.push(lesson);
    report.levels[level]={lessons:unit.lessons.length,exercises:unit.lessons.reduce((n,l)=>n+l.exercises.length,0),lexical_forms_introduced:unit.lessons.reduce((n,l)=>n+l.learning_plan.introduced_forms.length,0),readings:plan.readings.length};
  }
  assert(failures.length===0,failures.join("\n"));
  report.grammar_nodes=allLessons.length;
  report.grammar_edges=allLessons.reduce((n,l)=>n+l.learning_plan.prerequisite_lesson_ids.length,0);
  report.unique_lexical_forms=ledger.size;
  report.total_reading_tokens=report.readings.reduce((n,r)=>n+r.tokens,0);
  report.known_reading_tokens=report.readings.reduce((n,r)=>n+r.known_after_prep,0);
  return {manifests,report};
}
