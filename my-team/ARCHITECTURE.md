# [my-team] Architecture

> Template: the high-level design of the team's projects and how they communicate with each other. Keep it at the system level: each repo's own `ARCHITECTURE.md` covers its internals and links back here. The repo catalogue lives in [README.md](./README.md).

## Overview

[One or two paragraphs: what the system does end to end, its main parts, and the most important design decisions behind them.]

## Components

The role of each repo in the system. List every repo from the README's catalogue.

| Repo | Layer / role | Produces | Talks to |
|---|---|---|---|
| `[my-service]` | [API, worker, frontend, ...] | [HTTP API, events, image, package, ...] | `[my-library]`, [external service] |
| `[my-library]` | [shared library] | [package] | - |

## Dependencies

Build-time and code-level dependencies: which repo imports, extends or deploys which.

```mermaid
flowchart LR
    service["[my-service]"] --> library["[my-library]"]
```

## Runtime communication

How the projects talk to each other while running: requests, events, queues, shared storage. Show the main flows, not every call.

```mermaid
sequenceDiagram
    participant Client
    participant Service as [my-service]
    participant Store as [datastore]
    Client->>Service: [request]
    Service->>Store: [read / write]
    Service-->>Client: [response]
```

## Contracts

Interfaces between repos that must stay compatible: APIs, event schemas, SDK surfaces, shared config.

| Contract | Kind | Defined in | Consumed in |
|---|---|---|---|
| `[contract]` | [HTTP API / event / SDK / config] | `[repo/path]` | `[repo/path]` |

## Shared identifiers

Values that must agree across repos (env vars, cluster names, image tags, queue names, ...).

| Identifier | Defined in | Consumed in |
|---|---|---|
| `[IDENTIFIER]` | `[repo/path]` | `[repo/path]` |

## External services

Services and accounts the system relies on but does not own, including other teams' systems (see their `ARCHITECTURE.md` under `other-teams/`).

| Service | Used for | Owner |
|---|---|---|
| `[service]` | [what for] | [team or vendor] |
