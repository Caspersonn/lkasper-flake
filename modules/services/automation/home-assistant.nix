{ inputs, ... }: {
  flake.modules.nixos.home-assistant =
    {
      pkgs,
      unstable,
      config,
      ...
    }:
    let
      mapDashboardYaml = (pkgs.formats.yaml { }).generate "map.yaml" { type = "map"; };

      # Sonoff ZBDongle-P (TI CC2652P, Z-Stack firmware) -> Zigbee2MQTT
      zigbeeDongle = "/dev/serial/by-id/usb-ITead_Sonoff_Zigbee_3.0_USB_Dongle_Plus_0edbe6e0009eef11a7f6cba661ce3355-if00-port0";
      # Sonoff Dongle Plus MG24 (EFR32MG24, OpenThread RCP firmware) -> Thread border router
      threadDongle = "/dev/serial/by-id/usb-SONOFF_SONOFF_Dongle_Plus_MG24_5256aab514a1ef118a5fa1a361ce3355-if00-port0";

      bilresaEvent = ep: "event.bilresa_scroll_wheel_button_${toString ep}";
      bilresaWheelUp = map bilresaEvent [ 1 4 7 ];
      bilresaWheelDown = map bilresaEvent [ 2 5 8 ];
      bilresaWheelButton = map bilresaEvent [ 3 6 9 ];
      wheelStepPct = 5;
      dubbelkiselLight = "light.dubbelkisel_30w";

      bathroomOccupancy = "binary_sensor.bathroom_motion_sensor_occupancy";
      bathroomLight = "switch.bathroom_light";
      # Light turns off after this long without occupancy
      bathroomOffDelay = "00:00:30";

      # SONOFF TRVZB valves take their control temperature from an external sensor
      # pushed through `external_temperature_input` (Z2M syncs that itself).
      bedroomSensorTemp = "sensor.bathroom_temperature_and_humidity_temperature";
      radiatorValves = [
        "living_room_radiator_valve"
        "bedroom_radiator_valve"
      ];
      valveSensorSource = map (v: "select.${v}_temperature_sensor") radiatorValves;
      valveExternalTemp = map (v: "number.${v}_external_temperature") radiatorValves;
    in
    {
      networking.firewall.allowedTCPPorts = [
        8123 # Home Assistant
        8080 # Zigbee2MQTT frontend; remove if you do not want LAN access
        5580 # Matter server dashboard + websocket (no auth!); remove if you do not want LAN access
        10200 # Wyoming Piper TTS (for voice satellite devices)
        10300 # Wyoming Faster Whisper STT (for voice satellite devices)
      ];
      networking.firewall.allowedUDPPorts = [ 5353 ];
      networking.firewall.interfaces.wpan0 = {
        allowedUDPPorts = [ 5540 ];
        allowedUDPPortRanges = [
          {
            from = 49152;
            to = 65535;
          }
        ];
      };

      services.home-assistant = {
        enable = true;
        package = unstable.home-assistant.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace homeassistant/components/matter/event.py \
              --replace-fail \
              'max_presses_supported = min(max_presses_supported or 2, 8)' \
              'max_presses_supported = max_presses_supported or 2'
          '';
        });
        openFirewall = true;
        extraComponents = [
          # Components required to complete the onboarding
          "analytics"
          "google_translate"
          "met"
          "radio_browser"
          "shopping_list"
          "ibeacon"
          "switchbot"
          "zha"
          "mqtt"
          # Recommended for fast zlib compression
          # https://www.home-assistant.io/integrations/isal
          "isal"

          "adguard"
          "ollama"
          "wyoming"

          # Matter over Thread
          "matter"
          "otbr"
          "thread"
          "homewizard"
        ];
        config = {
          homeassistant.unit_system = "metric";

          # Includes dependencies for a basic setup
          # https://www.home-assistant.io/integrations/default_config/
          default_config = { };
          scene = [ ];
          script = { };

          automation = [
            {
              id = "tretakt_occupancy_detection";
              alias = "Occupancy detection triggers TRETAKT light switch";
              mode = "single";
              triggers = [
                {
                  trigger = "occupancy.detected";
                  id = "detected";
                  target.entity_id = bathroomOccupancy;
                  options = {
                    behavior = "each";
                    for = "00:00:00";
                  };
                }
                {
                  trigger = "occupancy.cleared";
                  id = "cleared";
                  target.entity_id = bathroomOccupancy;
                  options = {
                    behavior = "each";
                    for = bathroomOffDelay;
                  };
                }
              ];
              conditions = [ ];
              actions = [
                {
                  choose = [
                    {
                      conditions = [
                        {
                          condition = "trigger";
                          id = "detected";
                        }
                      ];
                      sequence = [
                        {
                          action = "switch.turn_on";
                          target.entity_id = bathroomLight;
                        }
                      ];
                    }
                    {
                      conditions = [
                        {
                          condition = "trigger";
                          id = "cleared";
                        }
                      ];
                      sequence = [
                        {
                          action = "switch.turn_off";
                          target.entity_id = bathroomLight;
                        }
                      ];
                    }
                  ];
                }
              ];
            }
            {
              # Fallback for cases the automation above misses: the light was turned on
              # without occupancy, or HA restarted during the off-delay (timers are lost).
              # State `for` conditions measure from last_changed, which resets on restart,
              # so after a restart the light turns off at most ~1 min after the delay.
              id = "bathroom_light_auto_off_fallback";
              alias = "Bathroom light off when nobody is present (fallback)";
              mode = "single";
              triggers = [
                {
                  trigger = "time_pattern";
                  minutes = "/1";
                }
              ];
              conditions = [
                {
                  condition = "state";
                  entity_id = bathroomLight;
                  state = "on";
                  for = bathroomOffDelay;
                }
                {
                  condition = "state";
                  entity_id = bathroomOccupancy;
                  state = "off";
                  for = bathroomOffDelay;
                }
              ];
              actions = [
                {
                  action = "switch.turn_off";
                  target.entity_id = bathroomLight;
                }
              ];
            }
            {
              id = "bilresa_wheel_dubbelkisel";
              alias = "BILRESA wiel -> DUBBELKISEL";
              mode = "queued";
              max = 50;
              triggers = [
                {
                  trigger = "state";
                  entity_id = bilresaWheelUp;
                  id = "up";
                }
                {
                  trigger = "state";
                  entity_id = bilresaWheelDown;
                  id = "down";
                }
                {
                  trigger = "state";
                  entity_id = bilresaWheelButton;
                  id = "button";
                }
              ];
              conditions = [
                {
                  condition = "template";
                  value_template = ''
                     {{ trigger.from_state is not none
                        and trigger.to_state is not none
                        and trigger.from_state.state not in ['unavailable', 'unknown']
                        and trigger.to_state.state not in ['unavailable', 'unknown']
                        and trigger.from_state.state != trigger.to_state.state
                         and (trigger.to_state.attributes.get('event_type') or "").startswith('multi_press_') }}'';
                }
              ];
              actions = [
                {
                  variables = {
                    event_type = "{{ trigger.to_state.attributes.get('event_type') or '' }}";
                    steps = "{{ (event_type ~ '').split('_')[-1] | int(1) }}";
                  };
                }
                {
                  choose = [
                    {
                      conditions = "{{ trigger.id == 'up' }}";
                      sequence = [
                        {
                          action = "light.turn_on";
                          target.entity_id = dubbelkiselLight;
                          data.brightness_step_pct = "{{ [steps * ${toString wheelStepPct}, 100] | min }}";
                        }
                      ];
                    }
                    {
                      conditions = "{{ trigger.id == 'down' }}";
                      sequence = [
                        {
                          action = "light.turn_on";
                          target.entity_id = dubbelkiselLight;
                          data.brightness_step_pct = "{{ -([steps * ${toString wheelStepPct}, 100] | min) }}";
                        }
                      ];
                    }
                    {
                      conditions = "{{ trigger.id == 'button' and event_type == 'multi_press_2' }}";
                      sequence = [
                        {
                          action = "light.turn_on";
                          target.entity_id = dubbelkiselLight;
                          data.brightness_pct = 100;
                        }
                      ];
                    }
                    {
                      conditions = "{{ trigger.id == 'button' }}";
                      sequence = [
                        {
                          action = "light.toggle";
                          target.entity_id = dubbelkiselLight;
                        }
                      ];
                    }
                  ];
                }
              ];
            }
            {
              id = "radiator_valves_external_sensor_source";
              alias = "Radiator valves use remote temperature";
              mode = "single";
              triggers = [
                {
                  trigger = "homeassistant";
                  event = "start";
                }
              ];
              conditions = [ ];
              actions = [
                {
                  action = "select.select_option";
                  target.entity_id = valveSensorSource;
                  data.option = "remote_temperature";
                }
              ];
            }
            {
              id = "radiator_valves_external_temperature";
              alias = "Push bedroom temperature to radiator valves";
              mode = "single";
              max_exceeded = "silent";
              triggers = [
                {
                  trigger = "state";
                  entity_id = bedroomSensorTemp;
                }
                {
                  trigger = "homeassistant";
                  event = "start";
                }
                {
                  # The valves fall back to their own sensor when the pushed value goes stale
                  trigger = "time_pattern";
                  minutes = "/15";
                }
              ];
              conditions = [
                {
                  condition = "template";
                  value_template = "{{ states('${bedroomSensorTemp}') | is_number }}";
                }
              ];
              actions = [
                {
                  action = "number.set_value";
                  target.entity_id = valveExternalTemp;
                  data.value = "{{ states('${bedroomSensorTemp}') | float | round(1) }}";
                }
              ];
            }
          ];
        };
      };

      systemd.tmpfiles.rules = [
        "L+ /var/lib/hass/dashboards/map.yaml - - - - ${mapDashboardYaml}"
      ];

      services.zigbee2mqtt = {
        enable = true;
        package = unstable.zigbee2mqtt;

        settings = {
          homeassistant = {
            enabled = true;
          };

          serial = {
            port = zigbeeDongle;
            adapter = "zstack";
            baudrate = 115200;
            rtscts = false;
          };

          permit_join = false;

          mqtt = {
            base_topic = "zigbee2mqtt";
            server = "mqtt://127.0.0.1:1883";
            user = "zigbee2mqtt";
          };

          frontend = {
            enabled = true;
            host = "0.0.0.0";
            port = 8080;
          };

          advanced = {
            # Only for the first time setup
            #network_key = "GENERATE";
            #pan_id = "GENERATE";
            #ext_pan_id = "GENERATE";

            # Network identity of the original Z-Stack network on the ZBDongle-P.
            # Zigbee stays on channel 25; Thread should use a different channel (e.g. 15).
            channel = 25;

            # 0xaf0f = 44815
            pan_id = 44815;

            # 5c df 67 fe e2 da 96 c7
            ext_pan_id = [ 92 223 103 254 226 218 150 199 ];

            # 30 a4 be 53 b2 8b a6 4e c3 6e 25 a7 3e 0c 11 b2
            network_key = [ 48 164 190 83 178 139 166 78 195 110 37 167 62 12 17 178 ];
          };
        };
      };

      systemd.services.zigbee2mqtt = {
        # Zigbee2MQTT crashes at boot if the MQTT broker is not up yet
        after = [ "mosquitto.service" ];
        wants = [ "mosquitto.service" ];
        serviceConfig.EnvironmentFile = config.age.secrets.zigbee2mqtt-env.path;
      };

      # Thread border router on the Sonoff MG24 (needs OpenThread RCP firmware).
      # Home Assistant's OTBR integration talks to the REST API on http://127.0.0.1:8081
      # and forms the Thread network if none exists yet.
      services.openthread-border-router = {
        enable = true;
        backboneInterfaces = [ "enp86s0" ];
        radio = {
          device = threadDongle;
          # Must match the baud rate of the flashed RCP firmware (usually in the file name)
          baudRate = 460800;
          flowControl = false;
        };
      };

      # Matter controller for Home Assistant (ws://127.0.0.1:5580/ws)
      services.matter-server = {
        enable = true;
        package = unstable.python-matter-server.overridePythonAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            f=matter_server/server/helpers/paa_certificates.py
            sed -i 's/^\( *\)cert = x509.load_pem_x509_certificate(pem_certificate.encode())$/\1try:\n\1    cert = x509.load_pem_x509_certificate(pem_certificate.encode())\n\1except ValueError as err:\n\1    LOGGER.warning("Skipping invalid PAA certificate %s: %s", subject, err)\n\1    return False/' $f
            grep -q "Skipping invalid PAA certificate" $f
          '';
        });
        extraArgs = {
          bluetooth-adapter = 0;
        };
      };

      services.ollama = {
        enable = true;
        package = unstable.ollama;
        loadModels = [ "llama3.2:3b" ];
      };

      services.wyoming.faster-whisper.servers."main" = {
        enable = true;
        model = "base-int8";
        language = "nl";
        uri = "tcp://0.0.0.0:10300";
        device = "cpu";
      };

      services.wyoming.piper.servers."main" = {
        enable = true;
        voice = "nl_BE-nathalie-medium";
        uri = "tcp://0.0.0.0:10200";
      };

      # mosquitto integration for mqtt broker
      services.mosquitto = {
        enable = true;

        listeners = [
          {
            address = "127.0.0.1";
            port = 1883;

            users.zigbee2mqtt = {
              passwordFile = config.age.secrets.mqtt-zigbee2mqtt-password.path;
              acl = [
                "readwrite zigbee2mqtt/#"
                "readwrite homeassistant/#"
              ];
            };

            users.homeassistant = {
              passwordFile = config.age.secrets.mqtt-homeassistant-password.path;
              acl = [
                "readwrite #"
              ];
            };
          }
        ];
      };
    };
}
