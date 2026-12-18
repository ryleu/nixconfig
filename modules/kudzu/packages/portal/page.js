// fills in the kudzu.local page.
//
// config.json, fixed when the runner is built:
//   { runner, domain, checkUrl, dashboardUrl,
//     sites: [{ name, description, url, shortUrl }] }
// url has the runner in it and works on any network the runner is plugged
// into. shortUrl only works on a device that uses the runner for dns, or one
// on the tailnet.
//
// status.json, what the runner last found on this network:
//   { address, rebind: "ok" | "stale" | "blocked" | "unknown", dns }
// dns is whether the network hands the runner out as its dns server.

const byId = (id) => document.getElementById(id);

const json = (url) =>
  fetch(url, { cache: "no-store" })
    .then((response) => response.json())
    .catch(() => null);

// what the runner's own check of this network means for the links
const links = {
  ok: ["ok", "The links below work on this network."],
  stale: ["dim", "This runner's address just changed. The links below should work again within a few minutes."],
  blocked: ["bad", "This network's DNS is blocking the links below."],
  unknown: ["dim", "This runner could not check whether the links below work on this network."],
};

function list(sites, short) {
  byId("none").hidden = sites.length > 0;
  byId("sites").replaceChildren(
    ...sites.map((site) => {
      const url = short && site.shortUrl ? site.shortUrl : site.url;

      const link = document.createElement("a");
      link.href = url;
      link.textContent = site.name;

      const item = document.createElement("li");
      item.append(link);
      for (const [text, dim] of [[site.description, false], [url, true]]) {
        if (!text) continue;
        const line = document.createElement("span");
        line.textContent = text;
        if (dim) line.className = "dim";
        item.append(line);
      }
      return item;
    }),
  );
}

// whether the short names work on the device showing this page. the check
// name only loads where they do: on a device that asks the runner for names,
// or one that is on the tailnet
async function shortNamesWork(checkUrl) {
  if (!checkUrl) return false;
  try {
    const response = await fetch(checkUrl, { cache: "no-store", signal: AbortSignal.timeout(4000) });
    return (await response.text()).startsWith("kudzu-dns-ok");
  } catch {
    return false;
  }
}

function say(kind, text) {
  byId("status").className = kind;
  byId("status").textContent = text;
}

async function show() {
  const config = await json("config.json");
  if (!config) return say("bad", "This runner's page is missing its settings.");

  byId("runner").textContent = config.runner;
  document.title = `kudzu: ${config.runner}`;
  list(config.sites, false);

  const [status, short] = await Promise.all([json("status.json"), shortNamesWork(config.checkUrl)]);

  if (short) {
    list(config.sites, true);
    say("ok", "The short names below work on this device.");
    if (config.dashboardUrl) {
      byId("dashboard").querySelector("a").href = config.dashboardUrl;
      byId("dashboard").hidden = false;
    }
    return;
  }

  if (!status) return say("dim", "This runner has not checked this network yet.");
  say(...(links[status.rebind] || links.unknown));

  if (!config.checkUrl) return;
  byId("setup").hidden = false;
  byId("setup").textContent = status.dns
    ? "This network hands out this runner as its DNS server, but this device is not using it. " +
      "Private DNS, a VPN or iCloud Private Relay on the device will do that."
    : `For short names like amp.${config.domain}, set the DNS server to ${status.address}: ` +
      "on the router for every device here, or on this device alone. " +
      "Give the runner a fixed address on the router first.";
}

show();
