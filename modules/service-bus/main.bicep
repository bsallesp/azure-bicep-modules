@description('Service Bus busNamespace name. Globally unique.')
@minLength(6)
@maxLength(50)
param name string

@description('Azure region.')
param location string

@description('busNamespace tier. Standard has queues and topics; Premium adds private endpoints, zones and larger messages.')
@allowed(['Standard', 'Premium'])
param skuName string = 'Standard'

@description('Premium messaging units. Ignored on Standard.')
@minValue(1)
@maxValue(16)
param capacity int = 1

@description('Queues to create inside the busNamespace.')
param queues array = []

@description('Topics to create inside the busNamespace.')
param topics array = []

@description('Disable local SAS authentication and require Entra ID. Recommended for production.')
param disableLocalAuth bool = false

@description('Subnet id for an optional private endpoint. Premium only.')
param privateEndpointSubnetId string = ''

@description('Private DNS zone id (privatelink.servicebus.windows.net) used by the private endpoint.')
param privateDnsZoneId string = ''

@description('Tags applied to every resource.')
param tags object = {}

var isPremium = skuName == 'Premium'

resource busNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: name
  location: location
  tags: tags
  sku: {
    name: skuName
    tier: skuName
    capacity: isPremium ? capacity : 0
  }
  properties: {
    disableLocalAuth: disableLocalAuth
    publicNetworkAccess: empty(privateEndpointSubnetId) ? 'Enabled' : 'Disabled'
    minimumTlsVersion: '1.2'
  }
}

resource queueResources 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = [
  for queue in queues: {
    parent: busNamespace
    name: queue.name
    properties: {
      maxDeliveryCount: queue.?maxDeliveryCount ?? 10
      deadLetteringOnMessageExpiration: true
      duplicateDetectionHistoryTimeWindow: 'PT10M'
      lockDuration: 'PT1M'
      maxSizeInMegabytes: queue.?maxSizeInMegabytes ?? 1024
    }
  }
]

resource topicResources 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = [
  for topic in topics: {
    parent: busNamespace
    name: topic.name
    properties: {
      maxSizeInMegabytes: topic.?maxSizeInMegabytes ?? 1024
      duplicateDetectionHistoryTimeWindow: 'PT10M'
    }
  }
]

module privateEndpoint '../private-endpoint/main.bicep' = if (!empty(privateEndpointSubnetId) && isPremium) {
  name: take('${name}-private-endpoint', 64)
  params: {
    name: take('pe-${name}', 64)
    location: location
    subnetId: privateEndpointSubnetId
    privateLinkServiceId: busNamespace.id
    groupIds: ['busNamespace']
    dnsZoneId: privateDnsZoneId
    tags: tags
  }
}

output id string = busNamespace.id
output name string = busNamespace.name
output endpoint string = busNamespace.properties.serviceBusEndpoint
output queueNames array = [for queue in queues: queue.name]
output topicNames array = [for topic in topics: topic.name]




