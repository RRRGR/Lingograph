import {readFileSync,writeFileSync,mkdirSync} from "node:fs";
import {dirname,join} from "node:path";
import {fileURLToPath} from "node:url";
import {compile,languages} from "./compiler.mjs";
import {auditVocabulary} from "./audit.mjs";
import {mergeExpansion,annotateExpansion} from "./expansion.mjs";
const root=dirname(dirname(fileURLToPath(import.meta.url))),check=process.argv.includes("--check");
const sources=Object.fromEntries(languages.map(l=>[l,readFileSync(join(root,"vocabulary","core",l+".txt"),"utf8")]));
const evidence=JSON.parse(readFileSync(join(root,"vocabulary","evidence","subtitle-ranks.json"),"utf8"));
const batchIds=["v6-01","v6-02","v6-03"];
const batches=batchIds.map(id=>({id,sources:Object.fromEntries(languages.map(l=>[l,readFileSync(join(root,"vocabulary","batches",id,l+".txt"),"utf8")]))}));
const expansion=mergeExpansion(sources,batches);
const {entries,report}=compile(expansion.sources,evidence);
const ledger=JSON.parse(readFileSync(join(root,"vocabulary","review","records.json"),"utf8"));
const audited=auditVocabulary(entries,ledger);
const expansionReport=annotateExpansion(audited,expansion.selections);
function emit(path,obj){
 const value=JSON.stringify(obj,null,2)+"\n";
 if(check){if(readFileSync(path,"utf8")!==value)throw Error("Stale "+path);}
 else {mkdirSync(dirname(path),{recursive:true});writeFileSync(path,value);}
}
emit(join(root,"content","vocabulary","core.json"),audited.entries);
emit(join(root,"vocabulary","lexicon.json"),audited.lexicon);
emit(join(root,"vocabulary","review-report.json"),audited.review_report);
emit(join(root,"content","vocabulary","subtitle-ranks.json"),evidence);
emit(join(root,"vocabulary","report.json"),report);
emit(join(root,"vocabulary","expansion-report.json"),expansionReport);
console.log("Validated "+entries.length+" core entries");
