{{flutter_js}}
{{flutter_build_config}}

// بدء التطبيق على إنترنت بطيء: تقدّم ظاهر، وإعادة محاولة عند التوقف،
// ومحرك الرسم من خادم Google حين يصل إليه الجهاز، وإلا فمن الموقع نفسه.
(function () {
  'use strict';
  var bar = document.getElementById('load-bar');
  var note = document.getElementById('load-note');
  var again = document.getElementById('load-again');
  var build = _flutter.buildConfig;
  // الحجم بعد فك الضغط تقريباً، للشريط فقط.
  var SIZE = 4400000;

  function progress(part) {
    if (bar) bar.style.width = Math.round(Math.min(part, 1) * 100) + '%';
  }
  function say(text) {
    if (note) note.textContent = text;
  }

  // يقرأ الملف كله ليدخل ذاكرة المتصفح. إن توقف 15 ثانية يبدأ باتصال جديد،
  // فكثيراً ما يعلق اتصال واحد ويسرع غيره.
  async function pull(url, onBytes, tries) {
    for (var attempt = 1; ; attempt++) {
      var control = new AbortController();
      var timer;
      var wait = function () {
        clearTimeout(timer);
        timer = setTimeout(function () { control.abort(); }, 15000);
      };
      try {
        wait();
        var reply = await fetch(url, { signal: control.signal });
        if (!reply.ok) throw new Error('HTTP ' + reply.status);
        var reader = reply.body.getReader();
        var total = 0;
        for (;;) {
          var piece = await reader.read();
          if (piece.done) break;
          total += piece.value.length;
          wait();
          onBytes(total);
        }
        clearTimeout(timer);
        return;
      } catch (error) {
        clearTimeout(timer);
        if (attempt >= tries) throw error;
        say('الإنترنت بطيء. نعيد المحاولة…');
        await new Promise(function (done) { setTimeout(done, 1000); });
      }
    }
  }

  async function engine() {
    var far = 'https://www.gstatic.com/flutter-canvaskit/' +
      build.engineRevision + '/';
    try {
      var control = new AbortController();
      var timer = setTimeout(function () { control.abort(); }, 5000);
      var reply = await fetch(far + 'chromium/canvaskit.js',
        { signal: control.signal });
      await reply.text();
      clearTimeout(timer);
      if (reply.ok) return far;
    } catch (error) {}
    return 'canvaskit/';
  }

  async function start() {
    if (again) again.hidden = true;
    progress(0.04);
    say('جارٍ فتح ورقتي…');
    var slow = setTimeout(function () {
      say('الإنترنت بطيء الآن. لا تغلق الصفحة، التطبيق يُحمَّل');
    }, 9000);
    try {
      await window.waraqatiRestore;
      var main = build.builds[0].mainJsPath;
      var results = await Promise.all([
        engine(),
        pull(main, function (bytes) { progress(0.05 + 0.8 * bytes / SIZE); }, 6),
      ]);
      progress(0.9);
      await _flutter.loader.load({ config: { canvasKitBaseUrl: results[0] } });
      if ('serviceWorker' in navigator && location.protocol === 'https:') {
        navigator.serviceWorker.register('sw.js').catch(function () {});
      }
    } catch (error) {
      console.error('start failed', error);
      say('تعذّر فتح التطبيق. تأكد من الإنترنت ثم حاول');
      if (again) again.hidden = false;
    } finally {
      clearTimeout(slow);
    }
  }

  window.addEventListener('flutter-first-frame', function () {
    var cover = document.getElementById('load');
    if (cover) cover.remove();
  });
  if (again) again.addEventListener('click', function () { location.reload(); });
  start();
})();
