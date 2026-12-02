module "naming" {
  source  = "cloudnationhq/naming/azure"
  version = "~> 0.32"

  suffix = ["demo", "dev"]
}

module "rg" {
  source  = "cloudnationhq/rg/azure"
  version = "~> 3.0"

  groups = {
    demo = {
      name     = module.naming.resource_group.name_unique
      location = "westeurope"
    }
  }
}

module "network" {
  source  = "cloudnationhq/vnet/azure"
  version = "~> 10.0"

  vnet = {
    name                = module.naming.virtual_network.name
    location            = module.rg.groups.demo.location
    resource_group_name = module.rg.groups.demo.name
    address_space       = ["10.19.0.0/16"]

    subnets = {
      sn1 = {
        network_security_group = {}
        address_prefixes       = ["10.19.1.0/24"]
      }
    }
  }
}

module "private_dns" {
  source  = "cloudnationhq/pdns/azure"
  version = "~> 5.0"

  resource_group_name = module.rg.groups.demo.name

  zones = {
    private = {
      appcfg = {
        name = "privatelink.azconfig.io"
        virtual_network_links = {
          link1 = {
            virtual_network_id   = module.network.vnet.id
            registration_enabled = false
          }
        }
      }
    }
  }
}

module "app_configuration" {
  source  = "cloudnationhq/appcfg/azure"
  version = "~> 3.0"

  resource_group_name = module.rg.groups.demo.name
  location            = module.rg.groups.demo.location

  app_configurations = {
    dev = {
      name                  = module.naming.app_configuration.name_unique
      sku                   = "standard"
      public_network_access = "Disabled"

      private_endpoints = {
        default = {
          name                          = module.naming.private_endpoint.name
          subnet_resource_id            = module.network.subnets.sn1.id
          private_dns_zone_resource_ids = [module.private_dns.private_zones.appcfg.id]
          subresource_name              = "configurationStores"
        }
      }

      role_assignments = {
        data_owner = {
          role_definition_name = "App Configuration Data Owner"
        }
      }

      features = {
        dark_mode = {
          name        = "DarkMode"
          description = "enables dark mode for all users"
          enabled     = true
        }
      }
    }
  }

  tags = { environment = "demo" }
}
