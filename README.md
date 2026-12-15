# azure-bicep-modules

Reusable, parameterized Bicep modules for the pieces I deploy most often: App Service, Functions, Service Bus, Key Vault and Azure SQL — each with an optional private endpoint.

Every module can be built and linted locally with `az bicep build` and `az bicep lint`; no subscription is required. The workflow file is kept as an example, but GitHub Actions are currently disabled in this repository.

## Architecture

```mermaid
flowchart TB
    subgraph examples[examples/]
        basic[basic<br/>one web app, public]
        full[full<br/>all five modules, private networking]
    end

    subgraph modules[modules/]
        app[app-service]
        fn[functions]
        sb[service-bus]
        kv[key-vault]
        sql[sql]
        pe[private-endpoint<br/>shared, optional]
    end

    basic --> app
    full --> app & fn & sb & kv & sql
    app -. privateEndpointSubnetId .-> pe
    fn -. premium only .-> pe
    sb -. premium only .-> pe
    kv -. privateEndpointSubnetId .-> pe
    sql -. privateEndpointSubnetId .-> pe
    pe -. optional .-> dns[(private DNS<br/>zone group)]
```

Every module is public by default; setting `privateEndpointSubnetId`
wires the shared private-endpoint module and turns public access off
where the resource supports it.

## Layout

```
modules/
  app-service/       plan + Linux web app, VNet integration, custom domain
  functions/         storage + plan + function app (consumption or premium)
  service-bus/       namespace + queues + topics
  key-vault/         vault with RBAC, firewall and purge protection
  sql/               server + database + firewall rules
  private-endpoint/  shared private endpoint + optional private DNS zone group
examples/
  basic/             one web app, public, minimum parameters
  full/              all five modules, private networking, Entra-only Service Bus auth
```

## Usage

```bicep
module api '../../modules/app-service/main.bicep' = {
  name: 'api'
  params: {
    planName: 'plan-orders-dev'
    name: 'app-orders-dev'
    location: resourceGroup().location
    linuxFxVersion: 'DOTNETCORE|10.0'
    skuName: 'B1'
    appSettings: {
      ASPNETCORE_ENVIRONMENT: 'Production'
      KEY_VAULT_URI: kv.outputs.vaultUri
    }
    tags: { environment: 'dev' }
  }
}
```

Deploy an example:

```bash
az group create -n rg-bicep-demo -l eastus
az deployment group create -g rg-bicep-demo -f examples/basic/main.bicep -p environment=dev
```

The full example needs a VNet with a private-endpoint subnet and a delegated integration subnet, plus four private DNS zones linked to it:

| Zone | Service |
|---|---|
| `privatelink.vaultcore.azure.net` | Key Vault |
| `privatelink.database.windows.net` | Azure SQL |
| `privatelink.servicebus.windows.net` | Service Bus |
| `privatelink.azurewebsites.net` | App Service / Functions |

## Modules

### app-service

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `planName` | string | — | Required |
| `name` | string | — | Required, globally unique host name |
| `location` | string | — | Required |
| `linuxFxVersion` | string | `DOTNETCORE\|10.0` | |
| `skuName` | `B1`/`B2`/`B3`/`S1`/`S2`/`P1v3` | `B1` | Smallest tier with always-on |
| `instanceCount` | int | `1` | 1–10 |
| `alwaysOn` | bool | `true` | |
| `appSettings` | object | `{}` | Secrets should come from Key Vault |
| `customDomain` | string | `''` | Must be pre-validated |
| `vnetIntegrationSubnetId` | string | `''` | Outbound VNet integration |
| `privateEndpointSubnetId` | string | `''` | Inbound private endpoint |
| `privateDnsZoneId` | string | `''` | `privatelink.azurewebsites.net` |
| `tags` | object | `{}` | |

Outputs: `id`, `name`, `defaultHostName`, `principalId`, `planId`.

### functions

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `name` | string | — | Required |
| `location` | string | — | Required |
| `hostingModel` | `consumption`/`premium` | `consumption` | Consumption cannot be privatised |
| `storageAccountName` | string | — | 3–24 lowercase characters |
| `linuxFxVersion` | string | `DOTNET-ISOLATED\|10.0` | |
| `premiumSkuName` | `EP1`/`EP2`/`EP3` | `EP1` | Ignored on consumption |
| `appSettings` | object | `{}` | |
| `applicationInsightsConnectionString` | string | `''` | Empty disables telemetry |
| `privateEndpointSubnetId` | string | `''` | Premium only |
| `privateDnsZoneId` | string | `''` | |
| `tags` | object | `{}` | |

Outputs: `id`, `name`, `defaultHostName`, `principalId`, `storageAccountId`.

