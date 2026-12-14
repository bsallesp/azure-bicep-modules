# 1. Record architecture decisions

Date: 2026-12-14

## Status

Accepted

## Context

This repository is meant to be read as much as run. The interesting
choices — what was picked, what was rejected, and why — are easy to lose
in commit messages and code comments. Readers evaluating the design
should not have to reverse-engineer intent.

## Decision

We record significant architecture decisions as numbered Markdown files
in `docs/adr/`, following the lightweight format popularised by Michael
Nygard: title, date, status, context, decision, consequences.

- One decision per file, numbered sequentially (`0001-...`, `0002-...`).
- Records are immutable once accepted; a changed decision gets a new
  record that supersedes the old one, and the old one's status is updated
  to point at it.
- Small, reversible choices stay in code and commit messages. ADRs are
  for choices a future reader would otherwise have to guess at.

## Consequences

- Design intent is reviewable in pull requests, next to the code it
  describes.
- A small writing cost per significant decision, paid once.
- The `docs/adr/` directory becomes the first place to look when asking
  "why is it built this way?".
