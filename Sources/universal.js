// Rules for every site, with no site-specific code.
//
// Stops a new video from starting by itself after another one ends. (The app
// already blocks autoplay when a page opens.) It sends nothing to the app.
(function () {
  'use strict';
  if (window.QFUniversal) return;

  var endedWithoutTap = false;
  function onTap() { endedWithoutTap = false; }
  function onEnded(event) { if (event.target.tagName === 'VIDEO') endedWithoutTap = true; }
  function onPlay(event) {
    if (endedWithoutTap && event.target.tagName === 'VIDEO') event.target.pause();
  }

  var watch = { capture: true, passive: true };
  ['touchend', 'click', 'keydown'].forEach(function (type) { window.addEventListener(type, onTap, watch); });
  window.addEventListener('ended', onEnded, watch);
  window.addEventListener('play', onPlay, watch);

  window.QFUniversal = true;
})();
