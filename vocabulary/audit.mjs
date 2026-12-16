// Editorial screening and a normalized, non-destructive vocabulary projection.
// Exact snapshots prevent a review record silently surviving changed content.
import {annotateLexeme} from "../curriculum/morphology.mjs";
export function reviewSnapshot(entry) {
  return {
    meaning_ja: entry.meaning_ja, example: entry.example,
    example_translation_ja: entry.example_translation_ja,
    usage_ja: entry.usage_ja, part_of_speech: entry.part_of_speech,
    forms: entry.forms, reading: entry.reading, example_reading: entry.example_reading,
    level: entry.level
  };
}
const fields = new Set(["meaning_ja","example","example_translation_ja","usage_ja","part_of_speech","forms","reading","example_reading","level"]);
export function auditVocabulary(entries, ledger) {
  if (ledger.version !== 1 || !Array.isArray(ledger.records)) throw Error("invalid vocabulary review ledger");
  const byId = new Map(entries.map(e => [e.id,e]));
  const reviews = new Map();
  for (const r of ledger.records) {
    const e = byId.get(r.id);
    if (!e || reviews.has(r.id)) throw Error("unknown or duplicate review ID: "+r.id);
    if (r.status !== "ai_editorial_screening" || !/^\d{4}-\d{2}-\d{2}$/.test(r.date) ||
        !Array.isArray(r.fields) || !r.fields.length || r.fields.some(f => !fields.has(f)) ||
        !Array.isArray(r.changed_fields) || r.changed_fields.some(f => !fields.has(f)) ||
        typeof r.note_ja !== "string" || !r.note_ja.trim() ||
        !Array.isArray(r.references) || r.references.some(s => !/^https:\/\//.test(s.url) || !s.scope?.trim()))
      throw Error("invalid review metadata: "+r.id);
    if (JSON.stringify(reviewSnapshot(e)) !== JSON.stringify(r.snapshot)) throw Error("stale vocabulary review: "+r.id);
    reviews.set(r.id,r);
  }
  const lexemes = new Map();
  const output = entries.map(e => {
    const r = reviews.get(e.id);
    const annotated=annotateLexeme(e.language,e);
    // A screening is not independent or native-speaker review; retain the published status.
    const editorial_review = r ? {status:r.status,date:r.date,fields:r.fields,changed_fields:r.changed_fields,note_ja:r.note_ja,references:r.references} : null;
    const lexeme_id = e.language+"."+encodeURIComponent(e.lemma)+"."+e.part_of_speech;
    let lex = lexemes.get(lexeme_id);
    if (!lex) {
      lex={id:lexeme_id,language:e.language,lemma:e.lemma,part_of_speech:e.part_of_speech,lexical_features:annotated.lexical_features,senses:[]};
      lexemes.set(lexeme_id,lex);
    }
    lex.senses.push({id:e.id,sense_slug:e.sense_id,meaning_ja:e.meaning_ja,usage_ja:e.usage_ja,level:e.level,level_status:"provisional",reading:e.reading,
      forms:annotated.forms.map(f=>({display:f.display,features_label:f.features,morphology:f.morphology})),
      examples:[{id:e.id+".example.1",sense_id:e.id,text:e.example,translation_ja:e.example_translation_ja,reading:e.example_reading}],
      review_status:e.review_status,editorial_review});
    return {...annotated,editorial_review};
  });
  const byLanguage={};
  for (const e of output) {
    const s=byLanguage[e.language]??={total:0,screened:0,changed:0,with_references:0,independent_review:0};
    s.total++;
    if(e.editorial_review){s.screened++;if(e.editorial_review.changed_fields.length)s.changed++;if(e.editorial_review.references.length)s.with_references++;}
  }
  return {entries:output,lexicon:{version:1,lexemes:[...lexemes.values()]},review_report:{version:1,scope:"AI editorial screening of gloss/example/translation; not independent verification",languages:byLanguage,total:output.length,screened:reviews.size,unscreened:output.length-reviews.size,independently_reviewed:0}};
}
