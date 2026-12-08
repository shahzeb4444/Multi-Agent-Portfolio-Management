import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Injects a `<style>` element into every shadow root that Flutter Web creates
/// for its accessibility semantics tree.
///
/// Flutter Web (CanvasKit) renders its UI onto a WebGL canvas and places an
/// HTML accessibility overlay (`flt-semantics`) on top. The browser treats
/// interactive semantics nodes as `<a>` anchor elements and applies its default
/// link style: yellow/blue colour + `text-decoration: underline`. Because these
/// nodes live inside a shadow root, ordinary page CSS cannot reach them.
///
/// This function:
///   1. Runs immediately in case `flt-glass-pane` is already in the DOM.
///   2. Installs a MutationObserver so any shadow roots added lazily by Flutter
///      also get the fix applied.
void injectFlutterWebStyles() {
  const css = '''
    *, *::before, *::after {
      outline: none !important;
      -webkit-tap-highlight-color: transparent !important;
    }
    a, a:link, a:visited, a:hover, a:active, a:focus {
      text-decoration: none !important;
      color: inherit !important;
    }
    flt-semantics,
    flt-semantics-container,
    flt-semantics-placeholder,
    [tabindex],
    span, p, div {
      text-decoration: none !important;
      color: inherit !important;
    }
  ''';

  void injectIntoElement(web.Element el) {
    final shadow = el.shadowRoot;
    if (shadow == null) return;
    // Skip if we already injected to avoid duplicate style tags.
    if (shadow.querySelector('#mizan-no-underline') != null) return;
    final style = web.document.createElement('style') as web.HTMLStyleElement;
    style.id = 'mizan-no-underline';
    style.textContent = css;
    shadow.appendChild(style);
  }

  void scanAndFix() {
    final panes = web.document.querySelectorAll('flt-glass-pane');
    for (var i = 0; i < panes.length; i++) {
      injectIntoElement(panes.item(i)! as web.Element);
    }
  }

  // Run immediately in case flt-glass-pane is already in the DOM.
  scanAndFix();

  // Also observe for future additions (Flutter may add the pane lazily).
  final observer = web.MutationObserver(
    (JSArray<web.MutationRecord> _, web.MutationObserver obs) {
      scanAndFix();
    }.toJS,
  );
  observer.observe(
    web.document.body!,
    web.MutationObserverInit(childList: true, subtree: true),
  );
}

/// Opens an external URL in a new browser tab.
void openExternalUrl(String url) {
  web.window.open(url, '_blank');
}
