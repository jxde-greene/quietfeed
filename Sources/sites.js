// LAYER 2: rules for specific sites.
//
// To fix a site, edit only its object below. Each object can have:
//   front                the page to go to when something is blocked ('/' if missing)
//   only                 if present, ONLY addresses matching this are allowed
//   isHome(to)           true on pages that are an endless home feed
//   homeCSS              applied on those pages when "Hide home feeds" is on
//   always               CSS applied on every page of the site
//   route(to, from, how) what to do with an address. Return null to allow it,
//                        'block' to go to the front page, or a new address.
//   feedText             words that give away a home feed at the plain address
//   lockSwipe(path)      where a video must not lead to more: 'always', 'video' (only
//                        while one is open), or '' for never
//   items                the posts or listings to check for NSFW words
//
// `to` and `from` look like { path: '/watch', query: 'v=123' }. `from` is null
// when there is no earlier page. `how` is { hideHome, tapped, inPage }.
//
// This file runs in two places: inside web pages (hiding and page changes) and
// inside the app (checking addresses before they load).
var QFSites = (function () {
  'use strict';

  var SITES = {};

  // ===== INSTAGRAM: people you follow, messages, profiles and posting =====
  // Finds the ID in /reel/ID, /reels/ID and /name/reel/ID.
  function reelID(path) {
    var m = /^(?:\/[^\/]+)?\/reels?\/([\w-]{5,})\/?$/.exec(path);
    return m && m[1] !== 'audio' && m[1] !== 'videos' ? m[1] : null;
  }

  // Instagram's own feed of only the accounts you follow, newest first.
  function isFollowing(page) {
    return page.path === '/' && /(^|&)variant=following(&|$)/.test(page.query);
  }

  SITES.instagram = {
    front: '/?variant=following',
    // The normal home feed, with suggested posts. The Following feed isn't "home".
    isHome: function (to) { return to.path === '/' && !isFollowing(to); },
    // Backup, in case Instagram drops back to the normal feed by itself. Posts
    // keep their space but are invisible, inside a cut-off box. If they were
    // removed, Instagram would keep loading more to fill the screen.
    // Only blocks holding real posts match, so the login page is untouched.
    homeCSS:
      'main:has(article a[href*="/p/"], article a[href*="/reel/"]) { max-height: 60vh !important; overflow: hidden !important; }' +
      'main article:has(a[href*="/p/"], a[href*="/reel/"]) { visibility: hidden !important; }',
    always:
      // Reels and Explore tabs
      'a[href="/reels/"], a[href="/explore/"],' +
      // Row of stories
      'main [data-pagelet="story_tray"], main li:has([aria-label^="Story by"]), main a[href^="/stories/"]' +
      ' { display: none !important; }',
    route: function (to, from, how) {
      var path = to.path;
      if (/^\/(explore|popular|stories)(\/|$)/.test(path)) return 'block';
      if (/^\/reels\/?$/.test(path) || /^\/reels\/(audio|videos)(\/|$)/.test(path)) return 'block';

      if (path === '/' && how.hideHome && !isFollowing(to)) {
        // If Instagram itself swaps Following for the normal feed, don't fight
        // it in a loop. homeCSS hides the posts instead.
        return from && isFollowing(from) && !how.tapped ? null : 'block';
      }

      var id = reelID(path);
      if (!id) return null;
      // One reel is fine. Going straight from one reel to a different one is a
      // swipe. /reel/ID and /reels/ID are the same reel, so neither is ever
      // redirected to the other: that is what would cause a loop.
      var before = from ? reelID(from.path) : null;
      return before && before !== id ? 'block' : null;
    },
    // Reels sent in a chat can open without the address changing.
    lockSwipe: function (path) { return reelID(path) ? 'always' : /^\/direct(\/|$)/.test(path) ? 'video' : ''; },
    items: 'main article'
  };

  // ===== FACEBOOK: Marketplace, without the feed =====
  // The parts to avoid are listed, not the parts to allow, because the signed-in
  // Marketplace uses many addresses for search, listings, selling and chats.
  SITES.facebook = {
    front: '/marketplace/',
    items: 'a[href*="/marketplace/item/"], [data-tracking-duration-id][data-mcomponent="MContainer"]',
    route: function (to, from, how) {
      if (/^\/(home\.php|feed|watch|reels?|stories|groups|friends|gaming|events|pages|notifications|bookmarks|menu|live|videos|hashtag|memories|dating)(\/|\.php|$)/.test(to.path)) return 'block';
      if (to.path !== '/' || /(^|&)next=/.test(to.query)) return null; // with next=, it's a login page
      // Facebook can show Marketplace screens under the plain address, so inside
      // a page that alone isn't a reason to leave. feedText decides instead.
      return how.inPage ? null : 'block';
    },
    // Words that only appear on the home feed.
    feedText: /What.s on your mind|Create (a )?story/i
  };

  // ===== LINKEDIN: puzzle games only =====
  SITES.linkedin = {
    front: '/games/',
    only: /^\/(games|login|uas|checkpoint|signup)(\/|$)/,
    items: 'article'
  };

  // YouTube and Reddit aren't in the app right now. Their rules only take effect
  // if you add the sites back to Sources/Site.swift.

  // ===== YOUTUBE =====
  SITES.youtube = {
    items: 'ytm-video-with-context-renderer, ytm-compact-video-renderer, ytm-channel-featured-video-renderer',
    isHome: function (to) { return to.path === '/'; },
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
    route: function (to) {
      var m = /^\/shorts\/([\w-]+)/.exec(to.path);
      if (m) return '/watch?v=' + m[1];
      return /^\/shorts\/?$/.test(to.path) ? 'block' : null;
    }
  };

  // ===== REDDIT =====
  SITES.reddit = {
    items: 'shreddit-post',
    isHome: function (to) {
      return /^\/((best|hot|new|top|rising)\/?)?$/.test(to.path) ||
        /^\/r\/(popular|all)(\/(best|hot|new|top|rising)?\/?)?$/.test(to.path);
    },
    homeCSS: 'shreddit-feed { display: none !important; }',
    always:
      // Posts and communities that Reddit marks NSFW
      'shreddit-post[nsfw], shreddit-post[subreddit-nsfw],' +
      'body:has(shreddit-subreddit-header[is-nsfw]) main, main:has(shreddit-comment-tree):has(shreddit-post[nsfw]),' +
      // Ads
      'shreddit-ad-post, shreddit-sidebar-ad, shreddit-comments-page-ad, shreddit-comment-tree-ad' +
      ' { display: none !important; }'
  };

  // ================= Shared code. No need to edit below here. =================

  // The app's address checker has no URL class, so split addresses by hand.
  function parse(url) {
    var m = /^(https?:\/\/[^\/?#]+)([^?#]*)(?:\?([^#]*))?/i.exec(url || '');
    return m ? { origin: m[1], path: m[2] || '/', query: m[3] || '' } : null;
  }

  // ===== NSFW BLOCK, on every site =====
  // Strict on purpose: some harmless things will be hidden too. It reads words
  // and labels. It can't look inside a picture or video.
  // Matched anywhere, even inside a longer name:
  var ADULT_PARTS = /porn|nsfw|hentai|xvideos|xnxx|xhamster|redtube|onlyfans|fansly|chaturbate|stripchat|livejasmin|camsoda|spankbang|brazzers|rule34|gonewild|camgirl|blowjob|handjob/i;
  // Matched only as whole words, so "Essex" and "Milford" are fine:
  var ADULT_WORDS = /(^|[^a-z0-9])(sex|sexy|sexual|sexually|sexting|nudes?|nudity|naked|topless|boobs?|tits|titties|milfs?|erotica?|fetish(es)?|bdsm|kinky?|escorts|strippers?|striptease|lingerie|only fans|xxx|nsfl|horny|orgasms?|masturbat\w*|dildos?|vibrators?|18 ?\+)(?![a-z0-9])/i;

  function hasAdultWords(text) { return ADULT_PARTS.test(text) || ADULT_WORDS.test(text); }

  // Checks the site name, the page address and what was searched for.
  function isAdult(url) {
    var page = parse(url);
    if (!page) return false;
    var text = page.origin.replace(/^https?:\/\//i, '') + ' ' + page.path;
    page.query.split('&').forEach(function (pair) {
      if (/^(q|query|search_query|keywords?)=/.test(pair)) text += ' ' + pair.slice(pair.indexOf('=') + 1).replace(/\+/g, ' ');
    });
    try { text = decodeURIComponent(text); } catch (e) { /* leave it as written */ }
    return hasAdultWords(text);
  }

  // Where to go instead of `url`, or null to allow it.
  function redirect(siteID, url, fromURL, how) {
    var site = SITES[siteID];
    var to = parse(url);
    if (!site || !to) return null;
    var answer = isAdult(url) ? 'block' : site.route ? site.route(to, parse(fromURL), how || {}) : null;
    if (!answer && site.only && !site.only.test(to.path)) answer = 'block';
    if (!answer || answer === 'allow') return null;
    return to.origin + (answer === 'block' ? site.front || '/' : answer);
  }

  function cssFor(siteID, url, hideHome) {
    var site = SITES[siteID];
    var to = parse(url);
    if (!site || !to) return '';
    return '[data-qf-adult] { display: none !important; } [data-qf-still] { overflow-y: hidden !important; }' + (site.always || '') + (hideHome && site.isHome && site.isHome(to) ? site.homeCSS : '');
  }

  return { SITES: SITES, redirect: redirect, cssFor: cssFor, isAdult: isAdult, hasAdultWords: hasAdultWords };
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
    var css = QFSites.cssFor(config.site, location.href, config.hideHome);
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

  // Hide posts whose words look NSFW. Text can arrive late, so recheck when it changes.
  var checked = new WeakMap();
  function hideAdultItems() {
    var site = QFSites.SITES[config.site];
    if (!site || !site.items) return;
    document.querySelectorAll(site.items).forEach(function (item) {
      var text = item.getAttribute('post-title') || item.textContent;
      if (checked.get(item) === text) return;
      checked.set(item, text);
      item.toggleAttribute('data-qf-adult', QFSites.hasAdultWords(text));
    });
  }

  // A home feed shown under an address that is also used for other things.
  function showsFeed() {
    var site = QFSites.SITES[config.site];
    return !!(site && site.feedText && location.pathname === '/' && document.body && site.feedText.test(document.body.innerText));
  }

  // These sites change pages without reloading, so watch the address.
  function check() {
    if (location.href !== currentURL) {
      var before = currentURL;
      currentURL = location.href;
      var target = QFSites.redirect(config.site, currentURL, before, { hideHome: config.hideHome, inPage: true });
      if (target) { location.replace(target); return; }
    }
    if (showsFeed()) { location.replace(location.origin + QFSites.SITES[config.site].front); return; }
    applyCSS();
    hideAdultItems();
    holdStill();
  }

  // Catch taps on blocked links before the page reacts to them.
  function onClick(event) {
    var link = event.target.closest && event.target.closest('a[href]');
    if (!link) return;
    var target = QFSites.redirect(config.site, link.href, location.href, { hideHome: config.hideHome, tapped: true, inPage: true });
    if (!target) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    location.assign(target);
  }

  // A shared video opens alone: stop the swipe that would load the next one.
  // Comments and other panels on top of it still scroll.
  // This works in two ways. Some sites move videos with their own touch code, so
  // the page doesn't get to see the swipe. Others use a scrolling box, so that
  // box is held still.

  function scrolls(e) {
    return e.scrollHeight > e.clientHeight + 1 && /auto|scroll/.test(getComputedStyle(e).overflowY);
  }
  function snaps(e) { return /^(y|both|block)/.test(getComputedStyle(e).scrollSnapType); }

  // The video being watched, as opposed to a small preview in a chat.
  function watchedVideo() {
    var videos = document.querySelectorAll('video');
    for (var i = 0; i < videos.length; i++) {
      var r = videos[i].getBoundingClientRect();
      var middle = window.innerHeight / 2;
      if (r.width < window.innerWidth * 0.75 || r.top > middle || r.bottom < middle) continue;
      if (r.height >= window.innerHeight * 0.5) return videos[i];
      // A wide video is short, but its box still snaps from one to the next.
      for (var e = videos[i].parentElement; e; e = e.parentElement) if (snaps(e)) return videos[i];
    }
    return null;
  }

  // 'always' on a video's own page, 'video' where one can open on top of the
  // page (such as a chat), or '' where swiping is fine.
  function lockMode() {
    var site = QFSites.SITES[config.site];
    var mode = site && site.lockSwipe ? site.lockSwipe(location.pathname) : '';
    return mode === 'video' && !watchedVideo() ? '' : mode;
  }

  // A box of videos, or of full-screen covers whose videos haven't loaded yet.
  function isVideoFeed(box) {
    if (snaps(box) || box.querySelector('video')) return true;
    return Array.prototype.some.call(box.querySelectorAll('img'), function (img) {
      return img.getBoundingClientRect().height >= window.innerHeight * 0.75;
    });
  }

  function shouldLock(target) {
    if (!lockMode()) return false;
    for (var e = target; e && e.nodeType === 1 && e !== document.body; e = e.parentElement) {
      if (scrolls(e) && !isVideoFeed(e)) return false;
    }
    return true;
  }

  function holdStill() {
    var video = lockMode() ? watchedVideo() : null;
    document.querySelectorAll('[data-qf-still]').forEach(function (e) {
      if (!video || !e.contains(video)) e.removeAttribute('data-qf-still');
    });
    for (var e = video && video.parentElement; e; e = e.parentElement) {
      if (scrolls(e)) e.setAttribute('data-qf-still', '');
    }
  }

  var swipeLocked = null; // null until the first move of each touch decides

  function onTouch(event) {
    if (event.type === 'pointerdown' || (event.type === 'touchstart' && event.touches && event.touches.length === 1)) {
      swipeLocked = null;
      holdStill();
      return;
    }
    if (/move/.test(event.type) && swipeLocked === null) swipeLocked = shouldLock(event.target);
    if (!swipeLocked) return;
    if (event.cancelable) event.preventDefault();
    event.stopImmediatePropagation();
  }

  window.addEventListener('click', onClick, true);
  // Each finger movement arrives as a pointer event and as a touch event.
  ['pointerdown', 'touchstart', 'pointermove', 'pointerup', 'touchmove', 'touchend'].forEach(function (type) {
    window.addEventListener(type, onTouch, { capture: true, passive: false });
  });
  window.addEventListener('popstate', check, true);
  window.addEventListener('hashchange', check, true);
  setInterval(check, 250);
  applyCSS();

  QFSites.configure = function (next) { config = next; applyCSS(); };
})();
