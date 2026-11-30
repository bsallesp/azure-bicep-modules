@description('App Service plan name.')
param planName string

@description('Web app name. Globally unique host name.')
param name string

@description('Azure region.')
param location string

@description('Linux runtime stack, for example DOTNETCORE|10.0.')
param linuxFxVersion string = 'DOTNETCORE|10.0'

@description('Plan SKU. B1 is the smallest tier that supports always-on and custom domains.')
@allowed(['B1', 'B2', 'B3', 'S1', 'S2', 'P1v3'])
param skuName string = 'B1'

@description('Number of instances.')
@minValue(1)
@maxValue(10)
param instanceCount int = 1

@description('Always On keeps the app warm. Requires a paid tier.')
param alwaysOn bool = true

@description('Application settings. Connection strings and secrets should reference Key Vault.')
param appSettings object = {}

@description('Optional custom hostname already validated for the app.')
param customDomain string = ''

@description('Optional subnet id for regional VNet integration (outbound traffic).')
param vnetIntegrationSubnetId string = ''

@description('Optional subnet id for a private endpoint (inbound traffic).')
param privateEndpointSubnetId string = ''

@description('Private DNS zone id (privatelink.azurewebsites.net) used by the private endpoint.')
param privateDnsZoneId string = ''

@description('Tags applied to every resource.')
param tags object = {}

resource plan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: planName
  location: location
  tags: tags
  sku: {
    name: skuName
    tier: skuName == 'P1v3' ? 'PremiumV3' : skuName == 'B1' || skuName == 'B2' || skuName == 'B3' ? 'Basic' : 'Standard'
    capacity: instanceCount
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

resource site 'Microsoft.Web/sites@2022-09-01' = {
  name: name
  location: location
  tags: tags
  kind: 'linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    clientAffinityEnabled: false
    virtualNetworkSubnetId: empty(vnetIntegrationSubnetId) ? null : vnetIntegrationSubnetId
    siteConfig: {
      linuxFxVersion: linuxFxVersion
      alwaysOn: alwaysOn
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: [for key in items(appSettings): { name: key.key, value: key.value }]
    }
  }
}

resource customDomainBinding 'Microsoft.Web/sites/hostNameBindings@2022-09-01' = if (!empty(customDomain)) {
  parent: site
  name: customDomain
  properties: {
    siteName: site.name
    hostNameType: 'Verified'
  }
}

module privateEndpoint '../private-endpoint/main.bicep' = if (!empty(privateEndpointSubnetId)) {
  name: '${name}-private-endpoint'
  params: {
    name: take('pe-${name}', 64)
    location: location
    subnetId: privateEndpointSubnetId
    privateLinkServiceId: site.id
    groupIds: ['sites']
    dnsZoneId: privateDnsZoneId
    tags: tags
  }
}

output id string = site.id
output name string = site.name
output defaultHostName string = site.properties.defaultHostName
output principalId string = site.identity.principalId
output planId string = plan.id

