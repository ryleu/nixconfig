# what a fleet works out to, for the modules on each side to read
{ lib }:
fleet: rec {
  # every site the fleet knows about, each with the crowns it is on:
  # name -> [ { name, crown, address, description, icon, exposed, shared } ]
  sites = lib.groupBy (site: site.name) (
    lib.concatLists (
      lib.mapAttrsToList (
        crown: settings:
        lib.mapAttrsToList (
          name: site:
          site
          // {
            inherit name crown;
            inherit (settings) address;
          }
        ) settings.sites
      ) fleet.crowns
    )
  );

  # the sites a vine may reach, each with the crowns that expose it
  exposed = lib.filterAttrs (_: at: at != [ ]) (
    lib.mapAttrs (_: lib.filter (site: site.exposed)) sites
  );

  # sites on more than one crown without every one of them marking the site
  # as shared, each as a line to stop the build with. two services that only
  # happen to have the same name would otherwise be treated as one, with
  # connections spread over both
  unshared = lib.mapAttrsToList (
    name: at:
    "kudzu: ${
      lib.concatMapStringsSep " and " (site: site.crown) at
    } each have a site called '${name}'. if it is one service on several crowns, mark it `shared` on all of them (missing on ${
      lib.concatMapStringsSep ", " (site: site.crown) (lib.filter (site: !site.shared) at)
    }). if not, rename one"
  ) (lib.filterAttrs (_: at: lib.length at > 1 && lib.any (site: !site.shared) at) sites);

  # every vine and crown refuses to build while `unshared` has anything
  # in it
  assertions = map (message: {
    assertion = false;
    inherit message;
  }) unshared;
}
