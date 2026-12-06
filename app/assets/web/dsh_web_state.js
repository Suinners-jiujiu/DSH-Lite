// Reports the main conversation rendered by DSH Web. Its persisted selection
// can belong to a prior host or a requested session the page failed to open.
(function installDshAppState(documentId) {
  var prior = window.__dshAppState;
  if (prior && prior.document === documentId) return;
  if (prior) prior.observer.disconnect();

  function current() {
    var body = document.querySelector('[data-slot="main.conversation"] [data-conversation-content]');
    if (!body) return undefined; // Still loading, or a different panel covers the conversation.
    var id = body.getAttribute('data-conversation-session');
    if (id) return id;
    // The official client renders its unbound new-chat composer in hero phase.
    return body.getAttribute('data-content-phase') === 'hero' ? null : undefined;
  }

  var reported;
  function report() {
    var id = current();
    if (id === undefined || id === reported) return;
    reported = id;
    if (window.DshAppState) window.DshAppState.postMessage(JSON.stringify({ document: documentId, session: id }));
  }

  var observer = new MutationObserver(report);
  observer.observe(document.documentElement, {
    childList: true, subtree: true, attributes: true,
    attributeFilter: ['data-conversation-session', 'data-content-phase'],
  });
  window.__dshAppState = { session: current, document: documentId, observer: observer };
  report();
})
