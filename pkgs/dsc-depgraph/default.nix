{
  lib,
  src,
  buildPythonApplication,
  hatchling,
  pyyaml,
  graphviz,
}:

let
  project = (lib.importTOML "${src}/pyproject.toml").project;
in
buildPythonApplication {
  pname = project.name;
  inherit (project) version;
  inherit src;
  pyproject = true;

  build-system = [ hatchling ];

  # nixpkgs' graphviz package already points at its own `dot`
  dependencies = [
    pyyaml
    graphviz
  ];

  pythonImportsCheck = [ "dsc_depgraph" ];

  meta = {
    inherit (project) description;
    homepage = "https://github.com/emilywilder/dsc-depgraph";
    license = lib.licenses.mit;
    mainProgram = "dsc-depgraph";
  };
}
