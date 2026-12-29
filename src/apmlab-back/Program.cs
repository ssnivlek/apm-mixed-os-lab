using System.Diagnostics;
using Serilog;
using Serilog.Formatting.Compact;

var builder = WebApplication.CreateBuilder(args);

var loggerStyle = Environment.GetEnvironmentVariable("LAB_LOGGER_STYLE") ?? "json";

Log.Logger = loggerStyle.Equals("text", StringComparison.OrdinalIgnoreCase)
    ? new LoggerConfiguration()
        .MinimumLevel.Information()
        .Enrich.FromLogContext()
        .WriteTo.Console(outputTemplate: "{Timestamp:HH:mm:ss} [{Level:u3}] {Message:lj}{NewLine}{Exception}")
        .CreateLogger()
    : new LoggerConfiguration()
        .MinimumLevel.Information()
        .Enrich.FromLogContext()
        .WriteTo.Console(new RenderedCompactJsonFormatter())
        .CreateLogger();

builder.Host.UseSerilog();

var app = builder.Build();

var nodeName = Environment.GetEnvironmentVariable("NODE_NAME") ?? "unknown";
var isBackend = (Environment.GetEnvironmentVariable("LAB_ROLE") ?? "backend").Equals("backend", StringComparison.OrdinalIgnoreCase);

app.MapGet("/health", () => Results.Ok(new { status = "ok", node = nodeName, role = isBackend ? "backend-linux" : "frontend" }));

app.MapGet("/work", async (int? delayMs, HttpContext ctx) =>
{
    using var scope = app.Logger.BeginScope(new Dictionary<string, object> { ["tenant"] = "synthetic-tenant-a", ["requestId"] = ctx.TraceIdentifier });

    app.Logger.LogInformation("work.start role=backend tenant={Tenant} node={Node} delayMs={DelayMs}", "synthetic-tenant-a", nodeName, delayMs ?? 100);

    await Task.Delay(Math.Clamp(delayMs ?? 100, 0, 5000));

    app.Logger.LogInformation("work.end role=backend tenant={Tenant} node={Node}", "synthetic-tenant-a", nodeName);

    return Results.Ok(new
    {
        ok = true,
        role = "backend-linux",
        node = nodeName,
        activeSpan = Activity.Current is not null,
        traceId = Activity.Current?.TraceId.ToString(),
        spanId = Activity.Current?.SpanId.ToString()
    });
});

app.MapGet("/error", (HttpContext ctx) =>
{
    app.Logger.LogError("error.simulated requestId={RequestId}", ctx.TraceIdentifier);
    return Results.StatusCode(500);
});

app.MapGet("/out-of-span-log", (ILogger<Program> logger) =>
{
    Activity.Current = null;
    logger.LogInformation("out-of-span.synthetic role=backend node={Node}", nodeName);
    return Results.Ok(new { ok = true, logged = true, insideSpan = false });
});

app.Lifetime.ApplicationStarted.Register(() =>
{
    app.Logger.LogInformation("app.started role=backend node={Node} logger={Style}", nodeName, loggerStyle);
});

app.Run();
