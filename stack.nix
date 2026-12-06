{ pkgs, ... }:

# Actual Budget's server from nixpkgs' module, with its SQLite files.
#
# The module runs it with DynamicUser, so its data is in
# /var/lib/private/actual (/var/lib/actual is a link to it):
# server-files/account.sqlite holds the users, sessions and sign-in
# settings, and user-files/ holds each budget as a file-*.blob and a
# group-*.sqlite of its sync changes.

let
  dataDir = "/var/lib/private/actual";
  dumpDir = "/var/backup/actual";
  port = 5006;

  # A copy of every SQLite file, made with SQLite's backup API, so a backup
  # never holds a database caught halfway through a write.
  dumpDb = pkgs.writeShellScript "actual-dump" ''
    set -eu
    install -d -m 0700 ${dumpDir}
    if [ ! -d ${dataDir} ]; then
      echo "no data yet"
      exit 0
    fi
    rm -rf ${dumpDir}/new
    cd ${dataDir}
    find . -name '*.sqlite' -type f | while read -r db; do
      install -d -m 0700 "${dumpDir}/new/$(dirname "$db")"
      ${pkgs.sqlite}/bin/sqlite3 "$db" ".backup '${dumpDir}/new/$db'"
    done
    install -d -m 0700 ${dumpDir}/new
    rm -rf ${dumpDir}/old
    if [ -d ${dumpDir}/current ]; then mv ${dumpDir}/current ${dumpDir}/old; fi
    mv ${dumpDir}/new ${dumpDir}/current
    rm -rf ${dumpDir}/old
  '';

  # Sign-in through an OIDC provider, when OIDC_ISSUER_URL, OIDC_CLIENT_ID
  # and OIDC_CLIENT_SECRET are set. Actual reads these at start and saves
  # them in account.sqlite. Runs as root ("+"), since /run/secrets is root's.
  oidcEnv = pkgs.writeShellScript "actual-oidc-env" ''
    set -eu
    value() { if [ -s "/run/secrets/$1" ]; then cat "/run/secrets/$1"; fi; }
    env=/run/actual/oidc.env
    secret=/run/actual/oidc-client-secret
    rm -f "$env" "$secret"
    touch "$env"
    issuer=$(value OIDC_ISSUER_URL)
    client=$(value OIDC_CLIENT_ID)
    domain=$(value HOMELAB_DOMAIN)
    if [ -z "$issuer" ] || [ -z "$client" ] || [ ! -s /run/secrets/OIDC_CLIENT_SECRET ]; then
      exit 0
    fi
    install -m 0400 -o "$(stat -c %u /run/actual)" /run/secrets/OIDC_CLIENT_SECRET "$secret"
    {
      echo "ACTUAL_OPENID_DISCOVERY_URL=\"$issuer\""
      echo "ACTUAL_OPENID_CLIENT_ID=\"$client\""
      echo "ACTUAL_OPENID_CLIENT_SECRET_FILE=$secret"
      echo "ACTUAL_OPENID_SERVER_HOSTNAME=https://budget.$domain"
    } > "$env"
  '';
in
{
  services.actual = {
    enable = true;
    settings = {
      # Caddy and the health probe reach it on the stack's address.
      hostname = "0.0.0.0";
      inherit port;
    };
  };

  systemd.services.actual.serviceConfig = {
    ExecStartPre = [ "+${oidcEnv}" ];
    EnvironmentFile = [ "-/run/actual/oidc.env" ];
  };

  systemd.services.actual-dump = {
    description = "Copy Actual's databases for a backup";
    path = [ pkgs.coreutils pkgs.findutils ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = dumpDb;
    };
  };

  environment.systemPackages = [ pkgs.sqlite ];
}
