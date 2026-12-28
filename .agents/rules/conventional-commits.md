# Conventional Commits v1.0.0

> Source: https://www.conventionalcommits.org/en/v1.0.0/
> License: Creative Commons — CC BY 3.0

## Summary

A lightweight convention on top of commit messages that provides an easy set of rules for creating an explicit commit history; which makes it easier to write automated tools on top of.

## Commit Structure

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

## Types

- `feat` — introduces a new feature
- `fix` — patches a bug
- `refactor` — restructures code without changing behavior or fixing a bug
- `chore` — maintenance tasks that don't affect production code (e.g. dependency updates, tooling)
- `docs` — documentation changes only
- `test` — adds or updates tests
- `perf` — improves performance without changing behavior
- `ci` — changes to CI configuration or scripts

## Specification

1. Commits MUST be prefixed with a type, which consists of a noun, `feat`, `fix`, etc., followed by the OPTIONAL scope, OPTIONAL `!`, and REQUIRED terminal colon and space.

2. The type `feat` MUST be used when a commit adds a new feature to your application or library.

3. The type `fix` MUST be used when a commit represents a bug fix for your application.

4. A scope MAY be provided after a type. A scope MUST consist of a noun describing a section of the codebase surrounded by parenthesis, e.g., `fix(parser):`.

5. A description MUST immediately follow the colon and space after the type/scope prefix. The description is a short summary of the code changes, e.g., _fix: array parsing issue when multiple spaces were contained in string_.

6. A longer commit body MAY be provided after the short description, providing additional contextual information about the code changes. The body MUST begin one blank line after the description.

7. A commit body is free-form and MAY consist of any number of newline separated paragraphs.

8. One or more footers MAY be provided one blank line after the body. Each footer MUST consist of a word token, followed by either a `:<space>` or `<space>#` separator, followed by a string value (inspired by the git trailer convention).

9. A footer's token MUST use `-` in place of whitespace characters, e.g., `Acked-by` (this helps differentiate the footer section from a multi-paragraph body).

10. A footer's value MAY contain spaces and newlines, and parsing MUST terminate when the next valid footer token/separator pair is observed.

11. Breaking changes MUST be indicated by a `!` immediately before the `:` in the type/scope prefix. The commit description SHALL be used to describe the breaking change.

12. Types other than `feat` and `fix` MAY be used in your commit messages, e.g., _docs: update ref docs_.

13. The units of information that make up Conventional Commits MUST NOT be treated as case-sensitive by implementors.

## Examples

**feat with `!` to indicate breaking change:**
```
feat!: send an email to the customer when a product is shipped
```

**feat with scope and `!`:**
```
feat(api)!: send an email to the customer when a product is shipped
```

**docs, no body:**
```
docs: correct spelling of CHANGELOG
```

**feat with scope:**
```
feat(lang): add Polish language
```

**fix with body and footers:**
```
fix: prevent racing of requests

Introduce a request id and a reference to latest request. Dismiss
incoming responses other than from latest request.

Remove timeouts which were used to mitigate the racing issue but are
obsolete now.

Reviewed-by: Z
Refs: #123
```

**revert with footer references:**
```
revert: let us never again speak of the noodle incident

Refs: 676104e, a215868
```

## Relation to SemVer

- `fix` → `PATCH` release
- `feat` → `MINOR` release
- `<type>!` (any type with `!`) → `MAJOR` release