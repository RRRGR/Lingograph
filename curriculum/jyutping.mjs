// Phonotactic spelling check, not a character-to-reading dictionary.
// Scheme: https://lshk.org/jyutping-scheme/ and https://jyutping.org/en/jyutping/
// The 2018 additions a and oet, syllabic m/ng, and rare finals are allowed.
const initials = ["", "b", "p", "m", "f", "d", "t", "n", "l", "g", "k", "ng", "h", "gw", "kw", "w", "z", "c", "s", "j"];
const finals = new Set("i iu im in ip it ing ik yu yun yut u ui un ut um ung up uk e ei en eu em eng ep et ek eoi eon eot oe oeng oet oek o ou oi on ong ot ok a ai au am an ang ap at ak aa aai aau aam aan aang aap aat aak".split(" "));
export function validJyutpingSyllable(syllable) {
  const match = /^([a-z]+)([1-6])$/.exec(syllable);
  if (!match) return false;
  const [, body, tone] = match;
  if (body === "m" || body === "ng") return true;
  if (/[ptk]$/.test(body) && !["1", "3", "6"].includes(tone)) return false;
  return initials.some(initial => body.startsWith(initial) && finals.has(body.slice(initial.length)));
}
export function validJyutping(reading) {
  return typeof reading === "string" && reading.split(" ").every(validJyutpingSyllable);
}
