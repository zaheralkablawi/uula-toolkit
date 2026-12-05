// node test of the prepare step on an unzipped .pptx: node test-node.js <dir> [ppi]
// writes the changed XML in place, prints a report and need.json (for the picture step of the test)
var fs = require('fs'), path = require('path'), C = require('./core.js');
var dir = process.argv[2], ppi = +process.argv[3] || 200;
var io = {
  read: function (p) { try { return fs.readFileSync(path.join(dir, p), 'utf8'); } catch (e) { return null; } },
  write: function (p, t) { fs.writeFileSync(path.join(dir, p), t); },
  list: function (d) { try { return fs.readdirSync(path.join(dir, d)).map(function (n) { return d + '/' + n; }); } catch (e) { return []; } }
};
var t = Date.now(), r = C.prepare(io, ppi, process.argv[4] || '');
fs.writeFileSync('need.json', JSON.stringify(r.need));
console.log('ms', Date.now() - t, 'slides', r.slides, 'changed text nodes', r.changed, 'covers', r.covers, 'hidden', r.hidden, 'warn', r.warn);
console.log('links', r.links.length); r.links.slice(0, 4).forEach(function (l) { console.log(JSON.stringify(l)); });
console.log('images needing info', Object.keys(r.need).length);
// unit checks
var ok = function (a, b) { if (a !== b) { console.log('FAIL', JSON.stringify(a), '!=', JSON.stringify(b)); process.exitCode = 1; } };
ok(C.convertText('ب ج = 6 سم، 3.14 و 20% UULA.COM fx-991 &#160;12', false), 'ب ج = ٦ سم، ٣.١٤ و ٢٠٪ UULA.COM fx-991 &#160;١٢');
ok(C.convertText('2x', true), '٢x');
ok(C.parseArg('uulapdf://export?file=%2FUsers%2Fmac%2FDesktop%2Fa%20b.pptx&ppi=150&t=1').file, '/Users/mac/Desktop/a b.pptx');
ok(C.parseArg('uulapdf://export?file=file%3A%2F%2F%2FUsers%2Fx%2Fa%2520b.pptx').file, '/Users/x/a b.pptx');
ok(C.newMaxSide({ w: 2749, h: 1188 }, { w: 960, h: 410 }), 960);
ok(C.newMaxSide({ w: 900, h: 400 }, { w: 800, h: 300 }), null);
console.log('unit checks done');
