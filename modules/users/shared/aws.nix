{ ... }: {
  flake.modules.homeManager.shared-aws = { lib, config, unstable, ... }:
    let

      ## NOTE RUN aws --profile=TN-web_dns s3 cp s3://docs-mcs.technative.eu-longhorn/managed_service_accounts.json ~/.aws/

      userPath = /. + "${config.home.homeDirectory}/.aws/managed_service_accounts.json";
      fallbackPath = /home/casper/.aws/managed_service_accounts.json;
      technative_profiles = builtins.path {
        path = if builtins.pathExists userPath then userPath else fallbackPath;
        name = "managed_service_accounts.json";
      };
      aws_accounts = builtins.fromJSON (builtins.readFile technative_profiles);

      groups = {
        mustad_hoofcare.color = "e5a50a";
        mustad_hoofcare.shortname = "mus";
        technative.color = "9141ac";
        ddgc.color = "1c71d8";
        ddgc.ignore = false;
        improvement_it.color = "1c71d8";
        improvement_it.shortname = "iit";
        dreamlines.ignore = true;
        default.color = "cccccc";
        tracklib.ignore = false;
        pastbook.ignore = false;
        splitser.ignore = false;
        taskhero.ignoge = true;
        technative.shortname = "tn";
        innofaith.color = "03a5fc";
        innofaith.shortname = "inf";
        innofaith.ignore = true;
      };

      account_names = {
        GitBackup.ignore = true;
        ct_lz_audit.ignore = true;
        ct_lz_log_archive.ignore = true;
        finops.ignore = true;
        playground-student18.ignore = false;
        playground-student17.ignore = false;
        playground-student16.ignore = false;
        playground-student15.ignore = false;
        playground-student14.ignore = false;
        playground-student13.ignore = false;
        playground-student12.ignore = false;
        playground-student11.ignore = false;
        playground-student10.ignore = false;
        playground-student09.ignore = false;
        playground-student08.ignore = false;
        playground-student07.ignore = false;
        playground-student06.ignore = false;
        playground-student05.ignore = false;
        playground-student04.ignore = false;
        playground-student03.ignore = false;
        playground-student02.ignore = false;
        playground-student01.ignore = false;
        technative_workload_internal_tools_nonprod.ignore = false;
        prod.ignore = true;
        test.ignore = true;
      };

      alternative_regions = {
        "221539347604" = "us-east-2"; # mustad
        "925937276627" = "us-east-2"; # mustad
        "906347402442" = "us-west-2"; # pastbook
        "255217714588" = "eu-west-1"; # DocRevolution nonprod
        "189796657102" = "eu-west-1"; # DocRevolution Shared services
        "238020582243" = "eu-west-1"; # DocRevolution Shared services
        "562622988252" = "us-east-1"; # Mustad management
      };
      alternative_names = {
        "992382674167" = "iit-rrs-nonprod";
        "730335585156" = "iit-rrs-prod";
      };

      normalize_group = group:
        __concatStringsSep "_"
        (builtins.filter (x: builtins.typeOf x == "string")
          (__split " " (lib.strings.toLower group)));

      shortname_group = account:
        let
          shortname_temp = if builtins.hasAttr groupnorm groups
          && builtins.hasAttr "shortname" groups.${groupnorm} then
            groups.${groupnorm}.shortname
          else
            builtins.substring 0 3 groupnorm;

          groupnorm = normalize_group account.customer_name;

        in lib.toUpper shortname_temp;

      normalize_name = name: builtins.replaceStrings [ " " ] [ "_" ] name;
      account_name = account:
        normalize_name
        (if builtins.hasAttr account.account_id alternative_names then
          alternative_names."${account.account_id}"
        else
          account.account_name);

      show_account = account:
        let
          groupnorm = normalize_group account.customer_name;
          accountnorm = account_name account;
        in if (builtins.hasAttr groupnorm groups
          && builtins.hasAttr "ignore" groups.${groupnorm}
          && groups.${groupnorm}.ignore == true)
        || (builtins.hasAttr accountnorm account_names
          && builtins.hasAttr "ignore" account_names.${accountnorm}
          && account_names.${accountnorm}.ignore == true) then
          false
        else
          true;

      tn_profile = { account_id, group }:
        let groupnorm = normalize_group group;
        in {
          inherit group;
          source_profile = "technative";
          role_arn =
            "arn:aws:iam::${account_id}:role/landing_zone_devops_administrator";
          region = if builtins.hasAttr account_id alternative_regions then
            alternative_regions."${account_id}"
          else
            "eu-central-1";
          color = if builtins.hasAttr groupnorm groups
          && builtins.hasAttr "color" groups.${groupnorm} then
            groups.${groupnorm}.color
          else
            groups.default.color;
        };
    in {
      programs.awscli = {
        #package = unstable.awscli2;
        enable = true;
        settings = {

          "technative" = {
            aws_account_id = "technativebv";
            account_id = "technativebv";
            region = "eu-central-1";
            output = "table";
            group = "Technative";
          };

          "profile DOC-docrevolution-nonprod" = {
            group = "DocRevolution";
            output = "json";
            region = "eu-west-1";
            role_arn =
              "arn:aws:iam::255217714588:role/landing_zone_devops_administrator";
            source_profile = "technative";
          };

          "profile DOC-docrevolution-readonly" = {
            group = "DocRevolution";
            output = "json";
            region = "eu-west-1";
            role_arn = "arn:aws:iam::267166554494:role/TechnativeRole";
            source_profile = "technative";
          };

          "profile DOC-docrevolution-readonly-central" = {
            group = "DocRevolution";
            output = "json";
            region = "eu-central-1";
            role_arn = "arn:aws:iam::267166554494:role/TechnativeRole";
            source_profile = "technative";
          };
          "profile finops" = {
            group = "Technative";
            output = "json";
            region = "eu-central-1";
            role_arn = "arn:aws:iam::827568612956:role/landing_zone_devops_administrator";
            source_profile = "technative";
          };

          "profile 412183476791_developer_dev_tst" = {
            sso_session = "postnl";
            sso_account_id = "412183476791";
            sso_role_name = "developer_dev_tst";
            region = "eu-west-1";
          };

          "profile 410809966004_developer_dev_tst" = {
            sso_session = "postnl";
            sso_account_id = "410809966004";
            sso_role_name = "developer_acc_prd";
            region = "eu-west-1";
            source_profile = "postnl";
              };

          "profile 001988425308_developer_dev_tst" = {
            sso_session = "postnl";
            sso_account_id = "001988425308";
            sso_role_name = "developer_acc_prd";
            region = "eu-west-1";
            source_profile = "postnl";
          };

          "profile 001988425308_data_analyst_acc_prd" = {
            sso_session = "postnl";
            sso_account_id = "001988425308";
            sso_role_name = "data_analyst_acc_prd";
            region = "eu-west-1";
            source_profile = "postnl";
          };

          "profile 784828900889_pnl_qs_ccoe_role" = {
            sso_session = "postnl";
            sso_account_id = "784828900889";
            sso_role_name = "pnl_qs_ccoe_role";
            region = "eu-west-1";
            source_profile = "postnl";
          };

          "profile 716904822663-vanderfeer" = {
            group = "Van der Feer";
            region = "eu-central-1";
            output = "json";
          };

          "profile 915530404871-vanderfeerProduction" = {
            group = "Van der Feer";
            output = "json";
            region = "eu-central-1";
            role_arn = "arn:aws:iam::915530404871:role/landing_zone_devops_administrator";
            source_profile = "technative";
          };

          "profile 181507499791-vanderfeerNonProduction" = {
            group = "Van der Feer";
            output = "json";
            region = "eu-central-1";
            role_arn = "arn:aws:iam::181507499791:role/landing_zone_devops_administrator";
            source_profile = "technative";
          };

          "profile 971724210378-vanderfeerUseraccount" = {
            group = "Van der Feer";
            output = "json";
            region = "eu-central-1";
            role_arn = "arn:aws:iam::971724210378:role/landing_zone_devops_administrator";
            source_profile = "technative";
          };

          "sso-session postnl" = {
            sso_start_url = "https://identitycenter.amazonaws.com/ssoins-6804d9cbc3fab333";
            sso_region = "eu-west-1";
            sso_registration_scopes = "sso:account:access";
          };

        } // builtins.listToAttrs (builtins.map (account: {
          name = "profile ${shortname_group account}-${account_name account}";
          value = tn_profile {
            account_id = account.account_id;
            group = account.customer_name;
          };
        }) (builtins.filter (account: show_account account) aws_accounts));

      };

    };
}
