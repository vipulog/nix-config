{
  config,
  inputs,
  lib,
  ...
}: let
  sectionType = lib.types.submodule {
    options = {
      title = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Heading text.";
      };

      text = lib.mkOption {
        type = lib.types.nullOr lib.types.lines;
        default = null;
        description = "Section body content.";
      };

      sections = lib.mkOption {
        type = lib.types.attrsOf sectionType;
        default = {};
        description = "Nested subsections.";
      };
    };
  };

  readmeLayout = [
    "structure"
    {
      den = [
        "entities"
        "routing"
        "channel"
        "deploy"
        "ephemeral-host"
        "nixpkgs-overlays"
        "nix-substituters"
        "identities"
        "syncthing-peers"
        "secrets"
        "personal-data"
        "recipes"
      ];
    }
    {
      development = [
        "checks"
        "commands"
      ];
    }
  ];

  fail = msg: throw "readmeLayout: ${msg}";
  join = lib.concatStringsSep ", ";
  mkEntry = name: children: {inherit name children;};

  parseAttrsEntry = entry: let
    keys = builtins.attrNames entry;
    name = builtins.head keys;
    children = entry.${name};
  in
    if builtins.length keys != 1
    then fail "expected 1 key, got: ${join keys}"
    else if !(builtins.isList children)
    then fail "children of '${name}' must be a list"
    else mkEntry name children;

  parseLayoutEntry = entry:
    if builtins.isString entry
    then mkEntry entry []
    else if builtins.isAttrs entry
    then parseAttrsEntry entry
    else fail "entry must be a string or single-key attrset";

  resolveEntries = path: layoutEntries: sections: let
    entries = map parseLayoutEntry layoutEntries;
    ordered = map (e: e.name) entries;
    actual = builtins.attrNames sections;
    missing = lib.subtractLists ordered actual;
    unknown = lib.subtractLists actual ordered;
  in
    if ordered != lib.unique ordered
    then fail "duplicate section in '${path}'"
    else if missing != []
    then fail "'${path}' missing sections: ${join missing}"
    else if unknown != []
    then fail "'${path}' unknown sections: ${join unknown}"
    else entries;

  stripTrailingNewlines = s:
    if lib.hasSuffix "\n" s
    then stripTrailingNewlines (lib.removeSuffix "\n" s)
    else s;

  renderSection = path: depth: layoutEntries: sec: let
    hashes = lib.concatStrings (lib.replicate depth "#");
    heading = lib.optional (sec.title != null) "${hashes} ${sec.title}";
    body = lib.optional (sec.text != null) (stripTrailingNewlines sec.text);

    renderChild = e:
      renderSection
      "${path}.${e.name}"
      (depth + 1)
      e.children
      sec.sections.${e.name};

    entries = resolveEntries path layoutEntries sec.sections;
    children = map renderChild entries;
    parts = lib.filter (p: p != "") (heading ++ body ++ children);
  in
    lib.concatStringsSep "\n\n" parts;

  rendered = renderSection "readme" 1 readmeLayout config.readme;
in {
  imports = [(inputs.files + "/flake-module.nix")];

  options.readme = lib.mkOption {
    type = sectionType;
    default = {};
    description = "Generated README.md document tree.";
  };

  config = {
    flake-file.inputs = {
      files = {
        url = "github:mightyiam/files";
        flake = false;
      };
    };

    perSystem = {
      files = {
        writer.app = true;

        file."README.md".text =
          lib.optionalString (rendered != "") "${rendered}\n";
      };
    };
  };
}
