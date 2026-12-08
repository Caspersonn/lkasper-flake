{ inputs, ... }: {
  flake.modules.nixos.secrets = { config, lib, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ age ];

    age.secrets = let
      keyconf = keyname: {
        file = "${inputs.secrets}/${keyname}.age";
        path = "/tmp/${keyname}";
        owner = "casper";
        group = "users";
        mode = "600";
      };

      keyconf_root = keyname: {
        file = "${inputs.secrets}/${keyname}.age";
        path = "/tmp/${keyname}";
        owner = "root";
        group = "root";
        mode = "600";
      };

      home-manager = keyname: service: cfgtype: {
        file = "${inputs.secrets}/${keyname}.age";
        path = "/home/casper/.config/${service}/config.${cfgtype}";
        owner = "casper";
        group = "users";
        mode = "600";
      };
    in {
      avante-bedrock = keyconf "avante-bedrock";
      avante-openai = keyconf "avante-openai";
      google-bedrock = keyconf "google-bedrock";
      google-engine-bedrock = keyconf "google-engine-bedrock";
      mqtt-zigbee2mqtt-password =  keyconf "mqtt-zigbee2mqtt-password";
      mqtt-homeassistant-password = keyconf "mqtt-homeassistant-password";
      zigbee2mqtt-env = keyconf "zigbee2mqtt-env";
      aiostreams_env = keyconf_root "aiostreams-env";
      openvpn-improvement-it-login = keyconf "openvpn-improvement-it-login";
      opencode-go-api-key = keyconf "opencode-go-api-key";
      linny-mcp-opencode = keyconf "linny-mcp-tokens";
      jira-api-token = keyconf "jira-api-token";
      jira-api-token-postnl = keyconf "jira-api-token-postnl";
      sollty-config = home-manager "soltty-config" "soltty" "json";
      jiratui-config = home-manager "jiratui-config" "jiratui" "yaml";
      #spotify = keyconf "spotify";
    };
  };
}
