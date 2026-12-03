// Run with Node.js 20+: node curriculum/build.mjs [--check]
// The source files in v2/ are hand-reviewable; generated JSON is committed for iOS.
import {readFileSync, writeFileSync, mkdirSync, readdirSync} from "node:fs";
import {dirname, join} from "node:path";
import {fileURLToPath} from "node:url";
function buildCurriculum(language, source) {
  const levels = language === "german" || language === "cantonese" ? ["a0","a1","a2","b1","b2"] : ["a0","a1","a2"];
  const names = {a0:"入門：最初のやりとり",a1:"基礎：日常生活",a2:"応用：予定・経験・選択",b1:"中級：状況と意見",b2:"中上級：情報・議論"};
  const readingPattern = /^[a-z]+[1-6](?: [a-z]+[1-6])*$/;
  const isReading = s => readingPattern.test(s);
  const assert = (condition,message) => { if (!condition) throw Error(language + ": " + message); };
  function checkReading(text,reading) {
    assert(isReading(reading),"invalid Jyutping: "+text+" / "+reading);
    assert((text.match(/\p{Script=Han}/gu)||[]).length===reading.split(" ").length,"syllable count mismatch: "+text+" / "+reading);
  }
  const raw=[]; let current;
  for (const [lineNo, line] of source.trim().split(/\r?\n/).entries()) {
    if (!line.trim()) continue;
    const a=line.split("|").map(s=>s.trim());
    if (a[0].startsWith("@")) {
      assert(a.length===6&&a.every(Boolean),"bad header line "+(lineNo+1));
      const [lev,title,goal,grammar,body,mistakes]=a;
      current={level:lev.slice(1),title,goal,grammar:grammar.split("・").map(x=>x.trim()),body,mistakes,examples:[],questions:[]};
      assert(levels.includes(current.level),"unsupported level "+current.level);
      raw.push(current);
    } else if (a[0]==="E") {
      assert(current&&a.length===7&&a[1]&&a[2]&&a[4]&&a[5],"bad example line "+(lineNo+1));
      const [,term,meaning,reading,text,translation,exampleReading]=a;
      if(language==="cantonese"){checkReading(term,reading);checkReading(text,exampleReading);}
      else assert(!reading&&!exampleReading,"unexpected reading line "+(lineNo+1));
      current.examples.push({term,meaning,reading,text,translation,exampleReading});
    } else if(a[0]==="P") {
      assert(current&&a.length>=3&&a.slice(1).every(Boolean),"bad question line "+(lineNo+1));
      const [,prompt,...answers]=a;
      assert(!isReading(answers[0]),"first answer must be written form");
      const readings=answers.filter(isReading), written=answers.filter(x=>!isReading(x));
      if(language==="cantonese"){
        assert(readings.length===written.length,"each written answer needs full Jyutping: "+prompt);
        written.forEach((v,i)=>checkReading(v,readings[i]));
      } else assert(!readings.length,"unexpected reading");
      assert(new Set(answers).size===answers.length,"duplicate answer: "+prompt);
      current.questions.push({prompt,answers});
    } else throw Error("Unknown row at "+(lineNo+1));
  }
  assert(raw.length===levels.length*3,"wrong lesson count");
  assert(raw.map(x=>x.level).join(",")===levels.flatMap(l=>[l,l,l]).join(","),"incorrect level order");
  const result={}; const ids=new Set();
  function id(s){assert(!ids.has(s),"duplicate ID "+s);ids.add(s);return s;}
  for (const [index, entry] of raw.entries()){
    const level=entry.level, n=index%3+1, prefix=language+"-"+level+"-v2", unitID=prefix+"-unit-01";
    if(!result[level]) result[level]={language,level,units:[{id:id(unitID),language,level,title_ja:names[level]+"（基幹3課）",lessons:[]}]};
    const lessonID=id(prefix+"-lesson-"+String(n).padStart(2,"0"));
    assert(entry.examples.length>=3&&entry.questions.length>=4,"insufficient exercises/examples "+lessonID);
    const vocab=entry.examples.map((e,i)=>({id:id(lessonID+"-vocab-"+(i+1)),language,term:e.term,reading:e.reading||null,meaning_ja:e.meaning,example:e.text,example_translation_ja:e.translation,level,example_reading:e.exampleReading||null}));
    assert(new Set(vocab.map(v=>v.term)).size===vocab.length,"duplicate vocabulary "+lessonID);
    const examples=entry.examples.map((e,i)=>({id:"example-"+(i+1),text:e.text,translation_ja:e.translation,reading:e.exampleReading||null}));
    const exercise=(q,suffix,sourceEntry,review)=>({
      id:id(lessonID+"-ex-"+suffix),type:"handwriting_answer",language,level,
      prompt_ja:(review?"【復習："+sourceEntry.title+"】":"")+q.prompt,
      expected_answers:[q.answers[0]],acceptable_answers:q.answers.slice(1),
      grading:{checks:["問題文の意味と指定に合うこと","文法・語順・綴りの正確さ",...(language==="cantonese"?["繁体字の口語広東語、または全文のJyutping（声調番号を含む）"]:[])],allow_minor_typos:false},
      target_vocab:review?[]:vocab.filter(v=>q.answers[0].toLowerCase().includes(v.term.toLowerCase())).map(v=>v.term),
      target_grammar:sourceEntry.grammar
    });
    const reviews=[];
    if(index>0) reviews.push(exercise(raw[index-1].questions[0],"review-01",raw[index-1],true));
    if(index>=3) reviews.push(exercise(raw[index-3].questions[1],"review-03",raw[index-3],true));
    const exercises=[...reviews,...entry.questions.map((q,i)=>exercise(q,String(i+1).padStart(2,"0"),entry,false))];
    const lesson_sections=[
      {id:"model",title_ja:"1. 場面と例文",body_ja:"まず例文を読み、読み上げを聞いて場面を想像しましょう。訳を隠して意味を思い出し、次に音声だけで理解できるか確かめてください。",examples},
      {id:"form",title_ja:"2. 仕組みと使い方",body_ja:entry.body,examples:[]},
      {id:"mistakes",title_ja:"3. 間違えやすい点",body_ja:entry.mistakes,examples:[]},
      {id:"practice",title_ja:"4. 自分の言葉で使う",body_ja:"例文を見ずに同じ場面を再現してみましょう。まず声に出し、次に問題に書いて答えます。既習の復習問題も先に解き、誤った箇所は解説と照合してください。翌日にも例文を思い出して書き、覚えにくい語句は復習カードに追加しましょう。",examples:[]}
    ];
    result[level].units[0].lessons.push({id:lessonID,language,level,unit_id:unitID,title_ja:String(n).padStart(2,"0")+" "+entry.title,goal_ja:entry.goal,lesson_sections,target_grammar:entry.grammar,target_vocab:vocab,exercises});
  }
  return result;
}
const root=dirname(dirname(fileURLToPath(import.meta.url)));
const check=process.argv.includes("--check");
let count=0;
for(const language of ["cantonese","german","korean","swedish"]){
 const manifests=buildCurriculum(language,readFileSync(join(root,"curriculum","v2",language+".txt"),"utf8"));
 for(const [level, manifest] of Object.entries(manifests)){
   const dir=join(root,"content",language,level);
   const path=join(dir,"curriculum_v2.json");
   const expected=JSON.stringify(manifest,null,2)+"\n";
   if(check){
     if(readFileSync(path,"utf8")!==expected) throw Error("Generated JSON is stale: "+path);
     if(readdirSync(dir).filter(f=>f.endsWith(".json")).join(",")!=="curriculum_v2.json") throw Error("Unexpected legacy JSON: "+dir);
   } else {
     mkdirSync(dir,{recursive:true});
     writeFileSync(path,expected);
   }
   count++;
 }
}
console.log((check?"Validated ":"Generated ")+count+" curriculum manifests");
