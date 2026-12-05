// UULA_PDF_CORE \u2014 the work of the UULA PDF helper (Mac). Run by "UULA PDF.app" (AppleScript) with
//   run script <this file> in "JavaScript" with parameters {command, ...}
// The helper downloads the newest copy of this file from the Toolkit site at every export (falls back to its own copy).
// The pure part (XML \u2192 Hindi digits, image sizes, links) also runs in node for the tests (module.exports at the end).
// Note: the build escapes every non-ASCII character of this file to \uXXXX (so the file is pure ASCII on the Mac).
var CORE_VERSION = '2.1';

// ======================= pure part =======================
var HD = '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669';
var EN_TAG = 'UULA_PDF_EN';           // set by the PDF tool: keep this shape / slide in English digits

function hindiDigits(s) { return s.replace(/[0-9]/g, function (d) { return HD.charAt(+d); }); }

// digits of one text node \u2192 Hindi (the decimal point is kept as written). Entities (&#160;) stay. In normal text a word with Latin letters (UULA.COM, fx-991, www\u2026) stays.
function convertText(t, isMath) {
  var parts = t.split(/(&[#A-Za-z0-9]+;)/);
  var plain = parts.map(function (p, i) { return i % 2 ? ' ' : p; }).join('');
  if (!/[0-9]/.test(plain)) return t;
  var out = '';
  for (var i = 0; i < parts.length; i++) {
    if (i % 2) { out += parts[i]; continue; }
    out += parts[i].replace(/[^\s]+/g, function (tok) {
      if (!isMath && /[A-Za-z@\/\\]/.test(tok)) return tok;
      return hindiDigits(tok.replace(/([0-9])%/g, '$1\u066a'));
    });
  }
  return out;
}

// element ranges of shapes (nesting kept): [{name, s, e, nvEnd}]
function shapeRanges(xml) {
  var re = /<(\/?)p:(sp|grpSp|pic|graphicFrame|cxnSp)(?=[\s>\/])[^>]*?(\/?)>/g, m, stack = [], out = [];
  while ((m = re.exec(xml))) {
    if (m[1]) { var o = stack.pop(); if (o) { o.e = re.lastIndex; out.push(o); } }
    else if (m[3]) out.push({ name: m[2], s: m.index, e: re.lastIndex, nvEnd: re.lastIndex });
    else stack.push({ name: m[2], s: m.index });
  }
  out.forEach(function (r) { var k = xml.indexOf('</p:nv', r.s); r.nvEnd = k > 0 && k < r.e ? k : r.s; });
  return out.sort(function (a, b) { return a.s - b.s; });
}

function relsMap(relsXml) {
  var map = {}, re = /<Relationship\b([^>]*)\/?>/g, m;
  while ((m = re.exec(relsXml || ''))) {
    var a = m[1], id = (a.match(/\bId="([^"]*)"/) || [])[1], tg = (a.match(/\bTarget="([^"]*)"/) || [])[1];
    if (id) map[id] = { target: (tg || '').replace(/&amp;/g, '&'), external: /TargetMode="External"/.test(a), type: (a.match(/\bType="([^"]*)"/) || [])[1] || '' };
  }
  return map;
}
// "../media/image1.png" from "ppt/slides/" \u2192 "ppt/media/image1.png"
function resolvePart(baseDir, target) {
  var p = (baseDir + target).split('/'), out = [];
  p.forEach(function (x) { if (x === '..') out.pop(); else if (x && x !== '.') out.push(x); });
  return out.join('/');
}
function tagNames(nvXml, rels, tags) {
  var names = [], re = /<p:tags\s+r:id="([^"]+)"/g, m;
  while ((m = re.exec(nvXml))) {
    var r = rels[m[1]]; if (!r) continue;
    var t = tags(resolvePart('ppt/slides/', r.target)) || '';
    var tr = /<p:tag\s+name="([^"]+)"\s+val="([^"]*)"/g, n;
    while ((n = tr.exec(t))) names.push({ name: n[1].toUpperCase(), val: n[2] });
  }
  return names;
}
function hasTag(list, name) { return list.some(function (t) { return t.name === name; }); }

// is this slide kept in English digits? (cover)
function slideInfo(xml, rels, tags, index, layoutName) {
  var ranges = shapeRanges(xml), myNumber = false;
  ranges.forEach(function (r) { if (hasTag(tagNames(xml.slice(r.s, r.nvEnd), rels, tags), 'MYNUMBER')) myNumber = true; });
  var tail = xml.slice(xml.lastIndexOf('</p:spTree>') + 1);
  var slideTags = tagNames(tail, rels, tags);
  var cover = hasTag(slideTags, EN_TAG) || /cover|\u063a\u0644\u0627\u0641/i.test(layoutName || '') || (index === 0 && !myNumber);
  return { cover: cover, hidden: /<p:sld\b[^>]*\bshow="0"/.test(xml), myNumber: myNumber, ranges: ranges };
}

// the slide XML with Hindi digits (cover slides: unchanged). Returns {xml, n}.
var FOOTER = 0.92;   // a shape whose top is in the bottom 8% of the slide is the footer (page number\u2026): it keeps English digits
function convertSlide(xml, rels, tags, info, sld) {
  if (info.cover) return { xml: xml, n: 0 };
  var skip = [];
  info.ranges.forEach(function (r) {
    var nv = xml.slice(r.s, r.nvEnd), tl = tagNames(nv, rels, tags);
    if (hasTag(tl, 'MYNUMBER') || hasTag(tl, EN_TAG) || /<p:ph\b[^>]*\btype="(sldNum|dt|ftr)"/.test(nv)) { skip.push([r.s, r.e]); return; }
    if (sld && sld.cy) { var b = slideBox(xml, info.ranges, r); if (b && b.y > sld.cy * FOOTER) skip.push([r.s, r.e]); }
  });
  var re = /<a:fld\b[\s\S]*?<\/a:fld>/g, m;
  while ((m = re.exec(xml))) skip.push([m.index, re.lastIndex]);
  re = /<a:r>((?:(?!<\/a:r>)[\s\S])*)<\/a:r>/g;
  while ((m = re.exec(xml))) if (m[1].indexOf('hlinkClick') >= 0) skip.push([m.index, re.lastIndex]);
  var inSkip = function (i) { for (var k = 0; k < skip.length; k++) if (i >= skip[k][0] && i < skip[k][1]) return true; return false; };
  var n = 0;
  var out = xml.replace(/<(a:t|m:t)(\s[^>]*)?>([^<]*)<\/(a:t|m:t)>/g, function (all, tg, at, txt, tg2, off) {
    if (inSkip(off)) return all;
    var c = convertText(txt, tg === 'm:t');
    if (c !== txt) n++;
    return '<' + tg + (at || '') + '>' + c + '</' + tg2 + '>';
  });
  return { xml: out, n: n };
}

// ---- geometry ----
function num(s, name) { var m = s.match(new RegExp('\\b' + name + '="(-?\\d+)"')); return m ? +m[1] : 0; }
function ownXfrm(xml, r) {
  // the shape's own xfrm (in spPr / grpSpPr / p:xfrm of a graphicFrame), right after its nv part
  var from = r.nvEnd, to = r.e;
  var seg = xml.slice(from, to), k = seg.search(/<(a|p):xfrm\b/);
  if (k < 0) return null;
  var end = seg.indexOf('</', k); var close = seg.indexOf(seg.charAt(k + 1) === 'a' ? '</a:xfrm>' : '</p:xfrm>', k);
  var x = seg.slice(k, close > 0 ? close : end);
  var off = x.match(/<a:off\b[^>]*>/), ext = x.match(/<a:ext\b[^>]*>/), choff = x.match(/<a:chOff\b[^>]*>/), chext = x.match(/<a:chExt\b[^>]*>/);
  if (!off || !ext) return null;
  return { x: num(off[0], 'x'), y: num(off[0], 'y'), w: num(ext[0], 'cx'), h: num(ext[0], 'cy'),
    cx: choff ? num(choff[0], 'x') : 0, cy: choff ? num(choff[0], 'y') : 0, cw: chext ? num(chext[0], 'cx') : 0, ch: chext ? num(chext[0], 'cy') : 0 };
}
// the shape's box on the slide (through its groups)
function slideBox(xml, ranges, r) {
  var b = ownXfrm(xml, r); if (!b) return null;
  var box = { x: b.x, y: b.y, w: b.w, h: b.h };
  var groups = ranges.filter(function (g) { return g.name === 'grpSp' && g.s < r.s && g.e >= r.e; }).sort(function (a, c) { return c.s - a.s; });
  for (var i = 0; i < groups.length; i++) {
    var g = ownXfrm(xml, groups[i]); if (!g || !g.cw || !g.ch) continue;
    var sx = g.w / g.cw, sy = g.h / g.ch;
    box = { x: g.x + (box.x - g.cx) * sx, y: g.y + (box.y - g.cy) * sy, w: box.w * sx, h: box.h * sy };
  }
  return box;
}

// clickable areas of one slide: [{x,y,w,h (0..1 of the slide), url | page}]
function slideLinks(xml, rels, ranges, sld, slidePartIndex) {
  var out = [], seen = {};
  ranges.forEach(function (r) {
    var nv = xml.slice(r.s, r.nvEnd), id = (nv.match(/<a:hlinkClick\b[^>]*\br:id="([^"]+)"/) || [])[1];
    var act = (nv.match(/<a:hlinkClick\b[^>]*\baction="([^"]+)"/) || [])[1] || '';
    if (!id && r.name === 'sp') {      // a text box whose whole text is one link
      var body = xml.slice(r.nvEnd, r.e), runs = body.match(/<a:r>(?:(?!<\/a:r>)[\s\S])*<\/a:r>/g) || [];
      var ids = runs.map(function (x) { return (x.match(/<a:hlinkClick\b[^>]*\br:id="([^"]+)"/) || [])[1] || ''; });
      if (ids.length && ids.every(function (x) { return x && x === ids[0]; })) id = ids[0];
    }
    var target = null;
    if (id && rels[id]) {
      var rl = rels[id];
      if (rl.external && /^(https?:|mailto:)/i.test(rl.target)) target = { url: rl.target };
      else if (/slide\d+\.xml$/.test(rl.target)) { var pi = slidePartIndex[resolvePart('ppt/slides/', rl.target)]; if (pi != null) target = { page: pi }; }
    } else if (/hlinkshowjump\?jump=(next|previous|first|last)slide/.test(act)) target = { jump: RegExp.$1 };
    if (!target) return;
    var b = slideBox(xml, ranges, r); if (!b || b.w <= 0 || b.h <= 0) return;
    var l = { x: b.x / sld.cx, y: b.y / sld.cy, w: b.w / sld.cx, h: b.h / sld.cy };
    for (var k in target) l[k] = target[k];
    var key = [l.x, l.y, l.w, l.h, l.url, l.page, l.jump].map(String).join('|');
    if (!seen[key]) { seen[key] = 1; out.push(l); }
  });
  return out;
}

// the pixels each picture needs: {media path: {w, h}} (in pixels at ppi), for one part (slide, layout, master)
function imageNeeds(xml, rels, partDir, sld, ppi, need) {
  var ranges = shapeRanges(xml);
  var add = function (rid, wEmu, hEmu, src) {
    var r = rels[rid]; if (!r || r.external) return;
    var p = resolvePart(partDir, r.target); if (!/\.(png|jpe?g|tiff?|gif|bmp)$/i.test(p)) return;
    var vw = 1 - (num(src, 'l') + num(src, 'r')) / 100000, vh = 1 - (num(src, 't') + num(src, 'b')) / 100000;
    vw = vw > 0.02 ? vw : 1; vh = vh > 0.02 ? vh : 1;
    var w = wEmu / 914400 / vw * ppi, h = hEmu / 914400 / vh * ppi;
    var o = need[p] || (need[p] = { w: 0, h: 0 });
    o.w = Math.max(o.w, w); o.h = Math.max(o.h, h);
  };
  ranges.forEach(function (r) {
    if (r.name !== 'pic' && r.name !== 'sp') return;
    var body = xml.slice(r.nvEnd, r.e);
    if (r.name === 'sp' && body.indexOf('<a:blipFill') < 0) return;
    var b = slideBox(xml, ranges, r); if (!b) return;
    var re = /<a:blip\b[^>]*\br:embed="([^"]+)"/g, m, src = (body.match(/<a:srcRect\b[^>]*>/) || [''])[0];
    while ((m = re.exec(body))) add(m[1], Math.abs(b.w), Math.abs(b.h), src);
  });
  var bg = xml.match(/<p:bg>[\s\S]*?<\/p:bg>/);
  if (bg) { var mm = bg[0].match(/<a:blip\b[^>]*\br:embed="([^"]+)"/); if (mm) add(mm[1], sld.cx, sld.cy, ''); }
  return need;
}

// "1\u060c 3-5" (Arabic or English digits) \u2192 {1:1, 3:1, 4:1, 5:1}
function slideSet(text) {
  var o = {}, t = String(text || '').replace(/[\u0660-\u0669]/g, function (d) { return d.charCodeAt(0) - 0x660; }).replace(/[\u060c\u061b;\s]+/g, ',');
  t.split(',').forEach(function (part) {
    var m = part.match(/^(\d+)(?:[-\u2013](\d+))?$/); if (!m) return;
    var a = +m[1], b = m[2] ? +m[2] : a; if (b < a) { var x = a; a = b; b = x; }
    for (var i = a; i <= b && i - a < 2000; i++) o[i] = 1;
  });
  return o;
}

// the whole prepare step on an unzipped .pptx (files read/written through io): Hindi digits + links + image needs
function prepare(io, ppi, enSlides) {
  var en = slideSet(enSlides);   // slides chosen in the settings to keep English digits
  var pres = io.read('ppt/presentation.xml'), prels = relsMap(io.read('ppt/_rels/presentation.xml.rels'));
  var sz = pres.match(/<p:sldSz\b[^>]*>/); var sld = { cx: num(sz[0], 'cx'), cy: num(sz[0], 'cy') };
  var ids = [], re = /<p:sldId\b[^>]*\br:id="([^"]+)"/g, m;
  while ((m = re.exec(pres))) ids.push(resolvePart('ppt/', prels[m[1]].target));
  var partIndex = {}; ids.forEach(function (p, i) { partIndex[p] = i; });
  var tagCache = {}, tags = function (p) { return p in tagCache ? tagCache[p] : (tagCache[p] = io.read(p)); };
  var res = { slides: ids.length, hidden: [], covers: [], changed: 0, links: [], warn: [], sld: sld };
  var need = {};
  ids.forEach(function (part, i) {
    var dir = part.replace(/[^\/]+$/, ''), name = part.slice(dir.length);
    var xml = io.read(part), rels = relsMap(io.read(dir + '_rels/' + name + '.rels'));
    var layout = ''; for (var k in rels) if (/slideLayout/.test(rels[k].type)) layout = resolvePart(dir, rels[k].target);
    var lxml = layout ? io.read(layout) || '' : '';
    var lname = (lxml.match(/<p:cSld\s+name="([^"]*)"/) || [])[1] || '';
    var info = slideInfo(xml, rels, tags, i, lname);
    if (en[i + 1]) info.cover = true;
    if (info.hidden) res.hidden.push(i);
    if (info.cover) res.covers.push(i + 1);
    var c = convertSlide(xml, rels, tags, info, sld);
    if (c.n) { io.write(part, c.xml); res.changed += c.n; }
    slideLinks(xml, rels, info.ranges, sld, partIndex).forEach(function (l) { l.slide = i; res.links.push(l); });
    imageNeeds(xml, rels, dir, sld, ppi, need);
    // UULA Math pictures drawn with English digits can't be changed here (they are pictures): tell the user
    if (!info.cover) info.ranges.forEach(function (r) {
      var tl = tagNames(xml.slice(r.s, r.nvEnd), rels, tags), parts = {};
      tl.forEach(function (t) { var mm = t.name.match(/^UULA_AEQ(?:_(\d+))?$/); if (mm) parts[mm[1] || 1] = t.val; });
      if (!parts[1]) return;
      var whole = ''; for (var k = 1; parts[k] != null; k++) whole += parts[k];
      try { if (/[0-9]/.test(JSON.parse(decodeURIComponent(whole)).c || '')) res.warn.push(i + 1); } catch (e) {}
    });
  });
  // layouts and masters are drawn too (the watermark\u2026): their pictures need pixels as well
  (io.list('ppt/slideLayouts') || []).concat(io.list('ppt/slideMasters') || []).forEach(function (p) {
    if (!/\.xml$/.test(p)) return;
    var dir = p.replace(/[^\/]+$/, ''), name = p.slice(dir.length);
    imageNeeds(io.read(p) || '', relsMap(io.read(dir + '_rels/' + name + '.rels')), dir, sld, ppi, need);
  });
  res.need = need;
  res.warn = res.warn.filter(function (v, i, a) { return a.indexOf(v) === i; });
  return res;
}

