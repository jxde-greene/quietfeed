// LAYER 1: rules for every site, with no site-specific code.
//
// This script only measures. It reports downward scrolling (in screens) and
// swiped full-screen videos to the app. The app keeps the budget and shows the
// "that's the limit" screen, so a page can't undo it.
// It also stops a new video from starting by itself after one ends.
(function () {
  'use strict';
  if (window.QFUniversal) return;

  var SETTLE_MS = 450;       // quiet time that means a swipe has finished
  var MOMENTUM_GAP_MS = 400; // scroll events closer than this belong to one flick
  var FULL = 0.9;            // a "full-screen" video fills 90% of its scroller

  // ---- Pages and elements that never count ----

  // Private messages. Generic words, so this also works on sites you add.
  function isMessagesPage(host, path) {
    return /^(chat|messages?|messenger|web\.whatsapp)\./i.test(host) ||
      /^\/(u\/)?(direct|messages?|messaging|messenger|chats?|inbox|dms?|room)(\/|$)/i.test(path);
  }

  function isTextBox(node) {
    if (!node || node.nodeType !== 1) return false;
    return /^(TEXTAREA|INPUT|SELECT)$/.test(node.tagName) || node.isContentEditable === true;
  }

  function send(message) {
    try { window.webkit.messageHandlers.quietfeed.postMessage(message); } catch (e) { /* app not listening */ }
  }

  // ---- Scroll distance ----

  var lastTop = new WeakMap();
  var screens = 0;        // measured but not yet reported
  var swipeScreens = 0;   // distance inside a full-screen video feed, held back
  var lastInput = 0;
  var lastActiveScroll = 0;

  function scroller(target) {
    if (target === document || target === document.documentElement || target === document.body) {
      return document.scrollingElement || document.documentElement;
    }
    return target;
  }

  // Remember where each scrollable parent starts, so the first move is measured.
  function baseline(node) {
    for (var e = node; e && e.nodeType === 1; e = e.parentElement) {
      if (e.scrollHeight > e.clientHeight) lastTop.set(e, e.scrollTop);
    }
    var root = document.scrollingElement;
    if (root) lastTop.set(root, root.scrollTop);
  }

  function viewHeight(el) {
    return el === document.scrollingElement ? window.innerHeight : el.clientHeight;
  }

  // A scroller whose videos are as tall as itself is a swipe-video feed.
  function isSwipeFeed(el) {
    var height = viewHeight(el);
    if (height < window.innerHeight * 0.75) return false;
    var videos = el.querySelectorAll('video');
    for (var i = 0; i < videos.length && i < 12; i++) {
      if (videos[i].getBoundingClientRect().height >= height * FULL) return true;
    }
    return false;
  }

  function onScroll(event) {
    var el = scroller(event.target);
    if (!el || el.nodeType !== 1) return;
    var top = el.scrollTop;
    var before = lastTop.get(el);
    lastTop.set(el, top);
    if (before === undefined) return;

    // Only count movement caused by a finger (or its momentum), not page scripts.
    var now = Date.now();
    if (now - Math.max(lastInput, lastActiveScroll) > MOMENTUM_GAP_MS) return;
    lastActiveScroll = now;
    settleSoon();

    var moved = (top - before) / window.innerHeight;
    swipeMoved += Math.abs(moved);
    if (moved > 0) gestureDown = true;
    if (moved <= 0 || moved > 3) return; // up, or a layout jump
    if (isTextBox(el) || isMessagesPage(location.hostname, location.pathname)) return;
    if (isSwipeFeed(el)) swipeScreens += moved; else screens += moved;
  }

  function flush() {
    if (screens > 0) {
      send({ type: 'scroll', screens: screens });
      screens = 0;
    }
  }

  // ---- Swiped videos ----

  var videoIds = new WeakMap();
  var nextId = 1;
  var counted = {};
  var currentKey = null;
  var gestureDown = false;
  var touchY = null;
  var swipeMoved = 0;       // how far this swipe scrolled, in screens
  var inVideoFeed = false;  // was a full-screen video showing when it began?
  var startPath = '';
  var settleTimer = 0;

  // The video that fills the screen right now, or null.
  function fullScreenVideo() {
    var videos = document.querySelectorAll('video');
    for (var i = 0; i < videos.length; i++) {
      var r = videos[i].getBoundingClientRect();
      if (r.height >= window.innerHeight * 0.75 && r.width >= window.innerWidth * 0.75 &&
          Math.abs(r.top) <= window.innerHeight * 0.15) return videos[i];
    }
    return null;
  }

  function keyFor(video) {
    if (!videoIds.has(video)) videoIds.set(video, nextId++);
    return videoIds.get(video) + '|' + (video.currentSrc || video.src);
  }

  function countVideo(key) {
    if (counted[key]) return 0;
    counted[key] = true;
    return 1;
  }

  function settled() {
    var video = fullScreenVideo();
    var key = video ? keyFor(video) : null;
    var arrived = 0;
    if (gestureDown && key && currentKey && key !== currentKey &&
        !isMessagesPage(location.hostname, location.pathname)) {
      // The first video only counts once you swipe on from it.
      arrived = countVideo(currentKey) + countVideo(key);
    }
    // Some feeds slide videos without scrolling. There, a new address means a new video.
    // The page itself may still bounce a little, so ignore small movements.
    var slid = !arrived && gestureDown && swipeMoved < 0.1 && inVideoFeed && location.pathname !== startPath;
    if (slid) arrived = countVideo('page|' + startPath) + countVideo('page|' + location.pathname);
    if (arrived) send({ type: 'videos', count: arrived });
    // Full-screen photos in a video feed still count as distance.
    else if (!key || key === currentKey) screens += swipeScreens;
    if (slid) startPath = location.pathname;
    swipeScreens = 0;
    gestureDown = false;
    currentKey = key;
    flush();
  }

  function settleSoon() {
    clearTimeout(settleTimer);
    settleTimer = setTimeout(settled, SETTLE_MS);
  }

  // ---- Input ----

  function noteVideo() {
    if (currentKey) return;
    var video = fullScreenVideo();
    if (video) currentKey = keyFor(video);
  }

  function onInput(event) {
    lastInput = Date.now();
    if (event.type === 'touchstart' || event.type === 'wheel') {
      baseline(event.target);
      noteVideo();
    }
    var touch = event.touches && event.touches[0];
    if (event.type === 'touchstart') {
      touchY = touch ? touch.clientY : null;
      swipeMoved = 0;
      // Once a feed has slid, stay in it: the next video may not exist yet.
      inVideoFeed = !!fullScreenVideo() || (inVideoFeed && location.pathname === startPath);
      startPath = location.pathname;
    }
    if (event.type === 'touchmove' && touch && touchY !== null && touchY - touch.clientY > 40) gestureDown = true;
    if (event.type === 'touchend') { touchY = null; settleSoon(); }
  }

  // ---- No video starts by itself after another one ends ----
  // (The app itself already blocks autoplay when a page opens.)

  var endedWithoutTap = false;
  function onTap() { endedWithoutTap = false; }
  function onEnded(event) { if (event.target.tagName === 'VIDEO') endedWithoutTap = true; }
  function onPlay(event) {
    if (endedWithoutTap && event.target.tagName === 'VIDEO') event.target.pause();
  }

  var watch = { capture: true, passive: true };
  window.addEventListener('scroll', onScroll, watch);
  ['touchstart', 'touchmove', 'touchend', 'wheel'].forEach(function (type) {
    window.addEventListener(type, onInput, watch);
  });
  ['touchend', 'click', 'keydown'].forEach(function (type) { window.addEventListener(type, onTap, watch); });
  window.addEventListener('ended', onEnded, watch);
  window.addEventListener('play', onPlay, watch);
  window.addEventListener('pagehide', flush, watch);
  setInterval(flush, 300);

  window.QFUniversal = { isMessagesPage: isMessagesPage, fullScreenVideo: fullScreenVideo };
})();
