// what someone sees at <site>.<domain> from a device that is not using a
// kudzu runner for dns. cloudflare answers every name under the domain that has
// no record of its own with this. a device that does use a runner never gets
// here: the runner answers the name itself
//
// put in place by kudzu-help-deploy

const escape = (text) =>
  text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

const page = (host) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(host)} is not reachable from here</title>
<style>
  :root { color-scheme: light dark; --dim: #666; --line: #ccc; }
  @media (prefers-color-scheme: dark) { :root { --dim: #aaa; --line: #444; } }
  body { font: 16px/1.5 system-ui, sans-serif; max-width: 36rem; margin: 2rem auto; padding: 0 1rem; }
  h1 { font-size: 1.4rem; }
  .dim { color: var(--dim); }
  li { margin: .6rem 0; }
  a { font-weight: 600; }
</style>
</head>
<body>
<h1>${escape(host)} is not reachable from here</h1>
<p>This name only works on a network that has a kudzu runner, from a device
that uses the runner as its DNS server.</p>
<ol>
  <li>Open <a href="http://kudzu.local/">kudzu.local</a>. If it loads, this
  network has a runner, and the page lists what it shares and how to set this
  device up.</li>
  <li>If it does not load, this network has no runner, or this device cannot
  see it. Turning off a VPN, Private DNS or iCloud Private Relay can help.</li>
</ol>
<p class="dim">Then come back to
<a href="https://${escape(host)}/">${escape(host)}</a>.</p>
</body>
</html>
`;

export default {
  fetch(request) {
    const { hostname } = new URL(request.url);
    return new Response(page(hostname), {
      // not a success, so programs that are not browsers see a failure
      status: 503,
      headers: {
        "content-type": "text/html; charset=utf-8",
        "cache-control": "no-store",
      },
    });
  },
};
