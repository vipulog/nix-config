{lib, ...}: let
  applyOverrides = defaults: overrides:
    lib.pipe overrides [
      (lib.filterAttrs (_: v: v != null))
      (lib.mergeAttrs defaults)
    ];

  isUnanchored = pattern:
    lib.all (p: !(lib.hasPrefix p pattern)) ["/" "**/"];

  scopePattern = recursive: pattern:
    if recursive && isUnanchored pattern
    then "**/${pattern}"
    else pattern;

  prefixDeletable = deletable: pattern:
    if deletable
    then "(?d)${pattern}"
    else pattern;

  formatPattern = groupOpts: pattern:
    lib.pipe pattern [
      (scopePattern groupOpts.recursive)
      (prefixDeletable groupOpts.deletable)
    ];

  patternsForGroup = {
    pd,
    cfg,
  }: groupName: let
    overrides = cfg.excludeGroups.${groupName} or {};
    groupOpts = applyOverrides cfg.excludeGroupDefaults overrides;
  in
    map (formatPattern groupOpts) pd.excludeGroups.${groupName}.patterns;

  isHubEdge = {
    device,
    hubs,
  }: other:
    lib.any (d: builtins.elem d hubs) [device other];

  isExtraLink = {
    device,
    extraLinks,
  }: other:
    lib.any (pair: builtins.elem pair extraLinks) [
      [device other]
      [other device]
    ];

  mkPeerDevice = peer: {
    ${peer.name}.id = lib.mkDefault peer.id;
  };
in rec {
  datasetsForDevice = knownDatasets: dev: let
    base =
      if dev.datasets == null
      then knownDatasets
      else dev.datasets;
  in
    lib.subtractLists dev.excludeDatasets base;

  ignorePatternsForDataset = {
    pd,
    cfg,
    dsName,
    ds,
  }: let
    extra = (cfg.folders.${dsName} or {}).extraIgnorePatterns or [];
  in
    lib.pipe ds.excludeGroups [
      (lib.concatMap (patternsForGroup {inherit pd cfg;}))
      (patterns: lib.concatLists [patterns extra])
      lib.unique
    ];

  connectedPeers = {
    device,
    hubs,
    extraLinks,
    knownDevices,
  }: let
    hasEdge = other:
      lib.any (fn: fn other) [
        (isHubEdge {inherit device hubs;})
        (isExtraLink {inherit device extraLinks;})
      ];
  in
    lib.pipe knownDevices [
      (lib.remove device)
      (lib.filter hasEdge)
    ];

  peersForDataset = {
    knownDatasets,
    devices,
    peers,
    dsName,
  }: let
    hasDataset = peer: let
      peerDatasets = datasetsForDevice knownDatasets devices.${peer};
    in
      builtins.elem dsName peerDatasets;
  in
    lib.filter hasDataset peers;

  mkFolder = {
    pd,
    cfg,
    peers,
  }: dsName: let
    ds = pd.datasets.${dsName};
    overrides = cfg.folders.${dsName} or {};
    folderOpts = applyOverrides cfg.folderDefaults overrides;
    patterns = ignorePatternsForDataset {inherit pd cfg dsName ds;};
    fsWatcherDelayS = folderOpts.fsWatcherDelayS or null;

    folderDevices = peersForDataset {
      inherit peers dsName;
      knownDatasets = builtins.attrNames pd.datasets;
      inherit (cfg) devices;
    };
  in
    lib.nameValuePair ds.dir (
      lib.mergeAttrsList [
        {
          id = dsName;
          inherit (ds) path;
          devices = folderDevices;
          inherit (folderOpts) ignorePerms versioning;
        }

        (lib.optionalAttrs (patterns != []) {
          ignorePatterns = patterns;
        })

        (lib.optionalAttrs (fsWatcherDelayS != null) {
          inherit fsWatcherDelayS;
        })
      ]
    );

  mkPeerDevices = allowedPeers: peers:
    lib.pipe peers [
      (
        if allowedPeers == null
        then lib.id
        else builtins.filter (p: builtins.elem p.name allowedPeers)
      )
      (map mkPeerDevice)
      lib.mkMerge
    ];
}
