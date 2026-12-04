// İlk boyamadan önce tema: ?scheme=light|dark, sonra kayıtlı seçim, sonra sistem tercihi.
(function () {
  var s = new URLSearchParams(location.search).get('scheme');
  if (s !== 'light' && s !== 'dark') {
    try { s = localStorage.getItem('sl-scheme'); } catch (e) { s = null; }
    if (s !== 'light' && s !== 'dark') s = matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }
  document.documentElement.dataset.scheme = s;
  document.documentElement.style.colorScheme = s;
})();
