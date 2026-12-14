# 2. Optional private endpoint per module, validate without a subscription

Date: 2026-12-14

## Status

Accepted

## Context

The same five resources (App Service, Functions, Service Bus,
Key Vault, Azure SQL) are deployed both ways in practice: public and
simple for dev/demo, private-networked for production. The usual
failure modes are parallel "private" copies of every template that
drift apart, or private networking bolted on so awkwardly that nobody
turns it on.

A second constraint: a module library is only trustworthy if every
change can be checked. Requiring an Azure subscription (and spend) to
validate a pull request would mean most changes are never validated.

## Decision

**Private networking is one optional switch per module.**
`privateEndpointSubnetId` (plus `privateDnsZoneId`) defaults to empty
= public. Setting it wires the shared `private-endpoint` module and
flips public network access off where the resource supports it. There
are no separate private variants of any module. Where a SKU cannot be
privatised (Functions consumption, Service Bus Standard), the module
says so in its parameters instead of failing mysteriously at deploy
time.

**Every module validates without a subscription.** CI runs
`az bicep build` and `az bicep lint` over every `.bicep` file,
including examples; typed/validated parameters make bad SKUs and
lengths fail at build time.

## Consequences

- One template per resource to maintain; public and private
  deployments cannot drift.
- Consumers who want private networking must supply the surrounding
  pieces (VNet subnets, private DNS zones) — the full example shows
  the expected shape.
- Build/lint validation catches syntax, type and lint errors, not
  deploy-time policy or quota problems. That residual risk is
  accepted and stated, rather than hidden.