### service-bus

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `name` | string | — | Required, globally unique |
| `location` | string | — | Required |
| `skuName` | `Standard`/`Premium` | `Standard` | Private endpoints require Premium |
| `capacity` | int | `1` | Messaging units, Premium only |
| `queues` | array | `[]` | `{ name, maxDeliveryCount?, maxSizeInMegabytes? }` |
| `topics` | array | `[]` | `{ name, maxSizeInMegabytes? }` |
| `disableLocalAuth` | bool | `false` | Set `true` to require Entra ID |
| `privateEndpointSubnetId` | string | `''` | Premium only |
| `privateDnsZoneId` | string | `''` | |
| `tags` | object | `{}` | |

Outputs: `id`, `name`, `endpoint`, `queueNames`, `topicNames`.

### key-vault

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `name` | string | — | 3–24 characters, globally unique |
| `location` | string | — | Required |
| `skuName` | `standard`/`premium` | `standard` | Premium adds HSM-backed keys |
| `enableRbacAuthorization` | bool | `true` | Prefer RBAC over access policies |
| `softDeleteRetentionInDays` | int | `7` | 7–90 |
| `enablePurgeProtection` | bool | `false` | Irreversible; enable in production |
| `publicNetworkAccess` | `Enabled`/`Disabled` | `Enabled` | `Disabled` with a private endpoint |
| `allowedIpAddresses` | array | `[]` | CIDR strings |
| `privateEndpointSubnetId` | string | `''` | |
| `privateDnsZoneId` | string | `''` | `privatelink.vaultcore.azure.net` |
| `tags` | object | `{}` | |

Outputs: `id`, `name`, `vaultUri`.

### sql

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `name` | string | — | Required, globally unique |
| `location` | string | — | Required |
| `administratorLogin` | string | `sqladmin` | |
| `administratorPassword` | secure string | — | Never commit it |
| `databaseName` | string | — | Required |
| `skuName` | `Basic`/`S0`/`S1`/`GP_S_Gen5`/`GP_Gen5` | `GP_S_Gen5` | Serverless pauses when idle |
| `capacity` | int | `1` | vCores, vCore SKUs only |
| `minCapacity` | int | `0` | Serverless minimum vCores |
| `autoPauseDelayInMinutes` | int | `60` | `-1` disables auto-pause |
| `useGeoRedundantBackup` | bool | `false` | |
| `firewallRules` | array | `[]` | `{ name, startIpAddress, endIpAddress }` |
| `privateEndpointSubnetId` | string | `''` | Disables public access when set |
| `privateDnsZoneId` | string | `''` | `privatelink.database.windows.net` |
| `tags` | object | `{}` | |

Outputs: `id`, `fullyQualifiedDomainName`, `databaseId`, `databaseName`.

### private-endpoint

Shared by every module above.

| Parameter | Type | Default | Notes |
|---|---|---|---|
| `name` | string | — | Required |
| `location` | string | — | Required |
| `subnetId` | string | — | Must have `privateEndpointNetworkPolicies: Disabled` |
| `privateLinkServiceId` | string | — | Resource id of the target |
| `groupIds` | array | — | `vault`, `sqlServer`, `namespace`, `sites` |
| `dnsZoneId` | string | `''` | Empty skips the DNS zone group |
| `tags` | object | `{}` | |

Outputs: `id`, `name`, `privateIpAddress`.

## Conventions

- **Minimum viable SKU by default.** `B1` for App Service, `GP_S_Gen5` with auto-pause for SQL, `Standard` for Service Bus. Premium is opt-in, and the module says why.
- **Private endpoints are optional per module**, not a separate parallel template. One switch (`privateEndpointSubnetId`) turns it on and flips public access off where the resource supports it.
- **Parameters are typed and validated** with `@allowed`, `@minValue`, `@maxValue` and `@minLength`, so a bad SKU fails at build time, not at deploy time.
- **No hardcoded environment URLs.** `bicepconfig.json` raises `no-hardcoded-env-urls` to error.
- **Names are length-safe.** Private endpoint names are truncated with `take()`, which keeps every generated name under the 64-character limit.

## Validation

Run the checks against every Bicep file without an Azure subscription.

PowerShell:

```powershell
$files = Get-ChildItem -Recurse -Filter *.bicep
foreach ($file in $files) {
  az bicep build --file $file.FullName --stdout | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Build failed: $($file.FullName)" }
  az bicep lint --file $file.FullName
  if ($LASTEXITCODE -ne 0) { throw "Lint failed: $($file.FullName)" }
}
```

Bash:

```bash
set -euo pipefail
while IFS= read -r -d '' file; do
  az bicep build --file "$file" --stdout >/dev/null
  az bicep lint --file "$file"
done < <(find . -name '*.bicep' -not -path './.git/*' -print0)
```

The GitHub Actions workflow contains the same checks, but Actions are currently disabled in this repository.

## License

MIT — see [LICENSE](LICENSE).

