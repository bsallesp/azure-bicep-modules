@description('Azure SQL logical server name. Globally unique.')
@minLength(3)
@maxLength(63)
param name string

@description('Azure region.')
param location string

@description('SQL administrator login.')
param administratorLogin string = 'sqladmin'

@description('SQL administrator password. Pass it from Key Vault or a secret store, never commit it.')
@secure()
param administratorPassword string

@description('Database name.')
param databaseName string

@description('Database SKU. Serverless GP_S_Gen5 keeps idle cost near zero; S0/Basic are cheaper only for tiny, always-on workloads.')
@allowed([
  'Basic'
  'S0'
  'S1'
  'GP_S_Gen5'
  'GP_Gen5'
])
param skuName string = 'GP_S_Gen5'

@description('vCore capacity for vCore SKUs; ignored by DTU SKUs.')
@minValue(1)
@maxValue(8)
param capacity int = 1

@description('Serverless minimum vCores, used only with GP_S_Gen5.')
@minValue(0)
@maxValue(4)
param minCapacity int = 0

@description('Minutes of inactivity before a serverless database pauses. -1 disables auto-pause.')
@minValue(-1)
@maxValue(10080)
param autoPauseDelayInMinutes int = 60

@description('Enable geo-redundant backup storage. Recommended for production, not for demos.')
param useGeoRedundantBackup bool = false

@description('Firewall rules as IpV4 ranges. An empty array means no IPv4 rules; use the private endpoint for real workloads.')
param firewallRules array = []

@description('Subnet id for an optional private endpoint. Empty disables the private endpoint.')
param privateEndpointSubnetId string = ''

@description('Private DNS zone id (privatelink.database.windows.net) used by the private endpoint.')
param privateDnsZoneId string = ''

@description('Tags applied to every resource.')
param tags object = {}

var isServerless = skuName == 'GP_S_Gen5'
var isDtu = skuName == 'Basic' || skuName == 'S0' || skuName == 'S1'

resource server 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: name
  location: location
  tags: tags
  properties: {
    administratorLogin: administratorLogin
    administratorLoginPassword: administratorPassword
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: empty(privateEndpointSubnetId) ? 'Enabled' : 'Disabled'
  }
}

resource database 'Microsoft.Sql/servers/databases@2023-08-01-preview' = {
  parent: server
  name: databaseName
  location: location
  tags: tags
  sku: isDtu
    ? {
        name: skuName
        tier: skuName == 'Basic' ? 'Basic' : 'Standard'
      }
    : {
        name: skuName
        tier: isServerless ? 'GeneralPurpose' : 'GeneralPurpose'
        family: 'Gen5'
        capacity: capacity
      }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    zoneRedundant: false
    requestedBackupStorageRedundancy: useGeoRedundantBackup ? 'Geo' : 'Local'
    minCapacity: isServerless ? json('${minCapacity}') : null
    autoPauseDelay: isServerless ? autoPauseDelayInMinutes : -1
  }
}

resource allowAzureServices 'Microsoft.Sql/servers/firewallRules@2023-08-01-preview' = if (empty(privateEndpointSubnetId)) {
  parent: server
  name: 'AllowAllWindowsAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

resource customFirewallRules 'Microsoft.Sql/servers/firewallRules@2023-08-01-preview' = [
  for rule in firewallRules: {
    parent: server
    name: rule.name
    properties: {
      startIpAddress: rule.startIpAddress
      endIpAddress: rule.endIpAddress
    }
  }
]

module privateEndpoint '../private-endpoint/main.bicep' = if (!empty(privateEndpointSubnetId)) {
  name: take('${name}-private-endpoint', 64)
  params: {
    name: take('pe-${name}', 64)
    location: location
    subnetId: privateEndpointSubnetId
    privateLinkServiceId: server.id
    groupIds: ['sqlServer']
    dnsZoneId: privateDnsZoneId
    tags: tags
  }
}

output id string = server.id
output fullyQualifiedDomainName string = server.properties.fullyQualifiedDomainName
output databaseId string = database.id
output databaseName string = database.name


