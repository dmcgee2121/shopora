// Turns on the service worker that makes ShopOra installable as a phone app.
// It only runs on the built site (Netlify or `npm run preview`), not in `npm run dev`,
// so it never serves you stale files while you are coding.
export default function registerServiceWorker() {
  if (!import.meta.env.PROD || !('serviceWorker' in navigator)) return;

  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/sw.js').catch((error) => {
      console.warn('ShopOra: service worker registration failed', error);
    });
  });
}
