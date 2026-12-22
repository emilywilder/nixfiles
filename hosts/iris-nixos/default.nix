{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    (inputs.self + /modules/distributions/nixos)
    (inputs.self + /modules/platforms/wsl)
    (inputs.self + /modules/distributions/nixos/gnome)
  ];

  my.username = "emily";
  my.home.config = ./home.nix;
  my.openssh = {
    keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJMDk7MyQ+p48rILdmYb9A1VJwvpHrRgJReLpT0LnND5"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDC2JyzMZlC6+jwyecONsxt7yTN9cr4wRx3U9Jbcc0Zx8RgIrmoTCAsaYReeVYDyWOeEhrieUWcj17klRQqoDb36rV3CzbyLO4ERbbjpTbWLQVO55VdZfy41Q2iIdSiiNflDLQE6Ijw+BWPXnxWtD8WG1DlW5j4EThzs4R4k6ViDjnnZ0ZjpkiUM2KEbe8GYYxMtuAPakxd7X3dBxH8w136btKrqGsYeisd8aOnPizTipodNGbQykZi7Gjq7DmsUFc/m4enlQv/+0qcOg/7eD/5jeIGtjPqQeHdUllQPe0X5zQM9ZwQFwpIDHljBsdk3aSeEjc4Hn8tTCyzaGFs5RRgVmfarqV84MbXKlkiMsGkZGyeK0B0HYYAv29e7pZocT/U1j50T5YJ99o9oZKFeNAiugkKgFRuJGcwHv2lNOhYmk1IOJBa91VuxslhztnDZk+xO5RUOuQH1E+4nuZ8LOgfksv0TuPEhqytivIBQXeiF46w1UYh90piVF6HFfA264HBIPeGPow787tBjwpLHOjubo3YrMt7XNB4zsy/ZHBQPnKFKGJvQSg/sXSNprx3MhnfAaj4sFgONndXXAitKE/a4iIOMZoAziABQiOJL1D2aQobkSNPrVsUDDhHhC3ifC4Bc/iKGrMyTdLLtlRbEWm92uQs47SZGnfc48aqoLmUvw== homelab-athena"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQCtrUo35aSGKwVkaDrGGyUy4scnpZEB1+GxixDg3fv9JejfRe2XxbUx3ORKz6HYAa7SZ83p6ZYXFuldo1eyEr1kTKYI5MQycRz0i6/nRrEu39Neg0HOl212uM5j/2LlKK5T8IQS7O+CZwNHH7Ir9/SPi7KPbcCRlvyTp0mOshv21ffWpOLU03GS/MGplonUGgHjrgljF3qQhQ/s2Helfnh4O7ClZfLp6xJyhJ+P04zgppX4RPXt9/zo69EMuIWW8g/p0cwcsJ+3bxC1JOYFZfqjG3xYdjiwor/5RiFiS9ApnV1m0T8rb72Dq4lPb/jEhHhU8vBf23dmSKxAGQ0O/JOwLEGHL65Q7wUjmJbHIa/oONY3da7zbZFu47tGId+ZV04HmriYKUvCqCmDcJ/R8rxG1ceha8sYf5ufWtAT8V4IQQDxMF0VP5pt031iBByXTjeuLW0YIw684aqR6tM5S055eiR3C3mT3FE/PNlekQ998izaXBfL75mIyN3k4qsGNjGd4NtEVDvsGjZhDuwY2JNzsh1Drqc563ML9v7uDZ/E7I/ixR7bvId3JCPzkgcKF3FSslRWJmpB6fFwVYAH9BjJal65/NGm3/9EhqZfBKY7GUmfKw2taXFpO3RsEqXIZ+Z3WzWPDiRqg+woF80iEy8rC9HeisPdCFLCYNtszMmTJQ== homelab-iris"
    ];
    ports = [ 2122 ];
  };

  networking.hostName = "iris-nixos";

  system.stateVersion = "24.11"; # Did you read the comment?
}
