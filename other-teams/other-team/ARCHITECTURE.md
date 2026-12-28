# [other-team] Architecture

> Template: for a team you integrate with but do not own, document only what matters to [my-team]: the parts of their system you touch and how the two sides communicate. Their own docs stay the source of truth for their internals.

## Overview

[One paragraph: what their system does, and which parts of it [my-team] depends on or serves.]

## Integration

```mermaid
flowchart LR
    ours["[my-service]"] -->|"[HTTP API / event / SDK]"| theirs["[their-service]"]
```

## Contracts

| Contract | Kind | Owned by | Defined in | Consumed in |
|---|---|---|---|---|
| `[contract]` | [HTTP API / event / SDK / config] | [their team / ours] | `[repo/path]` | `[repo/path]` |
