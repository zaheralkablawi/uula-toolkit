// UULA Toolkit — "reinstall" notice: the install file (ribbon buttons) is newer than the one on this device.
// The install file opens taskpane.html?…&mv=<its VERSION>; taskpane.html keeps it for this pane (sessionStorage tk-mv,
// "0" for install files older than 1.8.0.0 that send no mv). version.json (written by build.py) holds the newest VERSION
// and notify_after: the notice waits a few days after a new VERSION, because the automatic update (from 1.7.0.0) usually
// brings the new install file by itself. Changes to the tools' pages update by themselves and need no notice.
(function () {
  var VJ = 'https://zaheralkablawi.github.io/uula-toolkit/version.json';
  var mv = null;
  try { mv = sessionStorage.getItem('tk-mv'); if (sessionStorage.getItem('tk-upd-x')) return; } catch (e) {}
  if (mv === null) return;            // not opened from the ribbon (e.g. in a browser): nothing to compare
  var older = function (a, b) {
    a = String(a).split('.'); b = String(b).split('.');
    for (var i = 0; i < 4; i++) { var x = +a[i] || 0, y = +b[i] || 0; if (x !== y) return x < y; }
    return false;
  };
  fetch(VJ + '?t=' + Date.now(), { cache: 'no-store' }).then(function (r) { return r.json(); }).then(function (v) {
    if (!v || !v.version || !older(mv, v.version)) return;
    if (v.notify_after && Date.now() < Date.parse(v.notify_after)) return;
    var en = false; try { en = localStorage.getItem('tk-lang') === 'en'; } catch (e) {}
    var plat = ''; try { plat = Office.context.platform || ''; } catch (e) {}
    var mac = plat === 'Mac' || (!plat && /Mac/i.test(navigator.platform || navigator.userAgent));
    var url = mac ? v.mac : v.windows;
    var css = document.createElement('style');
    css.textContent =
      '#tkUpd{position:relative;z-index:1001;display:flex;align-items:center;gap:8px;padding:6px 10px;background:#fff4e5;border-bottom:1px solid #f3d19c;color:#7a4a00;' +
      'direction:' + (en ? 'ltr' : 'rtl') + ';font:12.5px "UULA Sans",-apple-system,"Segoe UI",Tahoma,sans-serif}' +
      '#tkUpd i{width:8px;height:8px;border-radius:50%;background:#e5484d;flex:none}' +
      '#tkUpd span{flex:1}' +
      '#tkUpd button{display:inline-flex;align-items:center;gap:5px;height:24px;padding:0 9px;border:0;border-radius:7px;background:#1f71de;color:#fff;' +
      'font:inherit;font-size:12px;font-weight:600;cursor:pointer}' +
      '#tkUpd button.x{background:none;color:#9a7a4a;padding:0 4px;font-size:15px}';
    document.head.appendChild(css);
    var b = document.createElement('div');
    b.id = 'tkUpd';
    b.innerHTML = '<i></i><span>' + (en ? 'A tool update is available: install it again' : 'يوجد تحديث للأداة، نصّبها من جديد') + '</span>' +
      '<button type="button" class="dl" title="' + (en ? '⬇ Download the install file' : '⬇ تنزيل ملف التنصيب') + '">' +
      '<svg width="13" height="13" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">' +
      '<path d="M10 3v10M5.5 8.5L10 13l4.5-4.5M4 16.5h12"/></svg>' + (en ? 'Download' : 'تنزيل') + '</button>' +
      '<button type="button" class="x" title="' + (en ? '✕ Hide until next time' : '✕ إخفاء حتى المرة القادمة') + '">✕</button>';
    b.querySelector('.dl').addEventListener('click', function () {
      try { Office.context.ui.openBrowserWindow(url); } catch (e) { window.open(url, '_blank'); }
    });
    b.querySelector('.x').addEventListener('click', function () {
      try { sessionStorage.setItem('tk-upd-x', '1'); } catch (e) {}
      b.remove();
    });
    var bar = document.getElementById('tkBar');
    if (bar && bar.parentNode) bar.parentNode.insertBefore(b, bar.nextSibling);
    else document.body.insertBefore(b, document.body.firstChild);
  }).catch(function () {});
})();
