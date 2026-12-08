// CubeMeet LiveView bootstrap — plain script using the self-hosted UMD builds
// shipped from the installed phoenix / phoenix_live_view packages (no Node
// build chain). Nothing app-specific happens here beyond connecting.
(function () {
  "use strict";

  var csrfToken =
    document.querySelector("meta[name='csrf-token']") &&
    document.querySelector("meta[name='csrf-token']").getAttribute("content");

  var liveSocket = new LiveView.LiveSocket("/live", Phoenix.Socket, {
    params: { _csrf_token: csrfToken },
  });

  liveSocket.connect();
  window.liveSocket = liveSocket;
})();
