# ORDA for C: API sketch (not implemented)

Header `orda.h`. libcurl plus one JSON library. C11, opaque handles, SQLite-style stepping.

```c
orda *db;
orda_stmt *st;
if (orda_open("https://host", "{\"name\":\"Henry\",\"password\":\"...\"}", "4d-session.json", &db) != ORDA_OK)
    fail(orda_errmsg(db));

orda_prepare(db, "Employee", "salary > :min", "ID,lastName,employer.name", "lastName", &st);
orda_bind_int64(st, ":min", 20000);
while ((rc = orda_step(st)) == ORDA_ROW)
    puts(orda_column_text(st, 1));
if (rc != ORDA_DONE) fail(orda_errmsg(db));
orda_finalize(st);      /* releases the entity set */
orda_close(db);         /* always call, even if orda_open failed */
```

- Return codes: `ORDA_OK`, `ORDA_ROW`, `ORDA_DONE`, `ORDA_MISUSE`, `ORDA_NETWORK`, `ORDA_SERVER`, `ORDA_AUTH`,
  `ORDA_NO_LICENSE`, `ORDA_STALE`, `ORDA_LOCKED`.
- Text is UTF-8 and belongs to the statement until the next `orda_step`.
- Dates come back as `YYYY-MM-DD` text. `orda_column_type` tells null, reference and deferred values apart.
- One handle per thread. Call `curl_global_init` once, from the application.
