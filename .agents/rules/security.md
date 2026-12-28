# Security Rules

These rules are language-agnostic. The examples are pseudocode; apply them with the idioms and libraries of the language at hand.

## Secrets and Credentials

Never hardcode credentials, tokens, API keys, or secrets in source code:

```text
# Bad
db_password = "supersecret"

# Good
db_password = env("DB_PASSWORD")
```

Always load secrets from environment variables or a secrets manager. Never commit `.env` files containing real values — only `.env.example` with placeholder values.

**Exception:** hardcoded credentials are acceptable in unit tests, where they represent controlled, fake values with no real access (e.g. `test_password = "test-password-123"`).

## Input Validation

Validate all input at system boundaries — HTTP handlers, message queue consumers, CLI arguments. Trust nothing from outside the process: declare the expected shape (required fields, types, ranges, lengths, allowed values) and reject anything else before it reaches business logic.

```text
CreateOrderRequest:
    user_id:    integer, required, > 0
    product_id: integer, required, > 0
    quantity:   integer, required, 1..100
```

Never validate input deep in the domain or infrastructure layers — do it once, at the entry point.

## SQL / NoSQL Injection

Never build queries via string formatting or concatenation:

```text
# Bad
query = "SELECT * FROM users WHERE id = " + id

# Good — parameterized
db.query("SELECT * FROM users WHERE id = ?", [id])
```

Always use parameterized queries, prepared statements, or a query builder that handles escaping.

## Logging Sensitive Data

Never log sensitive fields — tokens, passwords, national ID numbers, card numbers, PII:

```text
# Bad
log.info("user created", password=req.password, national_id=req.national_id)

# Good
log.info("user created", user_id=result.id)
```

When logging request/response bodies for debugging, always strip sensitive fields first.

## Dependencies

Depend on the minimum set of external packages needed. When adding a dependency:
- Pin it to an exact version, with a committed lockfile where the ecosystem has one
- Prefer well-maintained packages with a clear security track record
- Remove unused dependencies

## Cryptography

Never implement custom cryptographic algorithms or roll your own encryption:
- Use the standard library or a well-established, maintained crypto library for TLS and encryption
- For password hashing, use a dedicated password hashing function (Argon2id, scrypt or bcrypt) — never MD5, SHA1, or plain SHA256
- Generate tokens and secrets with a cryptographically secure random generator, never a general-purpose one
