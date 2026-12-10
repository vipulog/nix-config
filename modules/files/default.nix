{
  config,
  inputs,
  lib,
  ...
}: let
  sectionType = lib.types.submodule {
    options = {
      order = lib.mkOption {
        type = lib.types.int;
        default = 1000;
        description = "Sort order among sibling sections.";
      };

      title = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Heading text; markdown level matches nesting depth.";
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

  stripTrailingNewlines = s:
    if lib.hasSuffix "\n" s
    then stripTrailingNewlines (lib.removeSuffix "\n" s)
    else s;

  renderSection = depth: sec: let
    hashes = lib.concatStrings (lib.replicate depth "#");
    heading = lib.optional (sec.title != null) "${hashes} ${sec.title}";
    body = lib.optional (sec.text != null) (stripTrailingNewlines sec.text);

    childNames = let
      compareSections = a: b: let
        sa = sec.sections.${a};
        sb = sec.sections.${b};
      in
        if sa.order != sb.order
        then sa.order < sb.order
        else a < b;
    in
      lib.pipe sec.sections [
        builtins.attrNames
        (builtins.sort compareSections)
      ];

    children = lib.pipe childNames [
      (map (name: renderSection (depth + 1) sec.sections.${name}))
    ];

    parts = lib.pipe (heading ++ body ++ children) [
      (lib.filter (p: p != ""))
    ];
  in
    lib.concatStringsSep "\n\n" parts;

  rendered = renderSection 1 config.readme;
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
          lib.optionalString
          (rendered != "")
          "${rendered}\n";
      };
    };
  };
}
