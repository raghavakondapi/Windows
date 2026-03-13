
############################
# Get current public IP
############################

data "http" "my_ip" {
  url = "https://api.ipify.org"
}

############################
# Resource Group
############################

resource "azurerm_resource_group" "rg" {
  name     = "rg-sql-dev"
  location = var.location
}

############################
# Networking
############################

resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-sql-dev"
  address_space       = ["10.0.0.0/16"]
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "subnet" {
  name                 = "subnet-sql"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

############################
# Network Security Group
############################

resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-sql-dev"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "Allow-RDP-MyIP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    #source_address_prefix      = "${chomp(data.http.my_ip.response_body)}/32"
    source_address_prefix      = "167.103.75.79"
    destination_address_prefix = "*"
  }

}

resource "azurerm_subnet_network_security_group_association" "nsg_assoc" {

  depends_on = [
    azurerm_virtual_network.vnet,
    azurerm_subnet.subnet,
    azurerm_network_security_group.nsg
  ]

  subnet_id                 = azurerm_subnet.subnet.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}


############################
# Public IP (Standard SKU)
############################

resource "azurerm_public_ip" "pip" {
  name                = "pip-sql-dev"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name

  allocation_method = "Static"
  sku               = "Standard"
  sku_tier          = "Regional"
}

############################
# Network Interface
############################

resource "azurerm_network_interface" "nic" {
  name                = "nic-sql-dev"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

############################
# Windows VM + SQL Server Developer
############################

resource "azurerm_windows_virtual_machine" "vm" {
  name                = "sql-dev-vm"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
size = "Standard_D2s_v3"

  admin_username      = var.admin_username
  admin_password      = var.admin_password

  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

source_image_reference {
  publisher = "MicrosoftSQLServer"
  offer     = "SQL2019-WS2019"
  sku       = "SQLDEV"
  version   = "latest"
}

}


############################
# Outputs
############################

output "vm_public_ip" {
  value = azurerm_public_ip.pip.ip_address
}

output "rdp_allowed_ip" {
  value = "${chomp(data.http.my_ip.response_body)}/32"
}
