@description('Function app name. Globally unique host name.')
param name string

@description('Azure region.')
param location string

@description('Hosting model. Consumption scales to zero; premium keeps instances warm and supports VNet integration.')
@allowed(['consumption', 'premium'])
param hostingModel string = 'consumption'

@description('Storage account name for the Functions runtime (3-24 lowercase characters, globally unique).')
@minLength(3)
@maxLength(24)
param storageAccountName string

@description('Linux runtime, for example DOTNET-ISOLATED|10.0.')
param linuxFxVersion string = 'DOTNET-ISOLATED|10.0'

@description('Premium plan SKU. Ignored for consumption.')
@allowed(['EP1', 'EP2', 'EP3'])
param premiumSkuName string = 'EP1'

@description('Application settings.')
param appSettings object = {}

@description('Optional Application Insights connection string. Empty disables telemetry export.')
param applicationInsightsConnectionString string = ''

@description('Optional subnet id for a private endpoint. Premium only: consumption plans cannot be privatised.')
param privateEndpointSubnetId string = ''

@description('Private DNS zone id (privatelink.azurewebsites.net) used by the private endpoint.')
param privateDnsZoneId string = ''

@description('Tags applied to every resource.')
param tags object = {}

var isConsumption = hostingModel == 'consumption'

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
    allowSharedKeyAccess: true
  }
}

var baseSettings = [
  { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
  { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'dotnet-isolated' }
  { name: 'WEBSITE_RUN_FROM_PACKAGE', value: '1' }
  { name: 'AzureWebJobsStorage__accountName', value: storage.name }
]

var telemetrySettings = !empty(applicationInsightsConnectionString)
  ? [
      {
        name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
        value: applicationInsightsConnectionString
      }
    ]
  : []

var userSettings = [for key in items(appSettings): { name: key.key, value: key.value }]

resource plan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: 'plan-${name}'
  location: location
  tags: tags
  sku: isConsumption
    ? {
        name: 'Y1'
        tier: 'Dynamic'
      }
    : {
        name: premiumSkuName
        tier: 'ElasticPremium'
      }
  kind: isConsumption ? 'functionapp' : 'elastic'
  properties: {
    reserved: true
  }
}

resource site 'Microsoft.Web/sites@2022-09-01' = {
  name: name
  location: location
  tags: tags
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    clientAffinityEnabled: false
    siteConfig: {
      linuxFxVersion: linuxFxVersion
      alwaysOn: !isConsumption
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: concat(baseSettings, telemetrySettings, userSettings)
    }
  }
}

module privateEndpoint '../private-endpoint/main.bicep' = if (!empty(privateEndpointSubnetId) && !isConsumption) {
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
output storageAccountId string = storage.id

