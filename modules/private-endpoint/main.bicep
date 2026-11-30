@description('Private endpoint resource name.')
param name string

@description('Azure region for the private endpoint.')
param location string

@description('Resource id of the subnet that hosts the private endpoint. Must have privateEndpointNetworkPolicies disabled.')
param subnetId string

@description('Resource id of the PaaS service being privatised.')
param privateLinkServiceId string

@description('Sub-resource ids of the target service, for example ["vault"] or ["namespace"].')
@minLength(1)
param groupIds array

@description('Optional private DNS zone id. When empty, no DNS zone group is created and clients must resolve the private IP themselves.')
param dnsZoneId string = ''

@description('Tags applied to the private endpoint.')
param tags object = {}

resource endpoint 'Microsoft.Network/privateEndpoints@2023-11-01' = {
  name: name
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: '${name}-connection'
        properties: {
          privateLinkServiceId: privateLinkServiceId
          groupIds: groupIds
        }
      }
    ]
  }
}

resource dnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(dnsZoneId)) {
  parent: endpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config'
        properties: {
          privateDnsZoneId: dnsZoneId
        }
      }
    ]
  }
}

output id string = endpoint.id
output name string = endpoint.name
output privateIpAddress string = endpoint.properties.customDnsConfigs[0].ipAddresses[0]
