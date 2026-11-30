@description('Key Vault name. Must be globally unique, 3-24 characters, alphanumeric and hyphens.')
@minLength(3)
@maxLength(24)
param name string

@description('Azure region.')
param location string

@description('Vault SKU. Premium enables HSM-backed keys; Standard is enough for secrets and certificates.')
@allowed(['standard', 'premium'])
param skuName string = 'standard'

@description('Use Azure RBAC for data-plane access instead of access policies. Recommended.')
param enableRbacAuthorization bool = true

@description('Soft delete retention in days. 7 is the minimum allowed by Azure.')
@minValue(7)
@maxValue(90)
param softDeleteRetentionInDays int = 7

@description('Enable purge protection. Irreversible once enabled; required for production.')
param enablePurgeProtection bool = false

@description('Public network access: Enabled or Disabled. Set Disabled when using a private endpoint.')
@allowed(['Enabled', 'Disabled'])
param publicNetworkAccess string = 'Enabled'

@description('IPv4 ranges allowed through the firewall when public access is enabled, for example ["203.0.113.10/32"].')
param allowedIpAddresses array = []

@description('Subnet id for an optional private endpoint. Empty disables the private endpoint.')
param privateEndpointSubnetId string = ''

@description('Private DNS zone id (privatelink.vaultcore.azure.net) used by the private endpoint.')
param privateDnsZoneId string = ''

@description('Tags applied to the vault and its private endpoint.')
param tags object = {}

var publicAccess = publicNetworkAccess == 'Enabled'

resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: name
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: skuName
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: enableRbacAuthorization
    enableSoftDelete: true
    softDeleteRetentionInDays: softDeleteRetentionInDays
    enablePurgeProtection: enablePurgeProtection ? true : null
    publicNetworkAccess: publicNetworkAccess
    networkAcls: {
      defaultAction: publicAccess ? 'Allow' : 'Deny'
      bypass: 'AzureServices'
      ipRules: [for ip in allowedIpAddresses: { value: ip }]
    }
  }
}

module privateEndpoint '../private-endpoint/main.bicep' = if (!empty(privateEndpointSubnetId)) {
  name: '${name}-private-endpoint'
  params: {
    name: take('pe-${name}', 64)
    location: location
    subnetId: privateEndpointSubnetId
    privateLinkServiceId: vault.id
    groupIds: ['vault']
    dnsZoneId: privateDnsZoneId
    tags: tags
  }
}

output id string = vault.id
output name string = vault.name
output vaultUri string = vault.properties.vaultUri


