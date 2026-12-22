// UULA Toolkit — thin bar added on top of every tool: back to the tools list
var TK_MENU_LEFT = 10;
// when a tool centers its content in a wide pane, the ☰ button and its menu follow the content's left edge
function tkMenuLeft() {
  var mb = document.getElementById('menuBtn'), w = mb && (mb.closest('.appmenu') || mb), row = w && w.parentElement;
  if (!row) return TK_MENU_LEFT;
  var r = row.getBoundingClientRect(), x = r.left + (parseFloat(getComputedStyle(row).paddingLeft) || 0);
  return x > 30 ? Math.round(x) : TK_MENU_LEFT;
}
(function () {
  function add() {
    if (document.getElementById('tkBar')) return;
    // the tool's own language too (Design keeps its own switch and sets <html lang>; Design test 2026-12-22:
    // «كل الأدوات» stayed Arabic in the English Design)
    var isEn = function () {
      var t = false; try { t = localStorage.getItem('tk-lang') === 'en'; } catch (e) {}
      return t || /^en/i.test(document.documentElement.getAttribute('lang') || '');
    };
    var en = isEn();
    var label = en ? 'All tools' : 'كل الأدوات';
    var css = document.createElement('style');
    css.textContent =
      '#tkBar{position:sticky;top:0;z-index:1000;display:flex;align-items:center;gap:8px;height:30px;padding:0 10px;' +
      'background:#fff;border-bottom:1px solid #d9dfe7;direction:rtl;font:12px "UULA Sans",-apple-system,"Segoe UI",Tahoma,sans-serif}' +
      '#tkBar button{display:inline-flex;align-items:center;gap:5px;height:24px;padding:0 8px;border:1px solid #d9dfe7;border-radius:7px;' +
      'background:#fff;color:#1f71de;font:inherit;font-size:12px;font-weight:600;cursor:pointer}' +
      '#tkBar button:hover{border-color:#1f71de;background:#e7effc}' +
      '#tkBar span{margin-inline-start:auto;color:#9aa3b0;font-size:12px;direction:ltr}';
    document.head.appendChild(css);
    var b = document.createElement('div');
    b.id = 'tkBar';
    b.innerHTML =
      '<button type="button" title="' + label + '"><svg width="14" height="14" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' +
      '<path d="M8 4l6 6-6 6"/></svg>' + label + '</button><span>UULA Toolkit</span>';
    b.querySelector('button').addEventListener('click', function () {
      location.href = '../../index.html?v=' + Date.now();
    });
    document.body.insertBefore(b, document.body.firstChild);
    try {
      new MutationObserver(function () {
        var l = isEn() ? 'All tools' : 'كل الأدوات', bt = b.querySelector('button');
        if (bt.lastChild && bt.lastChild.nodeType === 3 && bt.lastChild.textContent !== l) { bt.lastChild.textContent = l; bt.title = l; }
      }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });
    } catch (e) {}
    menuIcons(); pinGraphMenu(); menuBtnLeft();
  }
  function menuIcons() {
    var css2 = document.createElement('style'); css2.textContent = TK_MENU_CSS; document.head.appendChild(css2);
    var m = document.getElementById('appMenu'); if (!m) return;
    var q = function (s) { return m.querySelector(s); };
    var lb = document.getElementById('langBtn');
    // a tool with a language button but no language item in its menu (Restyle): add the item, so the button can go
    if (lb && !q('#langItem')) {
      var li = document.createElement('button'); li.type = 'button'; li.id = 'langItem';
      var label = function () { li.textContent = document.documentElement.lang === 'en' ? 'العربية' : 'English'; };
      label();
      li.addEventListener('click', function (e) {
        e.stopPropagation(); m.hidden = true;
        var mb = document.getElementById('menuBtn'); if (mb) mb.setAttribute('aria-expanded', 'false');
        lb.click(); label();
      });
      m.insertBefore(li, q('#aboutBtn'));
    }
    if (lb && q('#langItem')) lb.style.display = 'none';
    // keep the menu inside the pane in both languages (in English some tools open it towards the outside)
    // every tool's menu opens at the same place: the left edge of the pane, in Arabic and English
    var fit = function () {
      if (m.hidden) return;
      var d = document.documentElement.lang === 'en' ? 'ltr' : 'rtl'; if (m.dir !== d) m.dir = d;
      var mb = document.getElementById('menuBtn'), top = mb ? mb.getBoundingClientRect().bottom + 4 : 40;
      m.style.setProperty('position', 'fixed', 'important'); m.style.setProperty('left', tkMenuLeft() + 'px', 'important');
      m.style.setProperty('right', 'auto', 'important'); m.style.setProperty('top', top + 'px', 'important');
    };
    new MutationObserver(fit).observe(m, { attributes: true, attributeFilter: ['hidden', 'dir'] });
    tkIcon(q('#chkUpd'), 'upd'); tkIcon(q('#langItem'), 'lang'); tkIcon(q('#aboutBtn'), 'about'); tkIcon(q('#goMenu'), 'restyle');
    ['new', 'help', 'keys', 'news', 'about', 'edit', 'pic'].forEach(function (a) { tkIcon(q('[data-act="' + a + '"]'), a); });
  }
  // the ☰ button sits at the far left of the tool's top bar, in Arabic and English
  function menuBtnLeft() {
    var mb = document.getElementById('menuBtn'); if (!mb) return;
    var w = mb.closest('.appmenu') || mb, row = w.parentElement; if (!row) return;
    var cs = getComputedStyle(row); if (cs.display.indexOf('flex') < 0) return;
    var ltr = cs.direction === 'ltr', k = ltr ? -1 : 1;
    var sp = document.createElement('span'); sp.style.cssText = 'flex:1 1 0;min-width:0;order:' + (97 * k); row.appendChild(sp);
    var upd = document.getElementById('updBtn'); if (upd && upd.parentElement === row) { upd.style.order = 98 * k; upd.style.marginInlineStart = '0'; upd.style.marginInlineEnd = '0'; }
    w.style.order = 99 * k; w.style.marginInlineStart = ltr ? '0' : '4px'; w.style.marginInlineEnd = ltr ? '4px' : '0';
    // the same distance from the edge in every tool (TK_MENU_LEFT), whatever the tool's own padding
    w.style.position = 'relative';
    var line = function () { w.style.left = '0px'; var x = mb.getBoundingClientRect().left; w.style.left = (tkMenuLeft() - x) + 'px'; };
    line(); addEventListener('resize', line);
    new MutationObserver(line).observe(document.documentElement, { attributes: true, attributeFilter: ['lang', 'dir'] });
  }
  // UULA Graph opens its menus from the top bar (#mnu): keep them at the same left edge too
  function pinGraphMenu() {
    var g = document.getElementById('mnu'); if (!g) return;
    new MutationObserver(function () { if (g.hidden) return;
      if (g.style.left !== TK_MENU_LEFT + 'px') { g.style.left = TK_MENU_LEFT + 'px'; g.style.right = 'auto'; } })
      .observe(g, { attributes: true, attributeFilter: ['hidden', 'style'] });
  }
  if (document.body) add(); else document.addEventListener('DOMContentLoaded', add);
})();
