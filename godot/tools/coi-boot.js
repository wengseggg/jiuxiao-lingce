/* Register the COI worker, remove the old Godot PWA worker, reload once. */
(function () {
  if (crossOriginIsolated || !('serviceWorker' in navigator)) return;
  const key = 'jx-coi-reloads';
  const count = Number(sessionStorage.getItem(key) || '0');
  if (count >= 2) return;
  sessionStorage.setItem(key, String(count + 1));
  navigator.serviceWorker.getRegistrations()
    .then(regs => Promise.all(regs.map(reg => reg.unregister())))
    .then(() => navigator.serviceWorker.register('./coi-serviceworker.js'))
    .then(() => {
      if (navigator.serviceWorker.controller) location.reload();
      else navigator.serviceWorker.addEventListener('controllerchange', () => location.reload(), { once: true });
      setTimeout(() => { if (!crossOriginIsolated) location.reload(); }, 1600);
    })
    .catch(err => console.error('COI worker failed', err));
})();
