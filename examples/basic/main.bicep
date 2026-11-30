// Minimum viable deployment: one web app on a Basic plan, no private networking.
// Deploy with: az deployment group create -g <rg> -f examples/basic/main.bicep -p environment=dev

targetScope = 'resourceGroup'

@description('Short suffix for every resource name.')
@minLength(3)
@maxLength(10)
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

var suffix = 'bicep-${environment}'

module webApp '../../modules/app-service/main.bicep' = {
  name: 'app-service'
  params: {
    planName: 'plan-${suffix}'
    name: 'app-${suffix}'
    location: location
    linuxFxVersion: 'DOTNETCORE|10.0'
    skuName: 'B1'
    appSettings: {
      ASPNETCORE_ENVIRONMENT: 'Production'
    }
    tags: {
      environment: environment
      example: 'basic'
    }
  }
}

output hostName string = webApp.outputs.defaultHostName
output principalId string = webApp.outputs.principalId
