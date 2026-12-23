// Staged's web-page player (HT1). It draws a reel baked by the app: shapes stored once, and per scene time ranges of
// where each shape is (keyframes, interpolated in a straight line), which shapes are drawn in which order, the camera
// and the words. Speed is only the clock's rate. No libraries and no network: everything it needs is in this page.
(function () {
  'use strict';
  // the reel's data is gzip in base64: unpacked by the browser itself (DecompressionStream), with no library
  function cannot() {
    document.getElementById('needs').hidden = false;
    document.getElementById('frame').hidden = true;
    document.getElementById('bar').hidden = true;
  }
  if (typeof DecompressionStream === 'undefined' || typeof Response === 'undefined' || typeof Blob === 'undefined' || !Blob.prototype.stream) {
    cannot();
    window.StagedPlayerReady = Promise.reject(new Error('DecompressionStream is missing'));
    return;
  }
  var b64 = atob(document.getElementById('reel-data').textContent.trim());
  var bytes = new Uint8Array(b64.length);
  for (var bi = 0; bi < b64.length; bi++) bytes[bi] = b64.charCodeAt(bi);
  b64 = null;
  window.StagedPlayerReady = new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).text()
    .then(function (text) {
      bytes = null;
      start(JSON.parse(text));
      window.StagedReadyAt = performance.now();
      // both faces now, not at their first use (a caption in italic would otherwise show late)
      return document.fonts ? Promise.all([document.fonts.load("16px 'Courier Prime'"), document.fonts.load("italic 16px 'Courier Prime'")]) : null;
    })
    .catch(function (e) { cannot(); throw e; });

function start(D) {
  var NS = 'http://www.w3.org/2000/svg';
  var $ = function (id) { return document.getElementById(id); };
  var svg = $('stage'), shapes = $('shapes'), clips = $('clips'), marks = $('marks'), words = $('words');

  // the shapes, once
  D.shapes.forEach(function (d, i) {
    var p = document.createElementNS(NS, 'path');
    p.setAttribute('id', 's' + i);
    p.setAttribute('d', d);
    shapes.appendChild(p);
  });
  // the paints, as classes
  var css = '';
  D.paints.forEach(function (p, i) {
    css += '#marks .p' + i + '{fill:' + (p.f || 'none') + ';stroke:' + (p.s || 'none') +
      ';stroke-linecap:' + p.cap + ';stroke-linejoin:' + p.join + ';stroke-miterlimit:4}\n';
  });
  var style = document.createElement('style');
  style.textContent = css;
  document.head.appendChild(style);

  // the lengths and their chapters
  var lengths = D.lengths.map(function (L) {
    var t = 0;
    var starts = L.scenes.map(function (s) { var a = t; t += s.dur; return a; });
    return { data: L, starts: starts, total: t };
  });
  var li = 0, cur = null, t = 0, playing = false, rate = 1, last = null, drawnAt = -1;

  // a value at time ms from flat keyframes [t, v1..vn, t, ...], interpolated in a straight line, held at the ends
  function at(k, n, ms, out, hint) {
    var step = n + 1, count = k.length / step;
    var lo = 0, hi = count - 1;
    if (hint && hint.i < count && k[hint.i * step] <= ms && (hint.i + 1 >= count || k[(hint.i + 1) * step] > ms)) { lo = hint.i; }
    else {
      if (ms <= k[0]) { lo = 0; hi = 0; }
      else if (ms >= k[(count - 1) * step]) { lo = count - 1; }
      else { while (hi - lo > 1) { var mid = (lo + hi) >> 1; if (k[mid * step] <= ms) lo = mid; else hi = mid; } }
    }
    if (hint) hint.i = lo;
    var a = lo * step;
    if (lo + 1 >= count || ms <= k[a]) { for (var j = 0; j < n; j++) out[j] = k[a + 1 + j]; return out; }
    var b = a + step, u = (ms - k[a]) / (k[b] - k[a]);
    for (var q = 0; q < n; q++) out[q] = k[a + 1 + q] + (k[b + 1 + q] - k[a + 1 + q]) * u;
    return out;
  }
  // the value of a step run [t, v, t, v, ...] at ms
  function run(r, ms) {
    var n = r.length / 2;
    if (!n) return -1;
    if (ms < r[0]) return r[1];
    var lo = 0, hi = n - 1;
    while (lo < hi) { var mid = (lo + hi + 1) >> 1; if (r[mid * 2] <= ms) lo = mid; else hi = mid - 1; }
    return r[lo * 2 + 1];
  }

  // keyframes are whole numbers, each less the one before: time in ms, turn and scale in 1/100000, place in 1/100
  function decode(k) {
    var out = new Float64Array(k.length), r = [0, 0, 0, 0, 0, 0, 0];
    for (var i = 0; i < k.length; i += 7) {
      for (var q = 0; q < 7; q++) r[q] += k[i + q];
      out[i] = r[0];
      out[i + 1] = r[1] / 1e5; out[i + 2] = r[2] / 1e5; out[i + 3] = r[3] / 1e5; out[i + 4] = r[4] / 1e5;
      out[i + 5] = r[5] / 100; out[i + 6] = r[6] / 100;
    }
    return out;
  }

  function setScene(i) {
    var sc = lengths[li].data.scenes[i];
    if (!sc.decoded) {
      sc.tracks.forEach(function (tr) { tr.k = decode(tr.k); if (tr.ck) tr.ck = decode(tr.ck); });
      sc.decoded = true;
    }
    marks.textContent = ''; clips.textContent = ''; words.textContent = '';
    svg.style.aspectRatio = sc.px[0] + ' / ' + sc.px[1];
    cur = { i: i, sc: sc, els: new Array(sc.tracks.length), order: -2, text: -2, cam: [0, 0, 0, 0, 0], k: -1, vb: '' };
  }

  function element(ti) {
    var tr = cur.sc.tracks[ti];
    var u = document.createElementNS(NS, 'use');
    u.setAttribute('href', '#s' + tr.s);
    u.setAttribute('class', 'p' + tr.p);
    var el = { root: u, use: u, m: [0, 0, 0, 0, 0, 0], tf: '', sw: '', hint: { i: 0 }, chint: { i: 0 }, cm: [0, 0, 0, 0, 0, 0], ctf: '' };
    if (tr.c !== undefined) {
      var cp = document.createElementNS(NS, 'clipPath');
      cp.setAttribute('id', 'c' + ti);
      var cu = document.createElementNS(NS, 'use');
      cu.setAttribute('href', '#s' + tr.c);
      cp.appendChild(cu);
      clips.appendChild(cp);
      var g = document.createElementNS(NS, 'g');
      g.setAttribute('clip-path', 'url(#c' + ti + ')');
      g.appendChild(u);
      el.root = g; el.clipUse = cu;
    }
    return el;
  }

  function mtx(m) { return 'matrix(' + m[0] + ' ' + m[1] + ' ' + m[2] + ' ' + m[3] + ' ' + m[4] + ' ' + m[5] + ')'; }

  // the frame of the current length at reel time s (seconds)
  function draw(s) {
    var L = lengths[li], n = L.starts.length, i = n - 1;
    while (i > 0 && L.starts[i] > s) i--;
    if (!cur || cur.i !== i) setScene(i);
    var sc = cur.sc, ms = Math.min(Math.max(0, (s - L.starts[i]) * 1000), sc.dur * 1000);
    var c = at(sc.cam, 5, ms, cur.cam);
    var vb = c[0] + ' ' + c[1] + ' ' + c[2] + ' ' + c[3];
    if (vb !== cur.vb) { svg.setAttribute('viewBox', vb); cur.vb = vb; }
    var k = c[4];
    var oi = run(sc.or, ms);
    if (oi !== cur.order) {
      var list = oi >= 0 ? sc.orders[oi] : [];
      var keep = {};
      for (var a = 0; a < list.length; a++) {
        var ti = list[a];
        if (!cur.els[ti]) cur.els[ti] = element(ti);
        marks.appendChild(cur.els[ti].root);
        keep[ti] = true;
      }
      for (var b = 0; b < cur.els.length; b++) {
        var e0 = cur.els[b];
        if (e0 && !keep[b] && e0.root.parentNode) marks.removeChild(e0.root);
      }
      cur.order = oi; cur.list = list;
    }
    var lst = cur.list || [];
    for (var j = 0; j < lst.length; j++) {
      var tj = lst[j], tr = sc.tracks[tj], el = cur.els[tj];
      var m = at(tr.k, 6, ms, el.m, el.hint);
      var tf = mtx(m);
      if (tf !== el.tf) { el.use.setAttribute('transform', tf); el.tf = tf; }
      var p = D.paints[tr.p];
      if (p.s) {
        var sz = Math.sqrt(Math.abs(m[0] * m[3] - m[1] * m[2])) || 1;
        var sw = ((p.u ? p.w * k : p.w) / sz).toFixed(4);
        if (sw !== el.sw) { el.use.setAttribute('stroke-width', sw); el.sw = sw; }
      }
      if (el.clipUse) {
        var cm = at(tr.ck, 6, ms, el.cm, el.chint);
        var ctf = mtx(cm);
        if (ctf !== el.ctf) { el.clipUse.setAttribute('transform', ctf); el.ctf = ctf; }
      }
    }
    var wi = run(sc.tx, ms);
    if (wi !== cur.text) {
      words.innerHTML = wi >= 0 ? D.texts[wi] : '';
      cur.text = wi;
    }
  }

  // the controls
  var range = $('time'), clock = $('clock'), playBtn = $('play'), chapterSel = $('chapter'), speedSel = $('speed'), lengthSel = $('length');
  function fmt(s) { s = Math.max(0, Math.floor(s)); var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = s % 60; return (h ? h + ':' + (m < 10 ? '0' : '') : '') + m + ':' + (x < 10 ? '0' : '') + x; }
  function chapterAt(s) { var st = lengths[li].starts, i = st.length - 1; while (i > 0 && st[i] > s + 1e-6) i--; return i; }

  function buildLength() {
    var L = lengths[li];
    range.max = L.total;
    chapterSel.textContent = '';
    var ticks = $('ticks');
    ticks.textContent = '';
    L.data.scenes.forEach(function (s, i) {
      var o = document.createElement('option');
      o.value = i;
      o.textContent = (i + 1) + '. ' + (s.title || s.id) + ' (' + fmt(L.starts[i]) + ')';
      chapterSel.appendChild(o);
      if (i > 0) {
        var tk = document.createElement('span');
        tk.style.left = (100 * L.starts[i] / L.total) + '%';
        tk.title = s.title || s.id;
        ticks.appendChild(tk);
      }
    });
    cur = null; drawnAt = -1;
  }

  function update(force) {
    var L = lengths[li];
    t = Math.min(Math.max(0, t), L.total);
    if (force || t !== drawnAt) {
      draw(t);
      drawnAt = t;
      range.value = t;
      clock.textContent = fmt(t) + ' / ' + fmt(L.total);
      var ci = chapterAt(t);
      if (String(ci) !== chapterSel.value) chapterSel.value = ci;
    }
  }

  function setPlaying(p) {
    playing = p;
    playBtn.innerHTML = p ? '&#x23F8;&#xFE0E;' : '&#x25B6;&#xFE0E;';
    playBtn.setAttribute('aria-label', p ? 'Pause' : 'Play');
    if (p && t >= lengths[li].total) t = 0;
    last = null;
  }

  function tick(now) {
    if (playing) {
      if (last !== null) t += (now - last) / 1000 * rate;
      last = now;
      if (t >= lengths[li].total) { t = lengths[li].total; setPlaying(false); }
    }
    update(false);
    requestAnimationFrame(tick);
  }

  function goChapter(d) {
    var st = lengths[li].starts, i = chapterAt(t);
    // back from inside a chapter goes to its start first
    if (d < 0 && t - st[i] > 1.5) { t = st[i]; return; }
    i = Math.min(Math.max(0, i + d), st.length - 1);
    t = st[i];
  }

  playBtn.addEventListener('click', function () { setPlaying(!playing); update(true); });
  $('prev').addEventListener('click', function () { goChapter(-1); update(true); });
  $('next').addEventListener('click', function () { goChapter(1); update(true); });
  range.addEventListener('input', function () { t = parseFloat(range.value) || 0; update(true); });
  chapterSel.addEventListener('change', function () { t = lengths[li].starts[parseInt(chapterSel.value, 10)] || 0; update(true); });
  speedSel.addEventListener('change', function () { rate = parseFloat(speedSel.value) || 1; });
  D.lengths.forEach(function (L, i) {
    var o = document.createElement('option');
    o.value = i; o.textContent = L.name + ' (' + fmt(lengths[i].total) + ')';
    lengthSel.appendChild(o);
  });
  if (D.lengths.length < 2) $('lengthpick').hidden = true;
  lengthSel.addEventListener('change', function () { li = parseInt(lengthSel.value, 10) || 0; t = 0; setPlaying(false); buildLength(); update(true); });
  document.addEventListener('keydown', function (e) {
    if (e.target && (e.target.tagName === 'SELECT' || e.target.tagName === 'INPUT') && e.key !== ' ') return;
    if (e.target && e.target.tagName === 'BUTTON' && (e.key === ' ' || e.key === 'Enter')) return;   // the button's own click
    if (e.key === ' ') { e.preventDefault(); setPlaying(!playing); }
    else if (e.key === 'ArrowRight') { t += 5; }
    else if (e.key === 'ArrowLeft') { t -= 5; }
    else if (e.key === ']' || e.key === 'PageDown') { goChapter(1); }
    else if (e.key === '[' || e.key === 'PageUp') { goChapter(-1); }
    else return;
    update(true);
  });

  // About this reel
  $('a-title').textContent = D.title;
  $('a-credit').textContent = D.credit;
  if (D.notice) { $('a-notice').textContent = D.notice; $('a-notice').hidden = false; }
  $('a-made').textContent = D.made + '.';
  $('aboutbtn').addEventListener('click', function () { $('about').showModal(); });

  buildLength();
  // a test hook: show length l, scene i at its own time s (seconds), drawn now
  window.StagedPlayer = {
    seekScene: function (l, i, s) {
      if (l !== li) { li = l; lengthSel.value = l; buildLength(); }
      setPlaying(false);
      t = lengths[li].starts[i] + s;
      update(true);
    },
    lengths: function () { return lengths.map(function (L) { return { total: L.total, starts: L.starts.slice() }; }); },
    scenes: function (l) { return D.lengths[l].scenes.map(function (s) { return [s.id, s.dur, s.title]; }); },
    ready: document.fonts ? document.fonts.ready : Promise.resolve()
  };
  update(true);
  requestAnimationFrame(tick);
  if (location.hash === '#selftest') setTimeout(selftest, 300);

  // page.html#selftest: the controls checked in this browser, the results shown on the page (HT1's browser checks)
  function selftest() {
    var out = ['INFO ready to play ' + Math.round(window.StagedReadyAt || 0) + ' ms after the page began to load; ' + D.lengths.length + ' length(s)'], ok = true;
    function line(pass, s) { out.push((pass ? 'PASS ' : 'FAIL ') + s); if (!pass) ok = false; }
    function wait(ms) { return new Promise(function (r) { setTimeout(r, ms); }); }
    var L = lengths[li], st = L.starts;
    line(chapterSel.options.length === st.length, 'chapters in the menu: ' + chapterSel.options.length + ' of ' + st.length + ' scenes');
    line($('ticks').children.length === st.length - 1, 'chapter ticks on the scrub bar: ' + $('ticks').children.length);
    t = 0; update(true);
    $('next').click(); var n1 = t;
    line(st.length < 2 || Math.abs(n1 - st[1]) < 1e-6, 'Next goes to chapter 2 at ' + n1.toFixed(2) + ' s');
    chapterSel.value = String(st.length - 1); chapterSel.dispatchEvent(new Event('change'));
    line(Math.abs(t - st[st.length - 1]) < 1e-6, 'the menu goes to the last chapter at ' + t.toFixed(2) + ' s');
    $('prev').click();
    line(st.length < 2 || Math.abs(t - st[st.length - 2]) < 1e-6, 'Previous goes back to chapter ' + (st.length - 1) + ' at ' + t.toFixed(2) + ' s');
    // the opening card (or a scene's card) at the start
    t = 0; update(true);
    var card = !!words.querySelector('.tborder');
    out.push('INFO a card at the start: ' + (card ? 'yes' : 'no'));
    if (D.notice) {
      var shown = (words.textContent || '').replace(/\s+/g, ' ');
      line(shown.indexOf(D.notice.slice(0, 24)) >= 0, 'the rights notice on the opening card');
      line($('a-notice').textContent === D.notice, 'the rights notice in About this reel');
    }
    // a marked line: the first moment a balloon wears horns
    var found = null;
    L.data.scenes.forEach(function (sc, i) {
      if (found) return;
      for (var j = 0; j < sc.tx.length; j += 2) {
        var id = sc.tx[j + 1];
        if (id >= 0 && D.texts[id].indexOf('thorn') >= 0) { found = [i, sc.tx[j] / 1000 + 0.05]; break; }
      }
    });
    if (found) {
      t = st[found[0]] + found[1]; update(true);
      var red = 0;
      marks.querySelectorAll('use').forEach(function (u) { var p = D.paints[+u.getAttribute('class').slice(1)]; if (p.f === '#c8402f') red++; });
      line(words.querySelectorAll('.thorn path').length > 0 && words.querySelectorAll('.tring').length > 0, 'a marked balloon wears horns and a red ring (chapter ' + (found[0] + 1) + ')');
      line(red > 0, 'the speaker wears horns: ' + red + ' red shapes');
    } else out.push('INFO no marked line in this length');
    // speed: 1.5 s of wall time at each, measured with the page's own clock
    var speeds = [0.5, 1, 1.5, 2], k = 0;
    function next() {
      if (k >= speeds.length) return finish();
      var sp = speeds[k++];
      speedSel.value = String(sp); speedSel.dispatchEvent(new Event('change'));
      t = st[Math.min(1, st.length - 1)]; update(true);
      var t0 = t, w0 = performance.now();
      setPlaying(true);
      return wait(1500).then(function () {
        var reel = t - t0, wall = (performance.now() - w0) / 1000;
        setPlaying(false);
        var rate = reel / wall;
        line(Math.abs(rate - sp) / sp < 0.1, 'speed ' + sp + '\u00d7 measured ' + rate.toFixed(3) + '\u00d7');
        return next();
      });
    }
    function finish() {
      speedSel.value = '1'; speedSel.dispatchEvent(new Event('change'));
      var pre = document.createElement('pre');
      pre.id = 'selftest';
      pre.textContent = (ok ? 'SELFTEST PASS' : 'SELFTEST FAIL') + ' (' + navigator.userAgent + ')\n' + out.join('\n');
      pre.style.cssText = 'position:fixed;left:12px;top:12px;margin:0;padding:12px;max-width:90vw;white-space:pre-wrap;background:#f6ecd6;color:#2a1633;border:2px solid #2a1633;font:13px/1.4 ui-monospace,monospace;z-index:9';
      document.body.appendChild(pre);
      document.title = ok ? 'selftest: PASS' : 'selftest: FAIL';
    }
    next();
  }
}
})();
