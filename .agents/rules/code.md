# Code Rules

## Language

Always use English for code, comments, commit messages, branch names, and all communication — unless handling user-facing strings that are intentionally in another language.

## Comments

The code should be self-documenting. Avoid comments that restate what the code does. Only add comments to:
- Flag dangerous decisions or non-obvious side effects
- Explain *why* something counterintuitive was done (not *what*)

Method/function documentation comments are encouraged — docstrings, Javadoc, JSDoc, Go doc comments, and their equivalents in other languages are valid and should be used to document exported/public APIs.

## Big Refactors

For any significant refactor or architectural change, always create a plan first and wait for explicit confirmation before touching any code. Present the plan clearly: what changes, why, and what the impact is.

## Unclear Actions

If there is no clear reference or established pattern for how to accomplish something, explain your intended approach and ask whether to proceed or do it differently. Never guess or silently pick an approach.

## Diagrams

Always use [Mermaid](https://mermaid.js.org) for any diagram that needs to be represented in a markdown file:

```markdown
​```mermaid
flowchart TD
    A[Client] --> B[Handler]
    B --> C[Service]
    C --> D[Repository]
​```
```

Supported diagram types include: `flowchart`, `sequenceDiagram`, `classDiagram`, `erDiagram`, `stateDiagram-v2`, and others. Choose the type that best represents the concept.

## Continuous Learning

At the end of every prompt execution, review the work done and identify any new approaches, patterns, or decisions that deviated from or extended the existing rules. List each one clearly and ask the user whether any of them should be incorporated into the rules files.
