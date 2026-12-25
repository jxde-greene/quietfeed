// LAYER 2: rules for specific sites.
//
// To fix a site, edit only its object below. Each object can have:
//   isHome(path)         true on pages that are an endless home feed
//   homeCSS              applied on those pages when "Hide home feeds" is on
//   always               CSS applied on every page of the site
//   on                   list of { path: /regex/, css: '...' } for certain pages
//   route(path, before)  what to do with an address. Return null to allow it,
//                        'block' to go to the site's front page, or a new path.
//                        `before` is the path you came from, or null.
//   lockSwipe(path)      true where a full-screen video must not lead to more
//
// This file runs in two places: inside web pages (hiding and page changes) and
// inside the app (checking addresses before they load).
var QFSites = (function () {
  'use strict';

  var SITES = {};

  // ===== INSTAGRAM =====
  // Finds the ID in /reel/ID, /reels/ID and /name/reel/ID.
  function reelID(path) {
    var m = /^(?:\/[^\/]+)?\/reels?\/([\w-]{5,})\/?$/.exec(path);
    return m && m[1] !== 'audio' && m[1] !== 'videos' ? m[1] : null;
  }

  SITES.instagram = {
    isHome: function (path) { return path === '/'; },
    // Posts keep their space but are invisible, inside a cut-off box. If they
    // were removed, Instagram would keep loading more to fill the screen.
    // Only blocks holding real posts match, so the login page is untouched.
    homeCSS:
      'main:has(article a[href*="/p/"], article a[href*="/reel/"]) { max-height: 60vh !important; overflow: hidden !important; }' +
      'main article:has(a[href*="/p/"], a[href*="/reel/"]) { visibility: hidden !important; }',
    always:
      'a[href="/reels/"] { display: none !important; }',
    on: [
      { // Explore: hide the grid, keep the search bar.
        path: /^\/explore\/?$/,
        css:
          'main:has(a[href*="/p/"], a[href*="/reel/"], a[href^="/popular/"]) { max-height: 85vh !important; overflow: hidden !important; }' +
          'main a[href*="/p/"], main a[href*="/reel/"], main a[href^="/popular/"] { visibility: hidden !important; }'
      }
    ],
    route: function (path, before) {
      if (/^\/reels\/?$/.test(path) || /^\/reels\/(audio|videos)(\/|$)/.test(path)) return 'block';
      var id = reelID(path);
      if (!id) return null;
      // One reel is fine. Going straight from one reel to a different one is a
      // swipe. /reel/ID and /reels/ID are the same reel, so neither is ever
      // redirected to the other: that is what would cause a loop.
      var from = before ? reelID(before) : null;
      return from && from !== id ? 'block' : null;
    },
    lockSwipe: function (path) { return reelID(path) !== null; }
  };

  // ===== YOUTUBE =====
  SITES.youtube = {
    isHome: function (path) { return path === '/'; },
    homeCSS: 'ytm-browse ytm-rich-grid-renderer { display: none !important; }',
    always:
      // Shorts tab
      'ytm-pivot-bar-item-renderer:has(.pivot-shorts),' +
      // Shorts shelves and single Shorts in lists
      'ytm-reel-shelf-renderer, ytm-shorts-lockup-view-model,' +
      'grid-shelf-view-model:has(a[href^="/shorts/"]),' +
      'ytm-rich-section-renderer:has(a[href^="/shorts/"]),' +
      'ytm-video-with-context-renderer:has(a[href^="/shorts/"]),' +
      // Related videos under a video
      '[section-identifier="related-items"], .related-items-container' +
      ' { display: none !important; }',
    route: function (path) {
      var m = /^\/shorts\/([\w-]+)/.exec(path);
      if (m) return '/watch?v=' + m[1];
      return /^\/shorts\/?$/.test(path) ? 'block' : null;
    }
  };

  // ===== REDDIT =====
  SITES.reddit = {
    isHome: function (path) {
      return /^\/((best|hot|new|top|rising)\/?)?$/.test(path) ||
        /^\/r\/(popular|all)(\/(best|hot|new|top|rising)?\/?)?$/.test(path);
    },
    homeCSS: 'shreddit-feed { display: none !important; }',
    // Ads
    always:
      'shreddit-ad-post, shreddit-sidebar-ad, shreddit-comments-page-ad, shreddit-comment-tree-ad' +
      ' { display: none !important; }'
  };

  // ================= Shared code. No need to edit below here. =================

  // The app's address checker has no URL class, so split addresses by hand.
  function pathOf(url) {
    var m = /^https?:\/\/[^\/?#]+([^?#]*)/i.exec(url || '');
    return m ? (m[1] || '/') : null;
  }
  function originOf(url) {
    var m = /^https?:\/\/[^\/?#]+/i.exec(url || '');
    return m ? m[0] : null;
  }

  // Where to go instead of `url`, or null to allow it.
  function redirect(siteID, url, beforeURL) {
    var site = SITES[siteID];
    var path = pathOf(url);
    if (!site || !site.route || !path) return null;
    var answer = site.route(path, pathOf(beforeURL));
    if (!answer) return null;
    return originOf(url) + (answer === 'block' ? '/' : answer);
  }

  function cssFor(siteID, path, hideHome) {
    var site = SITES[siteID];
    if (!site) return '';
    var css = site.always || '';
    (site.on || []).forEach(function (rule) { if (rule.path.test(path)) css += rule.css; });
    if (hideHome && site.isHome && site.isHome(path)) css += site.homeCSS || '';
    return css;
  }

  return { SITES: SITES, redirect: redirect, cssFor: cssFor, reelID: reelID };
})();

// ---- The part that runs inside web pages ----
(function () {
  'use strict';
  if (typeof document === 'undefined' || typeof QF_CONFIG === 'undefined' || QFSites.configure) return;

  var config = QF_CONFIG; // { site: 'instagram', hideHome: true }, set by the app
  var currentURL = location.href;
  var sheet = null;
  var tag = null;
  var applied = null;

  function applyCSS() {
    var css = QFSites.cssFor(config.site, location.pathname, config.hideHome);
    if ('adoptedStyleSheets' in document && window.CSSStyleSheet && CSSStyleSheet.prototype.replaceSync) {
      if (!sheet) sheet = new CSSStyleSheet();
      if (css !== applied) sheet.replaceSync(css);
      // Pages sometimes replace this list, so put ours back.
      var list = Array.prototype.slice.call(document.adoptedStyleSheets);
      if (list.indexOf(sheet) < 0) document.adoptedStyleSheets = list.concat(sheet);
    } else if (document.documentElement) { // iOS 16.0 to 16.3
      if (!tag) tag = document.createElement('style');
      if (css !== applied) tag.textContent = css;
      if (!tag.isConnected) document.documentElement.appendChild(tag);
    }
    applied = css;
  }

  // These sites change pages without reloading, so watch the address.
  function check() {
    if (location.href !== currentURL) {
      var before = currentURL;
      currentURL = location.href;
      var target = QFSites.redirect(config.site, currentURL, before);
      if (target) { location.replace(target); return; }
    }
    applyCSS();
  }

  // Catch taps on blocked links before the page reacts to them.
  function onClick(event) {
    var link = event.target.closest && event.target.closest('a[href]');
    if (!link) return;
    var target = QFSites.redirect(config.site, link.href, location.href);
    if (!target) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    location.assign(target);
  }

  // A shared video opens alone: stop the swipe that would load the next one.
  // Comments and other panels on top of it still scroll. Some sites move videos
  // with their own touch code, so the page must not see the swipe at all.
  var swipeLocked = null; // null until the first move of each touch decides

  function shouldLock(target) {
    var site = QFSites.SITES[config.site];
    if (!site || !site.lockSwipe || !site.lockSwipe(location.pathname)) return false;
    var video = window.QFUniversal && QFUniversal.fullScreenVideo();
    if (!video) return false;
    for (var e = target; e && e.nodeType === 1 && !e.contains(video); e = e.parentElement) {
      if (e.scrollHeight > e.clientHeight + 1 && /auto|scroll/.test(getComputedStyle(e).overflowY)) return false;
    }
    return true;
  }

  function onTouch(event) {
    if (event.type === 'pointerdown') { swipeLocked = null; return; }
    if (/move/.test(event.type) && swipeLocked === null) swipeLocked = shouldLock(event.target);
    if (!swipeLocked) return;
    if (event.cancelable) event.preventDefault();
    event.stopImmediatePropagation();
  }

  window.addEventListener('click', onClick, true);
  // Each finger movement arrives as a pointer event and as a touch event.
  ['pointerdown', 'pointermove', 'pointerup', 'touchmove', 'touchend'].forEach(function (type) {
    window.addEventListener(type, onTouch, { capture: true, passive: false });
  });
  window.addEventListener('popstate', check, true);
  window.addEventListener('hashchange', check, true);
  setInterval(check, 250);
  applyCSS();

  QFSites.configure = function (next) { config = next; applyCSS(); };
})();