// the new size of a picture: null = keep. (only made smaller, never larger; small gains are skipped)
function newMaxSide(px, need) {
  if (!px || !px.w || !px.h || !need) return null;
  var s = Math.max(need.w / px.w, need.h / px.h);
  if (!(s < 0.8)) return null;
  var side = Math.ceil(Math.max(px.w, px.h) * s);
  return side >= 16 ? side : 16;
}

// the export's progress, read by the PDF tool (http://127.0.0.1:47615): step 1 save \u00b7 2 digits \u00b7 3 pictures \u00b7 4 PDF \u00b7 5 links+save \u00b7 6 done \u00b7 -1 error
// ASCII JSON (non-ASCII as \uXXXX), so its byte length is its length
function progressJson(id, step, a, b) {
  var o = { id: id || '', step: step };
  if (step === 6) { o.done = true; o.size = +a || 0; o.name = b || ''; }
  if (step === -1) o.error = a || '';
  return JSON.stringify(o).replace(/[\u0080-\uffff]/g, function (ch) { return '\\u' + ('000' + ch.charCodeAt(0).toString(16)).slice(-4); });
}

// "uulapdf://export?file=\u2026&ppi=200&t=<id>" or a path \u2192 {file, ppi, id}
function parseArg(u) {
  var file = u, ppi = 200, id = '', given = false, en = null;
  if (/^uulapdf:/i.test(u)) {
    var q = u.slice(u.indexOf('?') + 1).split('&'); file = '';
    q.forEach(function (kv) {
      var i = kv.indexOf('='), k = kv.slice(0, i), v = decodeURIComponent(kv.slice(i + 1).replace(/\+/g, ' '));
      if (k === 'file') file = v; if (k === 'ppi') { ppi = +v || 200; given = true; } if (k === 't') id = v; if (k === 'en') en = v;
    });
  }
  if (/^file:\/\//i.test(file)) file = decodeURIComponent(file.replace(/^file:\/\/(localhost)?/i, ''));
  return { file: file, ppi: Math.max(96, Math.min(600, ppi)), id: id, ppiGiven: given, en: en };
}

// ======================= messages (Arabic, the helper's dialogs) =======================
var MSG = {
  title: 'UULA PDF',
  ready: 'UULA PDF \u062c\u0627\u0647\u0632 \u2713\n\n\u0635\u062f\u0651\u0631 \u0645\u0646 \u0623\u062f\u0627\u0629 PDF \u0641\u064a \u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a (UULA Toolkit)\u060c\n\u0623\u0648 \u0627\u0633\u062d\u0628 \u0645\u0644\u0641 \u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a \u0625\u0644\u0649 \u0647\u0630\u0627 \u0627\u0644\u062a\u0637\u0628\u064a\u0642.',
  cloud: '\u0627\u0644\u0645\u0644\u0641 \u0645\u062d\u0641\u0648\u0638 \u0639\u0644\u0649 \u0627\u0644\u0633\u062d\u0627\u0628\u0629 (OneDrive / SharePoint).\n\u0627\u062d\u0641\u0638 \u0646\u0633\u062e\u0629 \u0645\u0646\u0647 \u0639\u0644\u0649 \u062c\u0647\u0627\u0632\u0643 \u062b\u0645 \u0635\u062f\u0651\u0631 \u0645\u0646\u0647\u0627.',
  notSaved: '\u0627\u062d\u0641\u0638 \u0645\u0644\u0641 \u0627\u0644\u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a \u0623\u0648\u0644\u0627\u064b \u062b\u0645 \u0635\u062f\u0651\u0631.',
  notPptx: '\u0647\u0630\u0627 \u0644\u064a\u0633 \u0645\u0644\u0641 \u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a (pptx).',
  start: '\u062c\u0627\u0631\u064d \u0627\u0644\u062a\u0635\u062f\u064a\u0631\u2026',
  done: '\u062a\u0645 \u0627\u0644\u062a\u0635\u062f\u064a\u0631 \u2713',
  wDrop: '\u0627\u0633\u062d\u0628 \u0645\u0644\u0641\u0627\u062a \u0627\u0644\u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a \u0647\u0646\u0627', wOr: '\u0623\u0648', wChoose: '\u0627\u062e\u062a\u0631 \u0645\u0644\u0641\u0627\u062a\u2026', wConvert: '\u062a\u062d\u0648\u064a\u0644', wOut: '\u062d\u0641\u0638 PDF \u0641\u064a:', wOutSame: '\u0628\u062c\u0627\u0646\u0628 \u0645\u0644\u0641 \u0627\u0644\u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a', wOutChange: '\u062a\u063a\u064a\u064a\u0631\u2026', wOutReset: '\u0627\u0641\u062a\u0631\u0627\u0636\u064a', wFile: '\u0627\u0644\u0645\u0644\u0641', wEnCol: '\u0634\u0631\u0627\u0626\u062d \u0628\u0623\u0631\u0642\u0627\u0645 \u0625\u0646\u062c\u0644\u064a\u0632\u064a\u0629', wRemove: '\u0625\u0632\u0627\u0644\u0629', wEmpty: '\u0623\u0636\u0641 \u0645\u0644\u0641\u064b\u0627 \u0623\u0648 \u0623\u0643\u062b\u0631\u060c \u0627\u0643\u062a\u0628 \u0627\u0644\u0634\u0631\u0627\u0626\u062d \u0627\u0644\u062a\u064a \u062a\u0628\u0642\u0649 \u0623\u0631\u0642\u0627\u0645\u0647\u0627 \u0625\u0646\u062c\u0644\u064a\u0632\u064a\u0629\u060c \u062b\u0645 \u0627\u0636\u063a\u0637 \u00ab\u062a\u062d\u0648\u064a\u0644\u00bb', wDoneN: '\u062a\u0645 \u062a\u062d\u0648\u064a\u0644 %1 \u0645\u0646 %2 \u2713', wFailN: '\u0644\u0645 \u064a\u062a\u062d\u0648\u0644: %1', wNext: '\u0645\u0644\u0641', wQuality: '\u062f\u0642\u0629 \u0627\u0644\u0635\u0648\u0631', wEn: '\u0634\u0631\u0627\u0626\u062d \u0628\u0623\u0631\u0642\u0627\u0645 \u0625\u0646\u062c\u0644\u064a\u0632\u064a\u0629:', wEnPh: '\u0645\u062b\u0644: 1\u060c 3-5', wHint: '\u064a\u064f\u062d\u0641\u0638 PDF \u0628\u062c\u0627\u0646\u0628 \u0627\u0644\u0645\u0644\u0641 \u2022 \u0623\u0631\u0642\u0627\u0645 \u0647\u0646\u062f\u064a\u0629 \u2022 \u0631\u0648\u0627\u0628\u0637 \u2022 \u062d\u062c\u0645 \u0635\u063a\u064a\u0631',
  qS: '\u0635\u063a\u064a\u0631', qM: '\u0645\u062a\u0648\u0633\u0637', qH: '\u0639\u0627\u0644\u064a\u0629',
  p1: '\u062d\u0641\u0638 \u0627\u0644\u0645\u0644\u0641\u2026', p2: '\u062a\u062d\u0648\u064a\u0644 \u0627\u0644\u0623\u0631\u0642\u0627\u0645 \u0648\u062a\u0635\u063a\u064a\u0631 \u0627\u0644\u0635\u0648\u0631\u2026', p3: '\u062a\u062d\u0648\u064a\u0644 \u0627\u0644\u0623\u0631\u0642\u0627\u0645 \u0648\u062a\u0635\u063a\u064a\u0631 \u0627\u0644\u0635\u0648\u0631\u2026', p4: '\u0625\u0646\u0634\u0627\u0621 PDF \u0641\u064a \u0628\u0627\u0648\u0631\u0628\u0648\u064a\u0646\u062a\u2026', p5: '\u0627\u0644\u0631\u0648\u0627\u0628\u0637 \u0648\u0627\u0644\u062d\u0641\u0638\u2026',
  failed: '\u062a\u0639\u0630\u0651\u0631 \u0627\u0644\u062a\u0635\u062f\u064a\u0631:',
  warnMath: '\u062a\u0646\u0628\u064a\u0647: \u0635\u0648\u0631 UULA Math \u0641\u064a \u0647\u0630\u0647 \u0627\u0644\u0634\u0631\u0627\u0626\u062d \u0645\u0643\u062a\u0648\u0628\u0629 \u0628\u0623\u0631\u0642\u0627\u0645 \u0625\u0646\u062c\u0644\u064a\u0632\u064a\u0629 (\u0635\u0648\u0631 \u0644\u0627 \u062a\u062a\u063a\u064a\u0631):',
  covers: '\u0628\u0642\u064a\u062a \u0628\u0623\u0631\u0642\u0627\u0645 \u0625\u0646\u062c\u0644\u064a\u0632\u064a\u0629: \u0627\u0644\u0634\u0631\u064a\u062d\u0629',
  open: '\u0641\u062a\u062d', show: '\u0625\u0638\u0647\u0627\u0631 \u0641\u064a Finder', showWin: '\u0625\u0638\u0647\u0627\u0631 \u0641\u064a \u0627\u0644\u0645\u062c\u0644\u062f', ok: '\u062a\u0645', mb: '\u0645.\u0628', kb: '\u0643.\u0628'
};

// ======================= Mac part (JXA) =======================
function macApp() { var a = Application.currentApplication(); a.includeStandardAdditions = true; return a; }
function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
function readFile(p) {
  var s = $.NSString.stringWithContentsOfFileEncodingError(p, $.NSUTF8StringEncoding, null);
  return s.isNil() ? null : ObjC.unwrap(s);
}
function writeFile(p, t) { $(t).writeToFileAtomicallyEncodingError(p, true, $.NSUTF8StringEncoding, null); }
function fileSize(p) {
  var a = $.NSFileManager.defaultManager.attributesOfItemAtPathError(p, null);
  return a.isNil() ? 0 : ObjC.unwrap(a.objectForKey('NSFileSize')) || 0;
}
function sizeText(b) { return b > 1048576 ? (b / 1048576).toFixed(1) + ' ' + MSG.mb : Math.round(b / 1024) + ' ' + MSG.kb; }

function macPrepare(dir, ppi, prog, pid, enSlides) {
  var sh = macApp();
  var io = {
    read: function (p) { return readFile(dir + '/' + p); },
    write: function (p, t) { writeFile(dir + '/' + p, t); },
    list: function (d) {
      var a = $.NSFileManager.defaultManager.contentsOfDirectoryAtPathError(dir + '/' + d, null);
      return a.isNil() ? [] : ObjC.deepUnwrap(a).map(function (n) { return d + '/' + n; });
    }
  };
  var res = prepare(io, ppi, enSlides);
  if (prog) writeFile(prog, progressJson(pid, 3));
  // pictures: read their sizes (sips), make the too-large ones smaller (keep the original if the new file is not smaller)
  var files = Object.keys(res.need);
  var before = 0, after = 0, done = 0;
  if (files.length) {
    var info = sh.doShellScript('cd ' + q(dir) + ' && /usr/bin/sips -g pixelWidth -g pixelHeight ' + files.map(q).join(' ') + ' 2>/dev/null; true');
    var byPath = {}, cur = null;
    info.split(/\r?\n|\r/).forEach(function (ln) {
      if (/^\S/.test(ln)) { cur = ln.trim(); byPath[cur] = byPath[cur] || {}; return; }
      var w = ln.match(/pixelWidth:\s*(\d+)/), h = ln.match(/pixelHeight:\s*(\d+)/);
      if (cur && w) byPath[cur].w = +w[1]; if (cur && h) byPath[cur].h = +h[1];
    });
    var px = {};
    files.forEach(function (f) { for (var p in byPath) if (p === f || p.slice(-f.length - 1) === '/' + f) px[f] = byPath[p]; });
    var cmds = [];
    files.forEach(function (f) {
      var side = newMaxSide(px[f], res.need[f]);
      if (!side) return;
      cmds.push('f=' + q(f) + '; s=$(stat -f%z "$f"); cp "$f" "$f.bak" && /usr/bin/sips -Z ' + side + ' "$f" >/dev/null 2>&1; n=$(stat -f%z "$f"); ' +
        'if [ "$n" -ge "$s" ] || [ "$n" -eq 0 ]; then mv -f "$f.bak" "$f"; else rm -f "$f.bak"; echo "$s $n"; fi');
    });
    if (cmds.length) {
      var out = sh.doShellScript('cd ' + q(dir) + ' && ' + cmds.join('\n'));
      out.split(/\r?\n|\r/).forEach(function (ln) { var m = ln.match(/^(\d+) (\d+)$/); if (m) { before += +m[1]; after += +m[2]; done++; } });
    }
  }
  delete res.need;
  res.images = { done: done, before: before, after: after };
  return JSON.stringify(res);
}

// add the links to the PDF made by PowerPoint, save it next to the .pptx. Returns "path\nmessage"
function K(name, fb) { var v = $[name]; return typeof v === 'undefined' || v === null ? $(fb) : v; }
function macFinish(pdfIn, infoJson, pptx, outDir) {
  ObjC.import('PDFKit');
  var info = JSON.parse(infoJson);
  var doc = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(pdfIn));
  if (doc.isNil()) throw new Error('PDF?');
  var n = doc.pageCount;
  // pages \u2194 slides (PowerPoint may leave the hidden slides out)
  var map = [], k0 = 0;
  for (var i = 0; i < info.slides; i++) if (n === info.slides || info.hidden.indexOf(i) < 0) map[i] = k0++;
  var added = 0;
  info.links.forEach(function (l) {
    var pi = map[l.slide]; if (pi == null || pi >= n) return;
    var page = doc.pageAtIndex(pi), mb = page.boundsForBox(0);
    var W = mb.size.width, H = mb.size.height, X = mb.origin.x, Y = mb.origin.y;
    var r = $.NSMakeRect(X + l.x * W, Y + H - (l.y + l.h) * H, l.w * W, l.h * H);
    // skip if PowerPoint already put a link there
    var old = ObjC.unwrap(page.annotations) || [], dup = false;
    for (var k = 0; k < old.length; k++) {
      var b = old[k].bounds;
      if (Math.abs(b.origin.x - r.origin.x) < 3 && Math.abs(b.origin.y - r.origin.y) < 3 && String(ObjC.unwrap(old[k].type)) === 'Link') dup = true;
    }
    if (dup) return;
    var a = $.PDFAnnotation.alloc.initWithBoundsForTypeWithProperties(r, K('PDFAnnotationSubtypeLink', 'Link'), $());
    var bd = $.PDFBorder.alloc.init; bd.lineWidth = 0; a.border = bd;
    if (l.url) a.URL = $.NSURL.URLWithString(l.url);
    else {
      var to = l.page != null ? map[l.page] : (l.jump === 'next' ? pi + 1 : l.jump === 'previous' ? pi - 1 : l.jump === 'first' ? 0 : n - 1);
      if (to == null || to < 0 || to >= n) return;
      var tp = doc.pageAtIndex(to), tb = tp.boundsForBox(0);
      a.action = $.PDFActionGoTo.alloc.initWithDestination($.PDFDestination.alloc.initWithPageAtPoint(tp, $.NSMakePoint(0, tb.size.height)));
    }
    page.addAnnotation(a); added++;
  });
  // where: next to the .pptx, same name. An older PDF made by UULA PDF is replaced; any other PDF is kept (" - UULA.pdf")
  var base = (outDir ? outDir.replace(/\/$/, '') + '/' + pptx.replace(/^.*\//, '') : pptx).replace(/\.pptx?$/i, ''), dest = base + '.pdf', fm = $.NSFileManager.defaultManager;
  if (fm.fileExistsAtPath(dest)) {
    var od = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(dest)), mine = false;
    if (!od.isNil()) { var at = od.documentAttributes; mine = !at.isNil() && String(ObjC.unwrap(at.objectForKey(K('PDFDocumentCreatorAttribute', 'Creator')))) === 'UULA PDF'; }
    if (!mine) dest = base + ' - UULA.pdf';
  }
  var name = base.replace(/^.*\//, '');
  var attrs = $.NSMutableDictionary.alloc.init;
  var oa = doc.documentAttributes; if (!oa.isNil()) attrs.addEntriesFromDictionary(oa);
  attrs.setObjectForKey($('UULA PDF'), K('PDFDocumentCreatorAttribute', 'Creator'));
  attrs.setObjectForKey($(name), K('PDFDocumentTitleAttribute', 'Title'));
  doc.documentAttributes = attrs;
  var tmp = pdfIn.replace(/\.pdf$/, '-final.pdf');
  if (!doc.writeToURL($.NSURL.fileURLWithPath(tmp))) throw new Error('PDF write');
  macApp().doShellScript('/bin/mv -f ' + q(tmp) + ' ' + q(dest));
  var msg = MSG.done + '\n\n' + dest.replace(/^.*\//, '') + '\n' + sizeText(fileSize(dest));
  if (info.covers && info.covers.length) msg += '\n\n' + MSG.covers + ' ' + info.covers.join('\u060c ');
  if (info.warn && info.warn.length) msg += '\n\n' + MSG.warnMath + ' ' + info.warn.join('\u060c ');
  return dest + '\n' + msg;
}

// ======================= Windows part (cscript with the Chakra engine, run by uula-pdf.ps1) =======================
// cscript //nologo //E:{16d51579-a30b-4c8b-a276-0ff4dc41e755} core.js <command> <args\u2026> <out file>  \u2192 the result is written to <out file> (UTF-8)
function winRead(p) {
  var st = new ActiveXObject('ADODB.Stream'); st.Type = 2; st.Charset = 'utf-8'; st.Open();
  try { st.LoadFromFile(p); } catch (e) { st.Close(); return null; }
  var t = st.ReadText(); st.Close(); return t.charAt(0) === '\uFEFF' ? t.slice(1) : t;
}
function winWrite(p, t) {   // UTF-8 without BOM
  var st = new ActiveXObject('ADODB.Stream'); st.Type = 2; st.Charset = 'utf-8'; st.Open(); st.WriteText(t);
  st.Position = 0; st.Type = 1; st.Position = 3;
  var b = new ActiveXObject('ADODB.Stream'); b.Type = 1; b.Open(); st.CopyTo(b); b.SaveToFile(p, 2); b.Close(); st.Close();
}
function winMain() {
  var A = [], i; for (i = 0; i < WScript.Arguments.length; i++) A.push(WScript.Arguments(i));
  var out = A.pop(), c = A[0], r = '';
  if (c === 'msgs') r = JSON.stringify(MSG);
  else if (c === 'parse') { var pa = parseArg(A[1]); r = pa.file + '\n' + pa.ppi + '\n' + pa.id + '\n' + (pa.en || ''); }
  else if (c === 'prepare') {
    var dir = A[1], fso = new ActiveXObject('Scripting.FileSystemObject');
    var win = function (p) { return dir + '\\' + p.replace(/\//g, '\\'); };
    var io = {
      read: function (p) { return winRead(win(p)); },
      write: function (p, t) { winWrite(win(p), t); },
      list: function (d) {
        var o = []; if (!fso.FolderExists(win(d))) return o;
        for (var e = new Enumerator(fso.GetFolder(win(d)).Files); !e.atEnd(); e.moveNext()) o.push(d + '/' + e.item().Name);
        return o;
      }
    };
    // the PDF made from the copy carries this mark (so a later export may replace it)
    var core = io.read('docProps/core.xml');
    if (core) io.write('docProps/core.xml', /<cp:keywords\b/.test(core)
      ? core.replace(/<cp:keywords\/>|<cp:keywords>[^<]*<\/cp:keywords>/, '<cp:keywords>UULA PDF</cp:keywords>')
      : core.replace('</cp:coreProperties>', '<cp:keywords>UULA PDF</cp:keywords></cp:coreProperties>'));
    r = JSON.stringify(prepare(io, +A[2] || 200, A[3] || ''));
  }
  winWrite(out, r);
}

// ---------- the whole export on the Mac (UULA PDF.app only passes the link or file here; this file updates itself) ----------
var SRV_SH = '#!/bin/sh\n' +
  '# UULA PDF - progress server for the PDF tool (127.0.0.1:47615), only while serve.on exists\n' +
  'D="$HOME/Library/Application Support/UULA PDF"\n' +
  'while [ -f "$D/serve.on" ]; do\n' +
  '  B=$(cat "$D/progress.json" 2>/dev/null); [ -n "$B" ] || B=\'{}\'\n' +
  '  printf \'HTTP/1.1 200 OK\\r\\nContent-Type: application/json\\r\\nAccess-Control-Allow-Origin: *\\r\\nAccess-Control-Allow-Private-Network: true\\r\\nCache-Control: no-store\\r\\nContent-Length: %s\\r\\nConnection: close\\r\\n\\r\\n%s\' "${#B}" "$B" | /usr/bin/nc -l 127.0.0.1 47615 >/dev/null 2>&1 || sleep 0.3\n' +
  'done\n';
function asq(s) { return '"' + String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"') + '"'; }   // an AppleScript string
function macDialog(text, buttons, warn) {
  var app = macApp(); app.activate();
  var o = { buttons: buttons, defaultButton: buttons[buttons.length - 1], withTitle: 'UULA PDF' };
  if (warn) o.withIcon = 'caution';
  try { return app.displayDialog(text, o).buttonReturned; } catch (e) { return ''; }
}
// a small progress window of UULA PDF (the PowerPoint pane can't read the progress on the Mac)
function ProgWin() {
  var w = null, bar = null, lab = null;
  try {
    ObjC.import('Cocoa'); macIcon();
    $.NSApplication.sharedApplication.activateIgnoringOtherApps(true);
    w = $.NSPanel.alloc.initWithContentRectStyleMaskBackingDefer($.NSMakeRect(0, 0, 380, 96), 1, 2, false);   // titled, buffered
    w.title = 'UULA PDF'; w.level = 3; w.center;
    lab = $.NSTextField.alloc.initWithFrame($.NSMakeRect(20, 52, 340, 24));
    lab.bezeled = false; lab.drawsBackground = false; lab.editable = false; lab.selectable = false;
    lab.alignment = 2; lab.font = $.NSFont.systemFontOfSize(14);
    bar = $.NSProgressIndicator.alloc.initWithFrame($.NSMakeRect(20, 22, 340, 20));
    bar.indeterminate = false; bar.minValue = 0; bar.maxValue = 100;
    w.contentView.addSubview(lab); w.contentView.addSubview(bar);
    w.makeKeyAndOrderFront(null);
  } catch (e) { w = null; }
  var pump = function () { try { $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05)); } catch (e) {} };
  this.set = function (pct, text) { if (!w) return; try { bar.doubleValue = pct; lab.stringValue = text; w.display; pump(); } catch (e) {} };
  this.close = function () { if (!w) return; try { w.orderOut(null); w.close; pump(); } catch (e) {} w = null; };
}
// the options of the UULA PDF window (image quality), kept in prefs.json
function macPrefs(set) {
  var f = ObjC.unwrap($.NSHomeDirectory()) + '/Library/Application Support/UULA PDF/prefs.json', o = {};
  try { o = JSON.parse(readFile(f) || '{}'); } catch (e) {}
  if (set) { for (var k in set) o[k] = set[k]; try { macApp().doShellScript('mkdir -p ' + q(f.replace(/\/[^\/]*$/, ''))); writeFile(f, JSON.stringify(o)); } catch (e) {} }
  return o;
}
// ui (optional): the UULA PDF window \u2014 {set(pct, text), done(text, dest), error(text)}; without it, a progress window and dialogs
function macExport(arg, ui, en, outDir) {
  var app = macApp(), home = ObjC.unwrap($.NSHomeDirectory());
  var a = parseArg(arg), file = a.file;
  if (!a.ppiGiven) a.ppi = +macPrefs().ppi || 200;
  var fail = function (t) { if (ui) ui.error(t); else macDialog(t, [MSG.ok], true); };
  if (!file) { fail(MSG.notSaved); return ''; }
  if (/^https?:/i.test(file)) { fail(MSG.cloud); return ''; }
  if (!/\.pptx$/i.test(file)) { fail(MSG.notPptx + '\n' + file); return ''; }
  var sup = home + '/Library/Application Support/UULA PDF/', prog = sup + 'progress.json';
  var stamp = app.doShellScript('date +%Y%m%d%H%M%S'), nm = 'UULA-PDF-' + stamp;
  // the work folder: other apps' containers are closed to the helper, so it is ours; PowerPoint asks once for access to it (Grant Access)
  var w = sup + 'work/';   // always the same folder: PowerPoint keeps its one-time access to it
  var conv = w + nm + '.pptx', pdf = w + nm + '.pdf', stage = 'start';
  var pw = ui ? null : new ProgWin(), PCT = { 1: 5, 2: 18, 3: 35, 4: 55, 5: 92 };
  var setProg = function (st, x, y) {
    try { writeFile(prog, progressJson(a.id, st, x, y)); } catch (e) {}
    var on = st >= 1 && st <= 5, text = on ? st + '/5 \u00b7 ' + MSG['p' + st] : '';
    if (ui) { if (on) ui.set(PCT[st], text); } else if (on) pw.set(PCT[st], text); else pw.close();
  };
  var ownServer = false;   // the agent (always running) answers the tool; without it, a server only for this export
  var stopServer = function () { if (!ownServer) return; try { app.doShellScript('rm -f ' + q(sup + 'serve.on') + ' ; (sleep 6; pkill -f "UULA PDF/srv.sh"; pkill -f "nc -l 127.0.0.1 47615") >/dev/null 2>&1 &'); } catch (e) {} };
  var log = function (m) { try { app.doShellScript('echo "$(date +%T) ' + m.replace(/"/g, "'") + '" >> ' + q(sup + 'log.txt')); } catch (e) {} };
  try {
    app.doShellScript('mkdir -p ' + q(w) + ' && : > ' + q(sup + 'log.txt') + ' && cd ' + q(w) + ' && rm -rf x UULA-PDF-* && mkdir x');
    // the old always-on agent (Dec 2026 test) is not needed: PowerPoint can't reach it \u2014 remove it once
    try { app.doShellScript('P=~/Library/LaunchAgents/com.uula.pdf.agent.plist; if [ -f $P ]; then launchctl bootout gui/$(id -u)/com.uula.pdf.agent 2>/dev/null; rm -f $P; pkill -f "nc -l 127.0.0.1 47615"; fi; true'); } catch (ea) {}
    log('export ' + file);
    // the progress server for the PDF tool
    setProg(1);
    // 1) the open presentation is saved first (the export reads the file on disk)
    stage = 'save';
    var base = file.replace(/^.*\//, ''), folder = file.replace(/\/[^\/]*$/, '').replace(/^.*\//, '');
    app.runScript('if application "Microsoft PowerPoint" is running then\n' +
      ' tell application "Microsoft PowerPoint"\n' +
      '  repeat with i from 1 to (count of presentations)\n' +
      '   try\n' +
      '    set fn to (full name of presentation i) as text\n' +
      '    if fn ends with ' + asq(base) + ' and fn contains ' + asq(folder) + ' then save presentation i\n' +
      '   end try\n' +
      '  end repeat\n' +
      ' end tell\n' +
      'end if', { in: 'AppleScript' });
    // 2) a copy: Hindi digits, smaller pictures
    stage = 'unzip'; setProg(2); log(stage);
    app.doShellScript('/usr/bin/unzip -q -o ' + q(file) + ' -d ' + q(w + 'x'));
    stage = 'prepare'; log(stage);
    var info = macPrepare(w + 'x', a.ppi, prog, a.id, en != null ? en : (a.en != null ? a.en : (macPrefs().en || '')));
    stage = 'zip'; log(stage);
    app.doShellScript('cd ' + q(w + 'x') + ' && /usr/bin/zip -q -X ' + q(conv) + " '[Content_Types].xml' && /usr/bin/zip -q -X -r " + q(conv) + " . -x '[Content_Types].xml'");
    // 3) PowerPoint makes the PDF from the copy
    stage = 'open'; setProg(4); log(stage);
    app.runScript('with timeout of 600 seconds\n tell application "Microsoft PowerPoint" to open (POSIX file ' + asq(conv) + ')\nend timeout', { in: 'AppleScript' });
    var found = false;
    for (var i = 0; i < 240 && !found; i++) {
      found = app.runScript('tell application "Microsoft PowerPoint"\n repeat with i from 1 to (count of presentations)\n  if (name of presentation i) as text is ' + asq(nm + '.pptx') + ' then return true\n end repeat\n return false\nend tell', { in: 'AppleScript' });
      if (!found) delay(0.5);
    }
    if (!found) throw new Error('PowerPoint did not open the copy');
    stage = 'pdf'; log(stage);
    var saveErr = '';
    try {
      app.runScript('with timeout of 900 seconds\n tell application "Microsoft PowerPoint" to save presentation ' + asq(nm + '.pptx') + ' in (POSIX file ' + asq(pdf) + ') as save as PDF\nend timeout', { in: 'AppleScript' });
    } catch (e1) {
      saveErr = e1.message; log('save1 ' + saveErr);
      app.runScript('set f to (POSIX file ' + asq(pdf) + ') as text\nwith timeout of 900 seconds\n tell application "Microsoft PowerPoint" to save presentation ' + asq(nm + '.pptx') + ' in f as save as PDF\nend timeout', { in: 'AppleScript' });
    }
    // the file is complete when its size stops changing
    var last = -1;
    for (i = 0; i < 600; i++) { var sz = fileSize(pdf); if (sz > 0 && sz === last) break; last = sz; delay(0.5); }
    try { app.runScript('tell application "Microsoft PowerPoint" to close presentation ' + asq(nm + '.pptx') + ' saving no', { in: 'AppleScript' }); } catch (e2) {}
    if (!(fileSize(pdf) > 0)) throw new Error('PowerPoint did not make the PDF');
    // 4) the links, then the PDF goes next to the .pptx
    stage = 'links'; setProg(5); log(stage);
    var r = macFinish(pdf, info, file, outDir || '').split('\n'), dest = r.shift();
    app.doShellScript('cd ' + q(w) + ' && rm -rf x UULA-PDF-*');
    setProg(6, String(fileSize(dest)), dest.replace(/^.*\//, '')); stopServer(); log('done ' + dest);
    if (ui) ui.done(r.join('\n'), dest);
    else {
      var b = macDialog(r.join('\n'), [MSG.show, MSG.open, MSG.ok]);
      if (b === MSG.open) app.doShellScript('open ' + q(dest));
      if (b === MSG.show) app.doShellScript('open -R ' + q(dest));
    }
  } catch (e) {
    var m = '[' + stage + '] ' + (e.message || e);
    log('error ' + m);
    try { app.runScript('tell application "Microsoft PowerPoint" to close presentation ' + asq(nm + '.pptx') + ' saving no', { in: 'AppleScript' }); } catch (e3) {}
    try { app.doShellScript('cd ' + q(w) + ' && rm -rf x UULA-PDF-*'); } catch (e4) {}
    setProg(-1, m); stopServer();
    fail(MSG.failed + '\n' + m);
  }
  return '';
}

// ---------- the app's icon while it runs (Dock): downloaded once per version (the file icon is set by the installer) ----------
var ICON_VER = '2';
function macIcon() {
  try {
    ObjC.import('Cocoa');
    var app = macApp(), sup = ObjC.unwrap($.NSHomeDirectory()) + '/Library/Application Support/UULA PDF/', ico = sup + 'icon-' + ICON_VER + '.png';
    if (!$.NSFileManager.defaultManager.fileExistsAtPath(ico))
      app.doShellScript('mkdir -p ' + q(sup) + ' && /usr/bin/curl -fsSL --max-time 8 https://zaheralkablawi.github.io/uula-toolkit/pdf/helper/icon.png -o ' + q(ico + '.new') + ' && mv -f ' + q(ico + '.new') + ' ' + q(ico) + '; true');
    var img = $.NSImage.alloc.initWithContentsOfFile(ico);
    if (img.isNil()) return;
    $.NSApplication.sharedApplication.applicationIconImage = img;
  } catch (e) {}
}

// ---------- the UULA PDF window (opened when the app is opened by itself): drop a .pptx, choose the quality, see the progress ----------
function macWindow(files) {
  ObjC.import('Cocoa');
  var NSApp = $.NSApplication.sharedApplication;
  NSApp.setActivationPolicy(0);
  macIcon();
  var st = { add: [], open: true, convert: false, rowAct: -1, out: '', outSet: false };   // out: not saved, so the next session is back to next-to-the-.pptx
  var ppiList = [300, 200, 150], prefs = macPrefs(), pref = +prefs.ppi || 200, enMap = prefs.enMap || {};
  var rows = [];   // {file, en, state: ''|'run'|'ok'|'err', dest, msg, field, btn, mark}
  // the classes (registered once per run)
  try {
    ObjC.registerSubclass({ name: 'UPDropView', superclass: 'NSView', methods: {
      'draggingEntered:': { types: ['unsigned long', ['id']], implementation: function (s) { return 1; } },
      'draggingUpdated:': { types: ['unsigned long', ['id']], implementation: function (s) { return 1; } },
      'prepareForDragOperation:': { types: ['bool', ['id']], implementation: function (s) { return true; } },
      'performDragOperation:': { types: ['bool', ['id']], implementation: function (s) {
        try { (ObjC.deepUnwrap(s.draggingPasteboard.propertyListForType('NSFilenamesPboardType')) || []).forEach(function (n) { st.add.push(n); }); } catch (e) {}
        return true;
      } } } });
  } catch (e) {}
  try { ObjC.registerSubclass({ name: 'UPFlip', superclass: 'NSView', methods: { 'isFlipped': { types: ['bool', []], implementation: function () { return true; } } } }); } catch (e) {}
  try {
    ObjC.registerSubclass({ name: 'UPCtl', superclass: 'NSObject', methods: {
      'choose:': { types: ['void', ['id']], implementation: function (x) {
        var p = $.NSOpenPanel.openPanel; p.allowedFileTypes = $(['pptx']); p.allowsMultipleSelection = true;
        if (p.runModal == 1) ObjC.unwrap(p.URLs).forEach(function (u) { st.add.push(ObjC.unwrap(u.path)); });
      } },
      'convert:': { types: ['void', ['id']], implementation: function (x) { st.convert = true; } },
      'outChange:': { types: ['void', ['id']], implementation: function (x) {
        var p = $.NSOpenPanel.openPanel; p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true; p.allowsMultipleSelection = false;
        if (p.runModal == 1) st.out = ObjC.unwrap(p.URL.path); st.outSet = true;
      } },
      'outReset:': { types: ['void', ['id']], implementation: function (x) { st.out = ''; st.outSet = true; } },
      'rowBtn:': { types: ['void', ['id']], implementation: function (x) { st.rowAct = x.tag; } },
      'windowWillClose:': { types: ['void', ['id']], implementation: function (n) { st.open = false; } } } });
  } catch (e) {}
  var ctl = $.UPCtl.alloc.init;
  var blue = $.NSColor.colorWithSRGBRedGreenBlueAlpha(0x1f / 255, 0x71 / 255, 0xde / 255, 1), grey = $.NSColor.secondaryLabelColor;
  var W = 520, H = 580;
  var win = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer($.NSMakeRect(0, 0, W, H), 1 | 2 | 4, 2, false);
  win.title = 'UULA PDF'; win.releasedWhenClosed = false; win.delegate = ctl; win.center;
  var cv = win.contentView;
  var label = function (x, y, w, h, text, size, bold, color, parent, align) {
    var t = $.NSTextField.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
    t.bezeled = false; t.drawsBackground = false; t.editable = false; t.selectable = false; t.alignment = align == null ? 1 : align;   // 1 centre, 2 right
    t.font = bold ? $.NSFont.boldSystemFontOfSize(size) : $.NSFont.systemFontOfSize(size);
    if (color) t.textColor = color;
    t.stringValue = text; (parent || cv).addSubview(t); return t;
  };
  // the drop area
  var box = $.NSBox.alloc.initWithFrame($.NSMakeRect(20, H - 130, W - 40, 112));
  box.boxType = 4; box.borderColor = blue; box.borderWidth = 2; box.cornerRadius = 14;
  box.fillColor = $.NSColor.colorWithSRGBRedGreenBlueAlpha(0.906, 0.937, 0.988, 1); box.titlePosition = 0;
  cv.addSubview(box);
  label(30, H - 62, W - 60, 34, '\u2b07', 24, false, blue);
  label(30, H - 86, W - 60, 24, MSG.wDrop, 16, true);
  var choose = $.NSButton.buttonWithTitleTargetAction(MSG.wChoose, ctl, 'choose:');
  choose.frame = $.NSMakeRect(W / 2 - 70, H - 124, 140, 30); cv.addSubview(choose);
  var drop = $.UPDropView.alloc.initWithFrame($.NSMakeRect(20, H - 92, W - 40, 74));
  drop.registerForDraggedTypes($(['NSFilenamesPboardType', 'public.file-url'])); cv.addSubview(drop);
  // the files: [\u2715/\u0641\u062a\u062d] [English slides] [name] [mark]   (right to left)
  var LT = H - 160;
  label(W - 300, LT, 250, 18, MSG.wFile, 12, true, null, null, 2);
  label(64, LT, 170, 18, MSG.wEnCol, 12, true);
  var sv = $.NSScrollView.alloc.initWithFrame($.NSMakeRect(20, 210, W - 40, LT - 216));
  sv.hasVerticalScroller = true; sv.borderType = 2; sv.drawsBackground = true;
  var doc = $.UPFlip.alloc.initWithFrame($.NSMakeRect(0, 0, W - 44, 10));
  sv.documentView = doc; cv.addSubview(sv);
  var empty = label(30, 210 + (LT - 216) / 2 - 20, W - 60, 40, MSG.wEmpty, 12, false, grey);
  empty.lineBreakMode = 0; empty.maximumNumberOfLines = 2;
  var RH = 36, DW = W - 44 - 16;
  var sync = function () { rows.forEach(function (r) { if (r.field) r.en = ObjC.unwrap(r.field.stringValue) || ''; }); };
  var markOf = function (r) { return r.state === 'ok' ? '\u2713' : r.state === 'err' ? '\u2717' : r.state === 'run' ? '\u23f3' : '\u2022'; };
  var render = function () {
    sync();
    ObjC.unwrap(doc.subviews).slice().forEach(function (v) { v.removeFromSuperview; });
    doc.frame = $.NSMakeRect(0, 0, DW, Math.max(10, rows.length * RH + 6));
    rows.forEach(function (r, i) {
      var y = 4 + i * RH;
      r.mark = label(DW - 26, y + 7, 22, 20, markOf(r), 14, true, r.state === 'ok' ? $.NSColor.systemGreenColor : r.state === 'err' ? $.NSColor.systemRedColor : grey, doc);
      var nm = label(250, y + 8, DW - 280, 18, r.file.replace(/^.*\//, ''), 13, false, null, doc, 2);
      nm.lineBreakMode = 5; nm.toolTip = r.msg || r.file;   // truncate in the middle
      var f = $.NSTextField.alloc.initWithFrame($.NSMakeRect(80, y + 5, 160, 24));
      f.placeholderString = MSG.wEnPh; f.stringValue = r.en || ''; f.alignment = 1; f.enabled = r.state !== 'run' && !st.busy;
      doc.addSubview(f); r.field = f;
      var b = $.NSButton.buttonWithTitleTargetAction(r.state === 'ok' ? MSG.open : MSG.wRemove, ctl, 'rowBtn:');
      b.frame = $.NSMakeRect(4, y + 3, 70, 28); b.tag = i; b.enabled = !(st.busy && r.state !== 'ok'); doc.addSubview(b); r.btn = b;
    });
    empty.hidden = rows.length > 0;
    conv.enabled = !st.busy && rows.some(function (r) { return r.state !== 'ok'; });
  };
  // where the PDFs go: next to each .pptx (the default, every time the app opens) or a folder chosen for this session
  label(W - 140, 174, 120, 20, MSG.wOut, 12, true, null, null, 2);
  var outLab = label(176, 174, W - 320, 20, MSG.wOutSame, 12, false, grey, null, 2); outLab.lineBreakMode = 5;
  var outCh = $.NSButton.buttonWithTitleTargetAction(MSG.wOutChange, ctl, 'outChange:'); outCh.frame = $.NSMakeRect(90, 168, 84, 30); cv.addSubview(outCh);
  var outRe = $.NSButton.buttonWithTitleTargetAction(MSG.wOutReset, ctl, 'outReset:'); outRe.frame = $.NSMakeRect(16, 168, 74, 30); outRe.hidden = true; cv.addSubview(outRe);
  var showOut = function () { outLab.stringValue = st.out ? st.out.replace(/^\/Users\/[^\/]+/, '~') : MSG.wOutSame; outLab.toolTip = st.out || ''; outLab.textColor = st.out ? $.NSColor.labelColor : grey; outRe.hidden = !st.out; };
  // the quality, the convert button, the progress
  label(W - 140, 132, 120, 20, MSG.wQuality, 12, true, null, null, 2);
  var seg = $.NSSegmentedControl.segmentedControlWithLabelsTrackingModeTargetAction($([MSG.qH + ' 300', MSG.qM + ' 200', MSG.qS + ' 150']), 0, $(), $());
  seg.frame = $.NSMakeRect(20, 130, W - 170, 26);
  seg.selectedSegment = Math.max(0, ppiList.indexOf(pref)); cv.addSubview(seg);
  var conv = $.NSButton.buttonWithTitleTargetAction(MSG.wConvert, ctl, 'convert:');
  conv.frame = $.NSMakeRect(W / 2 - 90, 82, 180, 36); conv.keyEquivalent = '\r'; conv.font = $.NSFont.boldSystemFontOfSize(14);
  try { conv.bezelColor = blue; } catch (e) {}
  cv.addSubview(conv);
  var bar = $.NSProgressIndicator.alloc.initWithFrame($.NSMakeRect(20, 62, W - 40, 14));
  bar.indeterminate = false; bar.minValue = 0; bar.maxValue = 100; bar.hidden = true; cv.addSubview(bar);
  var stat = label(20, 14, W - 40, 42, MSG.wHint, 12, false, grey);
  stat.lineBreakMode = 0; stat.maximumNumberOfLines = 2;
  win.makeKeyAndOrderFront(null); NSApp.activateIgnoringOtherApps(true);

  var pump = function () {
    var until = $.NSDate.dateWithTimeIntervalSinceNow(0.03);
    for (;;) {
      var ev = NSApp.nextEventMatchingMaskUntilDateInModeDequeue(4294967295, until, $.NSDefaultRunLoopMode, true);
      if (!ev || ev.isNil()) break;
      NSApp.sendEvent(ev);
    }
    win.display;
  };
  var addFiles = function (list) {
    var n = 0;
    (list || []).forEach(function (f) {
      f = String(f || '').replace(/\/$/, '');
      if (!/\.pptx$/i.test(f) || rows.some(function (r) { return r.file === f; })) return;
      rows.push({ file: f, en: enMap[f] || '', state: '' }); n++;
    });
    if (n) render();
  };
  var setRow = function (r) { if (r.mark) { r.mark.stringValue = markOf(r); r.mark.textColor = r.state === 'ok' ? $.NSColor.systemGreenColor : r.state === 'err' ? $.NSColor.systemRedColor : r.state === 'run' ? blue : grey; } };
  addFiles(files); render();
  while (st.open && win.isVisible) {
    pump();
    if (st.add.length) { var ad = st.add; st.add = []; addFiles(ad); }
    if (st.outSet) { st.outSet = false; showOut(); }
    if (st.rowAct >= 0) {
      var ri = st.rowAct, rr = rows[ri]; st.rowAct = -1;
      if (rr && rr.state === 'ok' && rr.dest) macApp().doShellScript('open ' + q(rr.dest));
      else if (rr && !st.busy) { sync(); rows.splice(ri, 1); render(); }
    }
    if (st.convert) {
      st.convert = false; sync();
      var ppi = ppiList[seg.selectedSegment] || 200;
      rows.forEach(function (r) { enMap[r.file] = r.en; });
      macPrefs({ ppi: ppi, enMap: enMap });
      st.busy = true; outCh.enabled = false; outRe.enabled = false; render(); bar.hidden = false; bar.doubleValue = 0;
      var todo = rows.filter(function (r) { return r.state !== 'ok'; }), n = todo.length, okN = 0, bad = [], extras = [], last = '';
      todo.forEach(function (r) { r.state = ''; r.msg = ''; setRow(r); });
      for (var k = 0; k < todo.length && st.open; k++) {
        var r = todo[k], nm = r.file.replace(/^.*\//, '');
        r.state = 'run'; setRow(r); if (r.field) r.field.enabled = false;
        var head = (n > 1 ? MSG.wNext + ' ' + (k + 1) + '/' + n + ' \u00b7 ' : '') + nm + '\n';
        var ui = {
          set: function (pct, text) { bar.doubleValue = (k + pct / 100) / n * 100; stat.textColor = $.NSColor.labelColor; stat.stringValue = head + text; pump(); },
          done: function (text, dest) { r.state = 'ok'; r.dest = dest; r.msg = text.split('\n\n').slice(0, 2).join('\n'); var ex = text.split('\n\n').slice(2).join('\n'); if (ex) extras.push(nm + ':\n' + ex); },
          error: function (text) { r.state = 'err'; r.msg = text; }
        };
        try { macExport('uulapdf://export?file=' + encodeURIComponent(r.file) + '&ppi=' + ppi, ui, r.en, st.out); } catch (e) { r.state = 'err'; r.msg = MSG.failed + ' ' + e.message; }
        if (r.state === 'ok') { okN++; last = r.dest; } else { if (r.state !== 'err') { r.state = 'err'; } bad.push(nm); }
        setRow(r); pump();
      }
      st.busy = false; outCh.enabled = true; outRe.enabled = true; bar.hidden = true; render();
      stat.textColor = bad.length ? $.NSColor.systemRedColor : $.NSColor.systemGreenColor;
      stat.stringValue = MSG.wDoneN.replace('%1', okN).replace('%2', n) + (bad.length ? '\n' + MSG.wFailN.replace('%1', bad.join('\u060c ')) : '');
      if (bad.length === 1 && n === 1) { var er = todo[0].msg || ''; stat.stringValue = er.split('\n').slice(0, 2).join('  '); }
      if (okN === 1 && n === 1 && last) stat.stringValue = MSG.done + '\n' + (todo[0].msg || '').split('\n').slice(1).join('  \u00b7  ');
      pump();
      if (extras.length) macDialog(extras.join('\n\n'), [MSG.ok], true);
    }
  }
  return '';
}

// entry: run script \u2026 with parameters {command, \u2026}
function run(argv) {
  var c = argv[0];
  if (c === 'version') return CORE_VERSION;
  if (c === 'msg') return MSG[argv[1]] || '';
  if (c === 'ready') return macWindow([]);
  if (c === 'add') return macWindow(String(argv[1] || '').split('\n'));   // files dropped on the app's icon: listed, converted with the button
  if (c === 'export') return /^uulapdf:/i.test(argv[1] || '') ? macExport(argv[1]) : macWindow([argv[1]]);
  if (c === 'parse') { var p = parseArg(argv[1]); return p.file + '\n' + p.ppi + '\n' + p.id + '\n' + (p.en || ''); }
  if (c === 'progress') { writeFile(argv[1], progressJson(argv[2], +argv[3], argv[4], argv[5])); return ''; }
  if (c === 'prepare') return macPrepare(argv[1], +argv[2] || 200, argv[3], argv[4]);
  if (c === 'finish') return macFinish(argv[1], argv[2], argv[3]);
  return '';
}

if (typeof WScript !== 'undefined' && typeof module === 'undefined') winMain();
if (typeof module !== 'undefined') module.exports = { convertText: convertText, shapeRanges: shapeRanges, relsMap: relsMap, slideInfo: slideInfo,
  convertSlide: convertSlide, slideLinks: slideLinks, imageNeeds: imageNeeds, prepare: prepare, newMaxSide: newMaxSide, parseArg: parseArg, progressJson: progressJson, run: run };
