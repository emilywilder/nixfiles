{
  inputs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    (inputs.self + /modules/distributions/nixos)
    (inputs.self + /modules/platforms/vm)
    (inputs.self + /modules/distributions/nixos/cosmic)
    (inputs.self + /modules/distributions/nixos/1password)
  ];

  my.username = "emily";
  my.home.config = ./home.nix;
  my.openssh.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJMDk7MyQ+p48rILdmYb9A1VJwvpHrRgJReLpT0LnND5"
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDC2JyzMZlC6+jwyecONsxt7yTN9cr4wRx3U9Jbcc0Zx8RgIrmoTCAsaYReeVYDyWOeEhrieUWcj17klRQqoDb36rV3CzbyLO4ERbbjpTbWLQVO55VdZfy41Q2iIdSiiNflDLQE6Ijw+BWPXnxWtD8WG1DlW5j4EThzs4R4k6ViDjnnZ0ZjpkiUM2KEbe8GYYxMtuAPakxd7X3dBxH8w136btKrqGsYeisd8aOnPizTipodNGbQykZi7Gjq7DmsUFc/m4enlQv/+0qcOg/7eD/5jeIGtjPqQeHdUllQPe0X5zQM9ZwQFwpIDHljBsdk3aSeEjc4Hn8tTCyzaGFs5RRgVmfarqV84MbXKlkiMsGkZGyeK0B0HYYAv29e7pZocT/U1j50T5YJ99o9oZKFeNAiugkKgFRuJGcwHv2lNOhYmk1IOJBa91VuxslhztnDZk+xO5RUOuQH1E+4nuZ8LOgfksv0TuPEhqytivIBQXeiF46w1UYh90piVF6HFfA264HBIPeGPow787tBjwpLHOjubo3YrMt7XNB4zsy/ZHBQPnKFKGJvQSg/sXSNprx3MhnfAaj4sFgONndXXAitKE/a4iIOMZoAziABQiOJL1D2aQobkSNPrVsUDDhHhC3ifC4Bc/iKGrMyTdLLtlRbEWm92uQs47SZGnfc48aqoLmUvw== homelab-athena"
  ];

  # Clipboard sharing
  services.spice-vdagentd.enable = true;

  # Time syncing and scripting
  services.qemuGuest.enable = true;

  # VirtFS alternative for directory sharing
  services.spice-webdavd.enable = true;

  # mDNS support
  services.avahi.nssmdns4 = true;

  boot.tmp.cleanOnBoot = true;

  networking.hostName = "athena-nixos";

  # Don't sleep
  systemd.sleep.settings.Sleep = {
    AllowSuspend = false;
    AllowHibernation = false;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
};

  system.stateVersion = "24.11"; # Did you read the comment?
}
