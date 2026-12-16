// Node.js 20+: node curriculum/build.mjs [--check]
import {readFileSync,writeFileSync,mkdirSync,readdirSync} from "node:fs";
import {dirname,join} from "node:path";
import {fileURLToPath} from "node:url";
import {buildCurriculum} from "./legacy.mjs";
import {buildCurriculumV3} from "./compiler.mjs";
import {extendCurriculum} from "./v4.mjs";
import {extendGrammarGraph} from "./grammar-graph.mjs";
import {annotateLexeme} from "./morphology.mjs";
import {attachSkills} from "./skills.mjs";

const root=dirname(dirname(fileURLToPath(import.meta.url)));
const check=process.argv.includes("--check");
const reports=[], quality=[], grammarReports=[],skillReports=[];
let manifestCount=0;
const languages=["cantonese","german","korean","swedish","finnish"];
function source(...parts){return readFileSync(join(root,"curriculum",...parts),"utf8");}
function output(path,data){
 const expected=JSON.stringify(data,null,2)+"\n";
 if(check){
   if(readFileSync(path,"utf8")!==expected)throw Error("Stale generated file: "+path);
 }else{
   mkdirSync(dirname(path),{recursive:true});
   writeFileSync(path,expected);
 }
}
for(const language of languages){
 const base=language==="finnish"?{}:buildCurriculum(language,source("v2",language+".txt"));
 const {manifests: prior,report}=buildCurriculumV3(language,base,source("v3",language+".txt"),source("v3","readers",language+".txt"));
 const {manifests,stats,lexicon}=extendCurriculum(language,prior,source("v4",language+".txt"),source("v4","readers",language+".txt"));
 quality.push(stats);
 skillReports.push(attachSkills(language,manifests,JSON.parse(source("skills",language+".json"))));
 const graph=extendGrammarGraph(language,manifests,source("grammar",language+".txt"));
 grammarReports.push({language,...graph.report});
 output(join(root,"curriculum","grammar",language+".json"),graph);
 output(join(root,"curriculum","lexicon",language+".json"),lexicon.map(l=>annotateLexeme(language,l)));
 for(const manifest of Object.values(manifests))for(const unit of manifest.units)for(const lesson of unit.lessons){
   const plan=lesson.learning_plan;
   if(plan.lexemes)plan.lexemes=plan.lexemes.map(l=>annotateLexeme(language,l));
 }
 for(const [level,manifest] of Object.entries(manifests)){
   const dir=join(root,"content",language,level);
   output(join(dir,"curriculum_v3.json"),manifest);
   if(check && readdirSync(dir).filter(x=>x.endsWith(".json")).join(",")!=="curriculum_v3.json")throw Error("Unexpected JSON: "+dir);
   manifestCount++;
 }
 reports.push(report);
}
output(join(root,"curriculum","skills-report.json"),{version:1,languages:skillReports});
output(join(root,"curriculum","grammar-report.json"),{version:1,languages:grammarReports});
output(join(root,"curriculum","coverage-report.json"),{version:3,languages:reports});
output(join(root,"curriculum","quality-report.json"),{version:4,languages:quality});
console.log((check?"Validated ":"Generated ")+manifestCount+" curriculum manifests");
