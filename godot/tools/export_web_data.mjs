import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..', '..');
const GAME = path.join(ROOT, '九霄灵策 · 东方神话卡牌（修复版）.html');
const OUT = path.resolve(HERE, '..');
const DATA = path.join(OUT, 'data');
const ART = path.join(OUT, 'assets');

fs.mkdirSync(DATA, { recursive: true });
fs.mkdirSync(path.join(ART, 'cards'), { recursive: true });
fs.mkdirSync(path.join(ART, 'heroes'), { recursive: true });

const browser = await chromium.launch({
  headless: true,
  args: ['--allow-file-access-from-files', '--disable-gpu'],
});
const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
await page.goto('file://' + GAME, { waitUntil: 'load', timeout: 60000 });
await page.waitForFunction(() => !!window.__DUEL__, { timeout: 20000 });

const payload = await page.evaluate(() => {
  const clean = value => {
    if (value == null) return value;
    if (typeof value === 'function') return undefined;
    if (Array.isArray(value)) return value.map(clean);
    if (typeof value === 'object') {
      const out = {};
      for (const [k, v] of Object.entries(value)) {
        if (typeof v === 'function') continue;
        out[k] = clean(v);
      }
      return out;
    }
    return value;
  };
  const cards = Object.entries(window.__DUEL__.CARDS).map(([id, card]) => ({
    id,
    name: card.name,
    type: card.type || 'monster',
    cost: Number(card.cost || 0),
    atk: Number(card.atk || 0),
    hp: Number(card.hp || 0),
    faction: card.faction || '中立',
    tribe: card.tribe || '',
    rarity: card.rarity || 'common',
    text: card.text || '',
    flavor: card.flavor || '',
    keywords: Array.isArray(card.keywords) ? card.keywords.slice() : [],
    extra: !!card.extra,
    token: !!card.token,
    collectOnly: !!card.collectOnly,
    materials: Array.isArray(card.materials) ? card.materials.slice() : [],
    maxCopies: card.maxCopies || 0,
    signatureOwner: typeof signatureOwner === 'function' ? (signatureOwner(card) || '') : '',
    hasArt: typeof CARD_IMAGES !== 'undefined' && !!CARD_IMAGES[card.id],
  }));
  const heroes = Object.values(window.__DUEL__.HEROES).map(hero => ({
    id: hero.id,
    name: hero.name,
    title: hero.title || '',
    faction: hero.faction || '',
    hp: Number(hero.hp || 30),
    quote: hero.quote || '',
    lore: Array.isArray(hero.lore) ? hero.lore.slice() : [],
    power: clean(hero.power || {}),
    deck: Array.isArray(hero.deck) ? hero.deck.slice() : [],
    extraDeck: Array.isArray(hero.extraDeck) ? hero.extraDeck.slice() : [],
    signature: Array.isArray(hero.signature) ? hero.signature.slice() : [],
  }));
  const presets = Object.values(eval('PRESETS')).map(p => clean(p));
  const trials = eval('TRIAL_LESSONS').map(t => clean(t));
  const factions = clean(eval('FACTIONS'));
  return { cards, heroes, presets, trials, factions };
});

fs.writeFileSync(path.join(DATA, 'cards.json'), JSON.stringify(payload.cards, null, 2));
fs.writeFileSync(path.join(DATA, 'heroes.json'), JSON.stringify(payload.heroes, null, 2));
fs.writeFileSync(path.join(DATA, 'presets.json'), JSON.stringify(payload.presets, null, 2));
fs.writeFileSync(path.join(DATA, 'trials.json'), JSON.stringify(payload.trials, null, 2));
fs.writeFileSync(path.join(DATA, 'factions.json'), JSON.stringify(payload.factions, null, 2));

const artIds = payload.cards.filter(c => c.hasArt).map(c => c.id);
const manifest = {};
for (let i = 0; i < artIds.length; i += 20) {
  const batch = artIds.slice(i, i + 20);
  const images = await page.evaluate(ids => {
    const out = {};
    for (const id of ids) {
      if (typeof CARD_IMAGES !== 'undefined' && CARD_IMAGES[id]) out[id] = CARD_IMAGES[id];
    }
    return out;
  }, batch);
  for (const [id, uri] of Object.entries(images)) {
    const match = /^data:image\/(\w+);base64,(.+)$/s.exec(uri);
    if (!match) continue;
    const ext = match[1] === 'jpeg' ? 'jpg' : match[1];
    const safe = id.replace(/[^a-zA-Z0-9_-]/g, '_');
    const file = path.join(ART, 'cards', `${safe}.${ext}`);
    fs.writeFileSync(file, Buffer.from(match[2], 'base64'));
    manifest[id] = `res://assets/cards/${safe}.${ext}`;
  }
}

const heroArt = {};
for (const hero of payload.heroes) {
  for (const key of [`hero_${hero.id}`, hero.id]) {
    const uri = await page.evaluate(k => {
      if (typeof CARD_IMAGES === 'undefined' || !CARD_IMAGES[k]) return null;
      return CARD_IMAGES[k];
    }, key);
    if (!uri) continue;
    const match = /^data:image\/(\w+);base64,(.+)$/s.exec(uri);
    if (!match) continue;
    const ext = match[1] === 'jpeg' ? 'jpg' : match[1];
    const file = path.join(ART, 'heroes', `${hero.id}.${ext}`);
    fs.writeFileSync(file, Buffer.from(match[2], 'base64'));
    heroArt[hero.id] = `res://assets/heroes/${hero.id}.${ext}`;
    break;
  }
}

fs.writeFileSync(path.join(DATA, 'art_manifest.json'), JSON.stringify({ cards: manifest, heroes: heroArt }, null, 2));
fs.writeFileSync(path.join(DATA, 'export_summary.json'), JSON.stringify({
  exportedAt: new Date().toISOString(),
  cards: payload.cards.length,
  heroes: payload.heroes.length,
  presets: payload.presets.length,
  trials: payload.trials.length,
  cardArt: Object.keys(manifest).length,
  heroArt: Object.keys(heroArt).length,
}, null, 2));

console.log(JSON.stringify({
  cards: payload.cards.length,
  heroes: payload.heroes.length,
  presets: payload.presets.length,
  trials: payload.trials.length,
  cardArt: Object.keys(manifest).length,
  heroArt: Object.keys(heroArt).length,
}, null, 2));
await browser.close();
