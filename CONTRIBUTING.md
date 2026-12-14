# Contributing

Thanks for looking. These are reusable, parameterized Bicep modules
for App Service, Functions, Service Bus, Key Vault and Azure SQL —
each with an optional private endpoint.

## Validate

No Azure subscription is needed to validate a change:

```bash
az bicep build --file modules/sql/main.bicep
az bicep lint  --file modules/sql/main.bicep
```

CI runs `az bicep build` and `az bicep lint` against every `.bicep`
file in the repository, including the examples. Run both locally on
every file you touch before opening a PR.

To try an example end to end (needs a subscription):

```bash
az group create -n rg-bicep-demo -l eastus
az deployment group create -g rg-bicep-demo -f examples/basic/main.bicep -p environment=dev
```

## Ground rules

- **Private endpoints stay optional per module.** One switch
  (`privateEndpointSubnetId`) turns it on; do not fork modules into
  public/private variants
  (see `docs/adr/0002-optional-private-endpoint-per-module.md`).
- **Minimum viable SKU by default**, premium opt-in with a comment
  saying why.
- **Parameters are typed and validated** (`@allowed`, `@minValue`,
  `@maxValue`, `@minLength`) so bad input fails at build time.
- **No hardcoded environment URLs** — `bicepconfig.json` raises
  `no-hardcoded-env-urls` to error; keep it that way.
- **Names are length-safe** (truncate with `take()` where a generated
  name could exceed limits).
- New parameters need a row in the module's README table, and new
  modules need an example or a note on why not.

## Pull requests

- One logical change per PR, with a short description of what and why.
- `az bicep build` + `az bicep lint` clean on every touched file.
- Significant design choices get an ADR in `docs/adr/` (see ADR 0001).

## Issues

Bug reports and ideas are welcome as GitHub issues. For security
problems, follow [SECURITY.md](SECURITY.md) instead of opening a
public issue.
