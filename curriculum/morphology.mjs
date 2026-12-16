// Local machine-readable teaching features, inspired by Universal Dependencies.
// These are projections of authored labels, not a morphological analyzer or dictionary.
// A form can have alternative analyses; do not merge them into impossible feature bundles.
const base={
 "単数":[{number:"singular"}],"複数":[{number:"plural"}],"不定詞":[{verb_form:"infinitive"}],
 "1人称単数":[{person:1,number:"singular"}],"2人称単数":[{person:2,number:"singular"}],"3人称単数":[{person:3,number:"singular"}],
 "3人称複数":[{person:3,number:"plural"}],"1人称複数":[{person:1,number:"plural"}],
 "現在":[{tense:"present"}],"過去":[{tense:"past"}],"過去分詞":[{verb_form:"participle",tense:"past"}],
 "比較級":[{degree:"comparative"}],"基本形":[{form_role:"base"}],"固定形":[{form_role:"fixed"}],
};
const maps={
 cantonese:{"正反疑問":[{construction:"a_not_a_question"}],"方向補語":[{construction:"directional_complement"}],"結果補語":[{construction:"resultative_complement"}]},
 german:{"対格":[{case:"accusative"}],"与格":[{case:"dative"}],"ich":[{person:1,number:"singular",tense:"present"}],"du":[{person:2,number:"singular",tense:"present"}],"er/sie/es":[{person:3,number:"singular",tense:"present"}],"wir/Sie":[{person:1,number:"plural",tense:"present"},{politeness:"formal",agreement_person:3,agreement_number:"plural",tense:"present"}],"現在3人称":[{person:3,number:"singular",tense:"present"}],"単数1・3人称":[{person:1,number:"singular"},{person:3,number:"singular"}],"1・3人称単数":[{person:1,number:"singular"},{person:3,number:"singular"}],"形容詞語尾-e":[{ending:"e"}]},
 korean:{"助数詞前":[{form_role:"counter_modifier"}],"主格":[{case:"nominative"}],"主語助詞付き":[{case:"nominative",construction:"particle_attached"}],"目的格":[{case:"accusative"}],"目的語助詞付き":[{case:"accusative",construction:"particle_attached"}],"主題":[{discourse_role:"topic"}],"辞書形":[{form_role:"dictionary"}],"子音後丁寧":[{speech_level:"haeyo",preceding_sound:"consonant"}],"母音後丁寧":[{speech_level:"haeyo",preceding_sound:"vowel"}],"正式":[{speech_level:"hapsyo"}],"丁寧":[{speech_level:"haeyo"}],"丁寧現在":[{speech_level:"haeyo",tense:"present"}],"正式現在":[{speech_level:"hapsyo",tense:"present"}],"非縮約形":[{form_role:"uncontracted"}],"目的格縮約":[{case:"accusative",form_role:"contracted"}],"未来連体形":[{verb_form:"adnominal",relative_time:"prospective"}],"現在連体形":[{verb_form:"adnominal",relative_time:"present"}],"過去連体形":[{verb_form:"adnominal",relative_time:"past"}],"連体形":[{verb_form:"adnominal"}],"名詞化":[{verb_form:"nominalized"}],"義務構文 -아/어야 하다 の接続形":[{construction:"obligation_connective"}],"確認しなければ":[{construction:"obligation_connective"}],"現時点では":[{construction:"temporal_expression"}]},
 swedish:{"目的格":[{case:"objective"}],"スピーヌム（ha と完了時制を作る形）":[{verb_form:"supine"}],"定形":[{definiteness:"definite"}],"不定形":[{definiteness:"indefinite"}],"定単数":[{definiteness:"definite",number:"singular"}],"不定単数":[{definiteness:"indefinite",number:"singular"}],"定複数":[{definiteness:"definite",number:"plural"}],"不定複数":[{definiteness:"indefinite",number:"plural"}],"en語":[{gender:"common",number:"singular"}],"ett語":[{gender:"neuter",number:"singular"}],"複数・定形":[{number:"plural"},{definiteness:"definite"}],"定形・複数":[{definiteness:"definite"},{number:"plural"}],"別表記":[{form_role:"orthographic_variant"}]},
 finnish:{"様格":[{case:"essive"}],"主格":[{case:"nominative"}],"属格":[{case:"genitive"}],"部分格":[{case:"partitive"}],"外格":[{case:"adessive"}],"内格":[{case:"inessive"}],"出格":[{case:"elative"}],"入格":[{case:"illative"}],"単数主格":[{case:"nominative",number:"singular"}],"複数主格":[{case:"nominative",number:"plural"}],"複数部分格":[{case:"partitive",number:"plural"}],"過去3人称":[{tense:"past",person:3}],"過去3人称複数":[{tense:"past",person:3,number:"plural"}],"過去1人称":[{tense:"past",person:1}],"条件法":[{mood:"conditional"}],"受動過去分詞":[{voice:"passive",verb_form:"participle",tense:"past"}],"受動現在":[{voice:"passive",tense:"present"}],"疑問":[{construction:"question_clitic"}],"私の本":[{possessor_person:1,possessor_number:"singular"}],"あなたの本":[{possessor_person:2,possessor_number:"singular"}],"私たちの本":[{possessor_person:1,possessor_number:"plural"}],"私の友人":[{possessor_person:1,possessor_number:"singular"}],"あなたの友人":[{possessor_person:2,possessor_number:"singular"}],"私の考えでは":[{possessor_person:1,possessor_number:"singular",case:"elative"}],"あなたの考えでは":[{possessor_person:2,possessor_number:"singular",case:"elative"}],"固定表現on tarpeen":[{construction:"fixed_expression"}],"副詞":[{part_of_speech:"adverb"}]}
};
const nounGender={
 german:{Zeit:"feminine",Buch:"neuter",Wasser:"neuter",Termin:"masculine",Erfahrung:"feminine",Entscheidung:"feminine",Vorschlag:"masculine",Meinung:"feminine",Voraussetzung:"feminine",Auswirkung:"feminine",Umfang:"masculine",Schlussfolgerung:"feminine",Zusammenhang:"masculine",Tisch:"masculine",Tasche:"feminine",Kind:"neuter",Freund:"masculine",Geschenk:"neuter",Antrag:"masculine",Firma:"feminine",Ergebnis:"neuter"},
 swedish:{tid:"common",bok:"common",vatten:"neuter",erfarenhet:"common",beslut:"neuter",förslag:"neuter",åsikt:"common",förutsättning:"common",konsekvens:"common",omfattning:"common",slutsats:"common",samband:"neuter",bröd:"neuter",mjölk:"common",äpple:"neuter",bord:"neuter",bil:"common",resultat:"neuter",underlag:"neuter"}
};
export function morphologyForForm(language,label){
 if(!maps[language])throw Error("unknown morphology language "+language);
 const analyses=[],unmapped_labels=[];
 for(const part of label.split(" / ")){
   const mapping=maps[language][part]??base[part];
   if(mapping)analyses.push(...mapping.map(a=>({...a})));else unmapped_labels.push(part);
 }
 return {analyses,unmapped_labels,status:unmapped_labels.length?(analyses.length?"partial":"unmapped"):"mapped"};
}
export function lexicalFeatures(language,lemma,pos){
 const gender=pos==="noun"?nounGender[language]?.[lemma]:undefined;
 return gender?{gender}:{};
}
export function annotateLexeme(language,lexeme){
 return {...lexeme,lexical_features:lexicalFeatures(language,lexeme.lemma,lexeme.part_of_speech),
   forms:lexeme.forms.map(f=>({...f,morphology:morphologyForForm(language,f.features)}))};
}
