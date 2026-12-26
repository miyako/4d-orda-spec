# ORDA client spec

Rules, test vectors and a mock server for libraries that query and update a 4D datastore over REST.
**Unofficial; not affiliated with 4D.** ORDA and 4D are 4D's names.

| Language | Repo | State |
|---|---|---|
| Python | `orda-python` | working prototype |
| PHP | `orda-php` | working prototype |
| .NET | `orda-dotnet` | API sketch: [ports/dotnet.md](ports/dotnet.md) |
| Swift | `orda-swift` | API sketch: [ports/swift.md](ports/swift.md) |
| C | `orda-c` | API sketch: [ports/c.md](ports/c.md) |

**Not yet verified against a real 4D server.** The mock was written from 4D's public documentation. To check
a server, run `python3 -m orda.probe` from `orda-python`.

These are native clients: PDO-style API, 4D query syntax, no SQL. They are not PDO, ADO.NET or ODBC drivers.

## What maps from PDO_4D, and what does not

| PDO_4D | here |
|---|---|
| `SELECT cols FROM t WHERE ... ORDER BY` | `prepare(class, filter, columns, order)` |
| `:named` and positional parameters | same; converted to 4D's `:1` + `$params` |
| N->1 `JOIN` | dotted path: `employer.name` |
| cursor | entity set on the server, released automatically |
| `INSERT`, `UPDATE` by key | `insert`, `update` (optimistic locking built in) |
| `DELETE WHERE` | `delete_where` |
| `SUM`, `COUNT`, ... | `compute`: one function on one attribute |
| `DISTINCT` | `distinct` on one attribute |
| calling a 4D method | `call()` on an exposed function |
| `BEGIN` ... `COMMIT` | **no equivalent.** `save_many(atomic=True)` covers one class in one request; otherwise use a 4D function |
| `UPDATE ... WHERE` | no equivalent: read then `save_many`, or a 4D function |
| `GROUP BY`, sub-queries, joins without a relation, DDL | no equivalent: write a 4D function |

Method names are the Python ones; other languages follow their own naming style.

## Decisions every port must keep

1. **One session, many processes.** The session cookie is the login, may hold a 4D licence, and lives at
   least 60 minutes. Persist it, and hold a lock while logging in, so that expiry does not make every
   worker open its own. Never save the guest cookie that arrives with a 401.
2. **`__ERROR` wins over everything.** The documented `$atomic` failure carries `__STATUS.success: true`
   next to `__ERROR`. Check the body even on HTTP 200.
3. **Values travel in `$params`, never in the filter.** Inside it `'` is `\u0027` and `"` is `\u0022`.
4. **`@` is a wildcard for `=`, even in bound values.** `email = :1` bound to `@` matches every row. Use
   `===` for exact matches, above all for logins and e-mail addresses. The client does not rewrite `=`,
   because 4D developers rely on it.
5. **Page through an entity set**, not with bare `$skip`, or rows shift while they are read. Entities
   deleted meanwhile come back empty and are skipped.
6. **Never repeat a write automatically** after a network failure.
7. **A lost session loses its locks.** Report it; do not silently log in again.
8. **Dates** are sent as `d!m!yyyy`, which carries no time zone; `0!0!0` is null.
9. **Unfetched values stay visible.** `Ref` and `Deferred` instead of surprise requests.

## Still unverified (the probe covers those marked *)

- * dates bound in `$params` are sent as `YYYY-MM-DDT00:00:00Z`; a server's time zone could shift the day
- * `===` over REST: documented for ORDA `query()`, absent from the REST comparator table
- * `'` rather than `"` around `$filter`, with `\u0027` for quotes inside it
- the response shape of a multi-entity save; `__ENTITIES` and a bare list are both accepted
- non-atomic `save_many`: one failure raises, although other items may have been saved. The payload is on the exception
- 4D Time attributes are returned as sent, with no conversion
- primary keys containing `/`, brackets or quotes; the escaping comes from observing 4D's web client

## Undocumented requests

4D's browser bundle also uses requests that are not in the public docs: `$findKey`, `$addToSet`,
`$maxEntities`, `$entityID`, `$progressWebInfo`, `$keepEntity`, and `POST $infos` to log out. Only the
last is used here, in `logout()`, and nothing else depends on it. No code was copied from the bundle; the
key-escaping rule and the logout request were learned by reading it.

## Writing a port

1. Implement the encoding rules and pass every case in `conformance/vectors.json`.
2. Implement the connection, then the statement, against `python3 conformance/mock4d.py`. Run it again with
   `--legacy`, which behaves like servers before 4D 21 R4.
3. Copy the scenarios in `orda-python/tests/test_orda.py`.

Write each client natively. HTTP and JSON are available everywhere, and one compiled core wrapped by every
language would bring back the per-platform builds that PDO_4D needed.

Each language repo keeps a copy of `conformance/` in `tests/spec/`, so it can be tested alone. Change files here
first, then copy them across.
