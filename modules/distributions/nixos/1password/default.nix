{ config, ... }:
{
  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [ config.my.username ];
  };

  # COSMIC turns this agent on by default; 1Password is the SSH agent here
  services.gnome.gcr-ssh-agent.enable = false;
}
