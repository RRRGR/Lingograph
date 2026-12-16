// Authored teaching prerequisites; no inference from label similarity.
// Existing concept IDs and lesson ordering are preserved.
export function extendGrammarGraph(language, manifests, source) {
  const lessons=Object.values(manifests).flatMap(m=>m.units.flatMap(u=>u.lessons));
  const nodes=[], byKey=new Map(), byId=new Map();
  for(const lesson of lessons){
    for(const [i,concept] of (lesson.learning_plan.grammar_concepts??[]).entries()){
      const key=lesson.learning_plan.grammar_key+":"+(i+1);
      if(byKey.has(key)||byId.has(concept.id))throw Error("duplicate grammar concept "+key);
      const node={key,concept,lesson,index:nodes.length};
      nodes.push(node);byKey.set(key,node);byId.set(concept.id,node);
    }
  }
  const assigned=new Set();
  for(const line of source.trim().split(/\r?\n/u).filter(Boolean)){
    const [key,rawDeps,reason,...extra]=line.split("|");
    const target=byKey.get(key);
    if(!target||assigned.has(key)||target.concept.dependency_status!=="legacy_cluster"||extra.length||!reason?.trim()||!rawDeps)
      throw Error(language+": invalid grammar dependency row "+line);
    const deps=rawDeps.split(",").map(k=>byKey.get(k));
    if(deps.some(d=>!d||d.index>=target.index)||new Set(deps).size!==deps.length)
      throw Error(language+": unknown, duplicate or forward grammar prerequisite "+line);
    target.concept.prerequisite_ids=deps.map(d=>d.concept.id);
    target.concept.dependency_status="editorial_draft";
    target.concept.dependency_reason_ja=reason;
    assigned.add(key);
  }
  for(const node of nodes){
    const deps=node.concept.prerequisite_ids;
    if(new Set(deps).size!==deps.length||deps.some(id=>!byId.has(id)||byId.get(id).index>=node.index))
      throw Error(language+": invalid grammar graph "+node.key);
  }
  const graphNodes=nodes.map(({key,concept,lesson})=>({key,lesson_id:lesson.id,level:lesson.level,...concept}));
  return {language,review_status:"ai_draft",nodes:graphNodes,report:{
    concepts:nodes.length,editorial_draft:assigned.size,
    explicit:graphNodes.filter(n=>n.dependency_status==="explicit").length,
    legacy_cluster:graphNodes.filter(n=>n.dependency_status==="legacy_cluster").length,
    edges:graphNodes.reduce((n,x)=>n+x.prerequisite_ids.length,0)
  }};
}
