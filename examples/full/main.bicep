// Full deployment: private networking for every module, Entra-only Service Bus auth
// and a Premium Functions plan (Consumption cannot be privatised).
//
// Requires an existing VNet with three subnets:
//   - snet-private-endpoints (privateEndpointNetworkPolicies: Disabled)
//   - snet-appservice-integration (delegated to Microsoft.Web/serverFarms)
// and four private DNS zones linked to the VNet.
//
// Deploy with:
//   az deployment group create -g <rg> -f examples/full/main.bicep -p environment=dev sqlAdminPassword=<secret>

targetScope = 'resourceGroup'

@description('Short suffix for every resource name.')
@minLength(3)
@maxLength(10)
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Resource id of the subnet used by private endpoints.')
param privateEndpointSubnetId string

@description('Resource id of the delegated subnet used for App Service VNet integration.')
param appServiceIntegrationSubnetId string

@description('Private DNS zone ids. Each zone must be linked to the VNet.')
param keyVaultDnsZoneId string
@description('Private DNS zone id for Azure SQL.')
param sqlDnsZoneId string
@description('Private DNS zone id for Service Bus.')
param serviceBusDnsZoneId string
@description('Private DNS zone id for App Service / Functions.')
param webDnsZoneId string

@description('SQL administrator password.')
@secure()
param sqlAdminPassword string

var suffix = 'bicep-${environment}'
var tags = {
  environment: environment
  example: 'full'
}

module keyVault '../../modules/key-vault/main.bicep' = {
  name: 'key-vault'
  params: {
    name: 'kv-${suffix}'
    location: location
    skuName: 'standard'
    enableRbacAuthorization: true
    enablePurgeProtection: environment == 'prod'
    publicNetworkAccess: 'Disabled'
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: keyVaultDnsZoneId
    tags: tags
  }
}

module sql '../../modules/sql/main.bicep' = {
  name: 'sql'
  params: {
    name: 'sql-${suffix}'
    location: location
    databaseName: 'appdb'
    administratorLogin: 'sqladmin'
    administratorPassword: sqlAdminPassword
    skuName: 'GP_S_Gen5'
    capacity: 2
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: sqlDnsZoneId
    tags: tags
  }
}

module serviceBus '../../modules/service-bus/main.bicep' = {
  name: 'service-bus'
  params: {
    name: 'sb-${suffix}'
    location: location
    skuName: 'Premium'
    capacity: 1
    disableLocalAuth: true
    queues: [
      { name: 'orders' }
      { name: 'notifications', maxDeliveryCount: 5 }
    ]
    topics: [
      { name: 'customer-events' }
    ]
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: serviceBusDnsZoneId
    tags: tags
  }
}

module functions '../../modules/functions/main.bicep' = {
  name: 'functions'
  params: {
    name: 'func-${suffix}'
    location: location
    hostingModel: 'premium'
    premiumSkuName: 'EP1'
    storageAccountName: 'st${replace(suffix, '-', '')}func'
    appSettings: {
      KEY_VAULT_URI: keyVault.outputs.vaultUri
      SERVICE_BUS_NAMESPACE: serviceBus.outputs.name
      SQL_SERVER: sql.outputs.fullyQualifiedDomainName
    }
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: webDnsZoneId
    tags: tags
  }
}

module webApp '../../modules/app-service/main.bicep' = {
  name: 'app-service'
  params: {
    planName: 'plan-${suffix}'
    name: 'app-${suffix}'
    location: location
    skuName: 'P1v3'
    instanceCount: 2
    linuxFxVersion: 'DOTNETCORE|10.0'
    appSettings: {
      ASPNETCORE_ENVIRONMENT: 'Production'
      KEY_VAULT_URI: keyVault.outputs.vaultUri
      SQL_SERVER: sql.outputs.fullyQualifiedDomainName
      SERVICE_BUS_NAMESPACE: serviceBus.outputs.name
    }
    vnetIntegrationSubnetId: appServiceIntegrationSubnetId
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: webDnsZoneId
    tags: tags
  }
}

output webAppHostName string = webApp.outputs.defaultHostName
output functionAppHostName string = functions.outputs.defaultHostName
output vaultUri string = keyVault.outputs.vaultUri
output sqlServerFqdn string = sql.outputs.fullyQualifiedDomainName
output serviceBusEndpoint string = serviceBus.outputs.endpoint
