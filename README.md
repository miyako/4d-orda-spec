# ORDA client spec

Unofficial rules, test vectors and a mock server for libraries that query and update a 4D datastore over REST.

| Language | Repo | Tested on |
|---|---|---|
| Python | [`orda-python`](https://github.com/miyako/4d-orda-python/) | Python 3.13, Linux |
| PHP | [`orda-php`](https://github.com/miyako/4d-orda-php/) | PHP 8.3, Linux |
| Go | [`orda-go`](https://github.com/miyako/4d-orda-go/) | Go 1.27, Linux |
| Rust | [`orda-rust`](https://github.com/miyako/4d-orda-rust/) | Rust 1.100, Linux |
| .NET | [`orda-dotnet`](https://github.com/miyako/4d-orda-dotnet/) | .NET 8, Linux |
| Swift | [`orda-swift`](https://github.com/miyako/4d-orda-swift/) | Swift 6.1, Linux; not yet built on Apple platforms |
| C | [`orda-c`](https://github.com/miyako/4d-orda-c/) | gcc and clang, Linux |

All are working prototypes.

**Partly verified against a real 4D server.** The mock was written from 4D's public documentation. On 26 December
2026 `python3 -m orda.probe`, from `orda-python`, confirmed the points below on one server, older than 21 R4 and
without a login. Run it against yours.

- Confirmed: `$catalog/$all` with `supportJSONEntityKey`, `Class[key]`, `$attributes`, paging through an entity set,
  the older `$method=release` as a fallback, bound numbers, `'` around `$filter` with `\u0027` and `\u0022` inside,
  sorting, filtering and combining entity sets, `INTERSECT`, `$queryplan` with `$querypath`, `$compute`, `$distinct`,
  and errors reported as HTTP 500 with an `errCode`.
- Not yet: bound text and dates, `@` against `===`, every kind of write, locks, files, functions, login and sessions.

These are native clients: PDO-style API, 4D query syntax, no SQL. They are not PDO, ADO.NET or ODBC drivers.

## What maps from PDO_4D, and what does not

| PDO_4D | here |
|---|---|
| `SELECT cols FROM t WHERE ... ORDER BY` | `prepare(class, filter, columns, order)` |
| `:named` and positional parameters | same; converted to 4D's `:1` + `$params` |
| N->1 `JOIN` | dotted path: `employer.name` |
| cursor | entity set on the server, released automatically |
| scrollable cursor, reusing a result | `select()`: a Selection to page, sort, filter and combine |
| `UNION`, `INTERSECT`, `EXCEPT` in one class | `union`, `intersection`, `difference` on Selections |
| `EXPLAIN` | `explain()` |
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
   worker open its own.
2. **A saved session belongs to one server and one login.** Look it up by something derived from the full
   credentials, password included, so that a wrong password finds nothing. Do not store the password or a
   plain hash of it: the reference clients use PBKDF2 with a random key kept beside the sessions. Create
   files readable by their owner only.
3. **Save a session only once it is proven**, by a successful request that a guest could not have made. A
   401 hands out a guest cookie, `$catalog/$all` answers guests, and `authentify()` returns HTTP 200 for a
   wrong password.
4. **`__ERROR` wins over everything.** The documented `$atomic` failure carries `__STATUS.success: true`
   next to `__ERROR`. Check the body even on HTTP 200.
5. **Values travel in `$params`, never in the filter.** Inside it `'` is `\u0027` and `"` is `\u0022`.
6. **`@` is a wildcard for `=`, even in bound values.** `email = :1` bound to `@` matches every row. Use
   `===` for exact matches, above all for logins and e-mail addresses. The client does not rewrite `=`,
   because 4D developers rely on it.
7. **Page through an entity set**, not with bare `$skip`, or rows shift while they are read. Entities
   deleted meanwhile come back empty and are skipped.
8. **Never repeat a write automatically** after a network failure. Check that the HTTP library does not either: when a
   kept-alive connection drops, libcurl sends any POST again by itself, and .NET one without a body.
9. **A lost session loses its locks.** Report it; do not silently log in again.
10. **Dates** are sent as `d!m!yyyy`, which carries no time zone; `0!0!0` is null.
11. **Unfetched values stay visible.** `Ref` and `Deferred` instead of surprise requests.
12. **Selections are immutable.** Every operation makes a new entity set and leaves the old one alone. Give
    each a way to be released, and never let a cursor release a set that a Selection owns.
13. **Integers stay exact.** Read `long`/`long64` into a 64-bit integer, never through a double, which loses
    precision above 2^53. A value that does not fit becomes text, not a rounded number. `number` is a double.
14. **Types follow relations.** `staff.hired` is a date because `hired` is one in the class that `staff` leads to
    (`EmployeeSelection` means `Employee`), and gives one value per entity.
15. **In a concurrent client, ignore a cookie that arrives late.** If the session changed while a request was under
    way, its `Set-Cookie` belongs to a guest and must not replace the new login. Allow one login at a time.
16. **Large files are streamed**, both ways. Rewind the upload if a 401 makes you send it again, and never
    write an error page into the caller's file.

## 4D versions

| Feature | From | What a client does |
|---|---|---|
| Calling data model functions | 18 R4 | must be marked `exposed` since 18 R5 |
| Force login by default, `authentify()` | 20 R6 | older or converted projects may need `login="directory"` |
| `$singleton` | 20 R6 | server error on older versions |
| Functions over GET (`onHTTPGet`) | 20 R7 | not used: calls are always POST |
| `POST {class}/$entityset/$release` | 21 R4 | falls back to the older `GET ...?$method=release` |
| Limits on entity sets (`Session.quotas`) | 21 R4 | release Selections early; a full quota is a server error |
| `Class[key]` addressing | not documented | used if the catalog reports `supportJSONEntityKey`, else `Class(key)` |

Sources: 4D's release notes, documentation and blog. Detect features where possible; do not compare version numbers.

## Still unverified (the probe covers those marked *)

- * dates bound in `$params` are sent as `YYYY-MM-DDT00:00:00Z`; a server's time zone could shift the day
- * `===` over REST: documented for ORDA `query()`, absent from the REST comparator table
- the response shape of a multi-entity save; `__ENTITIES` and a bare list are both accepted
- non-atomic `save_many`: one failure raises, although other items may have been saved. The payload is on the exception
- 4D Time attributes are returned as sent, with no conversion
- whether entity sets survive a new login; until known, treat a Selection as lost with its session
- how `long64` values beyond 2^53 are written by the server
- brackets in `Class[key]`: Swift's `URL` can only send them as `%5B` and `%5D`; all other clients send them as they are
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
3. Copy the scenarios from an existing client's tests, including the one where twelve workers find an expired session
   and must end up with one login. `/mock/expire` and `/mock/state` on the mock server are for that.
4. Test rule 8 against `python3 conformance/drop.py`, which answers a GET, then hangs up on a POST without a reply. It
   prints its port, and logs each request to stderr: after a GET and a write, the write must be there once.

Write each client natively. HTTP and JSON are available everywhere, and one compiled core wrapped by every
language would bring back the per-platform builds that PDO_4D needed.

Each language repo keeps a copy of `conformance/`, so it can be tested alone. Change files here first, commit, and run
`sh sync.sh`, which copies them into the client repos beside this one.
