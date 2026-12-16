// Can-do practice inventory, self-check transfer tasks and pronunciation guides.
// Do not infer proficiency from an exercise type or label a self-check as a scored test.
const skillForType={
 handwriting_answer:"controlled_writing",cloze:"language_form",correction:"language_form",
 dictation:"dictation",reading_comprehension:"reading",guided_writing:"guided_writing"
};
export function attachSkills(language,manifests,source){
 if(source.version!==1||source.language!==language||source.review_status!=="ai_draft"||
   !Array.isArray(source.tasks)||!Array.isArray(source.pronunciation))throw Error("invalid skills source");
 const lessons=Object.values(manifests).flatMap(m=>m.units.flatMap(u=>u.lessons));
 const byKey=new Map(lessons.map(l=>[l.learning_plan.grammar_key,l]));
 const ids=new Set(),tasks=new Map();
 const nonempty=s=>typeof s==="string"&&s.trim().length>0;
 function unique(id){if(!nonempty(id)||!id.startsWith(language+".")||ids.has(id))throw Error("invalid skills ID "+id);ids.add(id);}
 for(const t of source.tasks){
   unique(t.id);
   if(!byKey.has(t.lesson_key)||tasks.has(t.lesson_key)||![t.prompt_ja,t.criteria_ja,t.sample_answer].every(nonempty))
     throw Error("invalid transfer task "+t.id);
   tasks.set(t.lesson_key,t);
 }
 for(const p of source.pronunciation){
   unique(p.id);
   if(![p.title_ja,p.instruction_ja].every(nonempty)||!Array.isArray(p.examples)||p.examples.length<2||
      p.examples.some(e=>!nonempty(e.text)||!nonempty(e.note_ja))||
      new Set(p.examples.map(e=>e.text)).size!==p.examples.length)
     throw Error("invalid pronunciation activity "+p.id);
 }
 if(!byKey.has("a0-01"))throw Error("missing introductory lesson");
 const counts={};
 for(const lesson of lessons){
   const plan=lesson.learning_plan,groups=new Map();
   if(!nonempty(lesson.goal_ja))throw Error("missing Can-do "+lesson.id);
   for(const exercise of lesson.exercises){
     const skill=skillForType[exercise.type];
     if(!skill)throw Error("unclassified exercise type "+exercise.type);
     if(!groups.has(skill))groups.set(skill,[]);
     groups.get(skill).push(exercise.id);
     counts[skill]=(counts[skill]??0)+1;
   }
   const t=tasks.get(plan.grammar_key);
   plan.skill_plan={goal_ja:lesson.goal_ja,review_status:"ai_draft",
     practice_groups:[...groups].map(([skill,exercise_ids])=>({skill,exercise_ids})),
     unassessed_skills:["spoken_interaction","spoken_production","listening_comprehension"],
     transfer_task:t?{id:t.id,prompt_ja:t.prompt_ja,criteria_ja:t.criteria_ja,sample_answer:t.sample_answer}:null,
     pronunciation:plan.grammar_key==="a0-01"?source.pronunciation:[]};
 }
 return {language,lessons:lessons.length,transfer_tasks:tasks.size,pronunciation_activities:source.pronunciation.length,practice_counts:counts};
}
