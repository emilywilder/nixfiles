{ ... }:
{
  launchd.daemons.nas-automount = {
    script = ''
      /bin/mkdir -p /System/Volumes/Data/emily.home.arpa
      if ! /usr/bin/grep -q '^/System/Volumes/Data/emily.home.arpa[[:space:]]' /etc/auto_master; then
        echo '/System/Volumes/Data/emily.home.arpa  -hosts  -nosuid,vers=3,locallocks' >> /etc/auto_master
      fi
      /usr/sbin/automount -c
    '';
    serviceConfig = {
      RunAtLoad = true;
      StandardErrorPath = "/var/log/nas-automount.log";
    };
  };
}
