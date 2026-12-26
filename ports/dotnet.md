# ORDA for .NET: API sketch (not implemented)

Namespace `Orda`. `HttpClient` + `System.Text.Json`, no other dependencies.

```csharp
await using var db = await Connection.OpenAsync("https://host", new { name = "Henry", password },
    new ConnectionOptions { Session = new FileSession("4d-session.json") });

await using var st = db.Prepare("Employee", "salary > :min", columns: ["ID", "lastName", "employer.name"], order: "lastName");
await foreach (Row row in st.ExecuteAsync(new { min = 20000 }))
    Console.WriteLine(row.Get<string>("lastName"));
```

- Set `UseCookies = false` on the handler; the client manages the cookie so that it can be shared and saved.
- `ExecuteAsync` returns `IAsyncEnumerable<Row>`. Disposing it early must release the entity set.
- Map 4D `date` to `DateOnly`, `long64` to `long`, `number` to `double`.
- Accept a `CancellationToken` everywhere. A cancelled write has an unknown outcome: raise `NetworkException`.
- `System.Text.Json` escapes `'` and `"` as `\u0027` and `\u0022` by default, which is the form `$params` needs.
  The case of its other hex digits may differ from the vectors, so test against them.
