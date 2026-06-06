terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
 
}

resource "azurerm_resource_group" "rg" {
  name     = "library-rg"
  location = "centralindia"
}

# 1. Virtual Network & Subnets
resource "azurerm_virtual_network" "vnet" {
  name                = "library-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "frontend" {
  name                 = "frontend-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "backend" {
  name                 = "backend-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.2.0/24"]
}

# 2. The ONLY Public IP (For the Application Gateway)
resource "azurerm_public_ip" "appgw_pip" {
  name                = "appgw-pip"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

locals {
  genres = ["scifi", "fiction", "biography", "mystery"]
}

# 3. Network Interfaces (100% Private)
resource "azurerm_network_interface" "vm_nic" {
  for_each            = toset(local.genres)
  name                = "nic-${each.key}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.backend.id
    private_ip_address_allocation = "Dynamic"
    # No Public IP attached here!
  }
}

# 4. The 4 Virtual Machines (Private)
resource "azurerm_linux_virtual_machine" "vms" {
  for_each              = toset(local.genres)
  name                  = "vm-${each.key}"
  resource_group_name   = azurerm_resource_group.rg.name
  location              = azurerm_resource_group.rg.location
  size                  = "Standard_B1s" 
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.vm_nic[each.key].id]

  admin_ssh_key {
    username   = "azureuser"
    public_key = file("~/.ssh/id_rsa.pub") 
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS" 
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  # UPDATED custom_data: Injects a much better looking UI and dynamic book menus
  custom_data = base64encode(<<-EOF
              #!/bin/bash
              apt-get update
              apt-get install -y nginx
              mkdir -p /var/www/html/${each.key}
              cat << 'HTML' > /var/www/html/${each.key}/index.html
              <!DOCTYPE html>
              <html lang="en">
              <head>
                <meta charset="UTF-8">
                <title>${each.key} Library</title>
                <style>
                  body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f4f6f8; margin: 0; padding: 40px 20px; color: #333; }
                  .container { max-width: 800px; margin: 0 auto; }
                  h1 { text-align: center; color: #2c3e50; text-transform: capitalize; font-size: 2.5em; margin-bottom: 30px; letter-spacing: 1px; }
                  .book-card { background: white; padding: 25px; border-radius: 10px; box-shadow: 0 4px 6px rgba(0,0,0,0.05); margin-bottom: 15px; transition: transform 0.2s ease-in-out; border-left: 5px solid #0078D4; }
                  .book-card:hover { transform: translateY(-3px); box-shadow: 0 8px 15px rgba(0,0,0,0.1); }
                  .book-title { color: #0078D4; font-size: 1.5em; font-weight: 600; cursor: pointer; margin: 0 0 5px 0; display: inline-block; }
                  .book-title:hover { text-decoration: underline; }
                  .book-author { color: #7f8c8d; font-size: 0.9em; margin: 0; font-style: italic; }
                  .book-summary { margin-top: 15px; padding-top: 15px; border-top: 1px solid #eee; font-size: 1.05em; line-height: 1.6; color: #555; display: none; }
                  .show { display: block; }
                </style>
              </head>
              <body>
                <div class="container">
                  <h1>The ${each.key} Collection</h1>
                  <div id="book-list"></div>
                </div>
                <script>
                  const genre = "${each.key}";
                  const libraryData = {
                    "scifi": [
                      { title: "Dune", author: "Frank Herbert", summary: "Set on the desert planet Arrakis, a boy named Paul Atreides becomes the leader of a rebellion to control the most valuable substance in the universe." },
                      { title: "Foundation", author: "Isaac Asimov", summary: "A mathematician invents psychohistory to predict the future and sets up a foundation to preserve human knowledge as the Galactic Empire falls." },
                      { title: "Neuromancer", author: "William Gibson", summary: "A washed-up computer hacker is hired for one last job to pull off the ultimate hack against a powerful artificial intelligence." }
                    ],
                    "fiction": [
                      { title: "The Kite Runner", author: "Khaled Hosseini", summary: "An unlikely and heartbreaking friendship forms between a wealthy Afghan boy and the son of his father's servant." },
                      { title: "1984", author: "George Orwell", summary: "A terrifying glimpse into a totalitarian future where critical thought is illegal and the government controls every aspect of life." },
                      { title: "The Alchemist", author: "Paulo Coelho", summary: "An Andalusian shepherd boy travels to the Egyptian pyramids in search of a worldly treasure, learning about life along the way." }
                    ],
                    "biography": [
                      { title: "Steve Jobs", author: "Walter Isaacson", summary: "The deeply personal and exclusive biography of the Apple co-founder, based on years of interviews." },
                      { title: "Wings of Fire", author: "A. P. J. Abdul Kalam", summary: "The inspiring autobiography of the visionary scientist and former President of India, detailing his journey and the launch of India's space program." },
                      { title: "The Diary of a Young Girl", author: "Anne Frank", summary: "The powerful, true writings from a Jewish teenager hiding with her family during the Nazi occupation of the Netherlands." }
                    ],
                    "mystery": [
                      { title: "The Girl with the Dragon Tattoo", author: "Stieg Larsson", summary: "A disgraced journalist and a brilliant hacker investigate a decades-old disappearance connected to a powerful, secretive family." },
                      { title: "Gone Girl", author: "Gillian Flynn", summary: "On his fifth wedding anniversary, a man reports his wife missing, but his suspicious behavior soon makes him the prime suspect." },
                      { title: "The Hound of the Baskervilles", author: "Arthur Conan Doyle", summary: "Sherlock Holmes is called to investigate the legend of a supernatural, demonic hound haunting a family estate on the moors." }
                    ]
                  };

                  const books = libraryData[genre] || [];
                  const listDiv = document.getElementById('book-list');

                  books.forEach(function(book, index) {
                    const card = document.createElement('div');
                    card.className = 'book-card';
                    card.innerHTML = '<p class="book-title" onclick="toggleSummary(' + index + ')">' + book.title + '</p>' +
                                     '<p class="book-author">by ' + book.author + '</p>' +
                                     '<div class="book-summary" id="summary-' + index + '">' + book.summary + '</div>';
                    listDiv.appendChild(card);
                  });

                  function toggleSummary(index) {
                    const allSummaries = document.querySelectorAll('.book-summary');
                    const targetSummary = document.getElementById('summary-' + index);
                    
                    // Close all other summaries
                    allSummaries.forEach(function(el) {
                      if (el.id !== 'summary-' + index) el.classList.remove('show');
                    });

                    // Toggle the clicked one
                    targetSummary.classList.toggle('show');
                  }
                </script>
              </body>
              </html>
              HTML
              systemctl restart nginx
              EOF
  )
}

# 5. Application Gateway (Path-Based Routing)
resource "azurerm_application_gateway" "network" {
  name                = "library-appgateway"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 1 
  }
  ssl_policy {
    policy_type = "Predefined"
    policy_name = "AppGwSslPolicy20220101"
  }

  gateway_ip_configuration {
    name      = "gateway-ip-config"
    subnet_id = azurerm_subnet.frontend.id
  }

  frontend_port {
    name = "frontendPort"
    port = 80
  }

  frontend_ip_configuration {
    name                 = "frontendIP"
    public_ip_address_id = azurerm_public_ip.appgw_pip.id
  }

  backend_http_settings {
    name                  = "httpSettings"
    cookie_based_affinity = "Disabled"
    # path                  = "/"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 60
  }

  http_listener {
    name                           = "listener"
    frontend_ip_configuration_name = "frontendIP"
    frontend_port_name             = "frontendPort"
    protocol                       = "Http"
  }

  dynamic "backend_address_pool" {
    for_each = local.genres
    content {
      name = "pool-${backend_address_pool.value}"
    }
  }

  request_routing_rule {
    name               = "routingRule"
    rule_type          = "PathBasedRouting"
    http_listener_name = "listener"
    url_path_map_name  = "urlPathMap"
    priority           = 100
  }

  url_path_map {
    name                               = "urlPathMap"
    default_backend_address_pool_name  = "pool-scifi" 
    default_backend_http_settings_name = "httpSettings"

    dynamic "path_rule" {
      for_each = local.genres
      content {
        name                       = "rule-${path_rule.value}"
        paths                      = ["/${path_rule.value}/*"]
        backend_address_pool_name  = "pool-${path_rule.value}"
        backend_http_settings_name = "httpSettings"
      }
    }
  }
}

# 6. Bind VMs to App Gateway
resource "azurerm_network_interface_application_gateway_backend_address_pool_association" "nic_appgw" {
  for_each                = toset(local.genres)
  network_interface_id    = azurerm_network_interface.vm_nic[each.key].id
  ip_configuration_name   = "internal"
  backend_address_pool_id = tolist([for p in azurerm_application_gateway.network.backend_address_pool : p.id if p.name == "pool-${each.key}"])[0]
}

# Only Outputting the App Gateway URL
output "app_gateway_url" {
  value = "http://${azurerm_public_ip.appgw_pip.ip_address}"
}