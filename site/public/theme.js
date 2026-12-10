// Runs before the first paint so the page opens in the right theme and language: the saved choice, else the system's.
(function () {
  var t = null;
  try { t = localStorage.getItem('melfi-site-theme'); } catch (e) { /* storage may be blocked */ }
  if (t !== 'dark' && t !== 'light') t = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  document.documentElement.setAttribute('data-theme', t);
  var l = null;
  try { l = localStorage.getItem('melfi-site-lang'); } catch (e) { /* storage may be blocked */ }
  if (l !== 'tr' && l !== 'en') l = String(navigator.language || 'tr').toLowerCase().indexOf('tr') === 0 ? 'tr' : 'en';
  document.documentElement.setAttribute('lang', l);
  var m = document.querySelector('meta[name=theme-color]');
  if (m) m.setAttribute('content', t === 'dark' ? '#0E0F12' : '#FCFCFD');
})();
