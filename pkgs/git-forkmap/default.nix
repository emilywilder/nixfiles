{
  lib,
  src,
  buildPythonApplication,
  uv-build,
  gitpython,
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

  build-system = [ uv-build ];

  # nixpkgs' graphviz package already points at its own `dot`
  dependencies = [
    gitpython
    graphviz
  ];

  pythonImportsCheck = [ "git_forkmap" ];

  meta = {
    inherit (project) description;
    homepage = "https://github.com/emilywilder/git-forkmap";
    license = lib.licenses.mit;
    mainProgram = "git-forkmap";
  };
}
