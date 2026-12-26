{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load();

// Lets Sumbeam open without internet. The worker keeps exactly the files that this browser just used, because each
// browser needs a different one of the large drawing files.
if ('serviceWorker' in navigator) {
  addEventListener('load', async () => {
    try {
      await navigator.serviceWorker.register('open_offline.js');
      const { active } = await navigator.serviceWorker.ready;
      const send = () => active.postMessage(performance.getEntriesByType('resource').map((file) => file.name));
      // The app asks for its fonts and texts a little later than the page itself.
      setTimeout(send, 5000);
    } catch {
      // Everything still works, only not without internet. Private windows don't allow it, for example.
    }
  });
}
