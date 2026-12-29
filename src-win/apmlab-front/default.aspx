<%@ Page Language="C#" Async="true" %>
<%@ Import Namespace="NLog" %>
<%@ Import Namespace="System.Net.Http" %>
<%@ Import Namespace="System.Diagnostics" %>
<script runat="server">

    private static readonly HttpClient Http = new HttpClient()
    {
        Timeout = TimeSpan.FromSeconds(10)
    };

    private static Logger _logger;
    private static readonly object LogLock = new object();

    private static Logger GetLogger()
    {
        if (_logger != null) return _logger;
        lock (LogLock)
        {
            if (_logger != null) return _logger;
            var config = new NLog.Config.LoggingConfiguration();
            var json = new NLog.Layouts.JsonLayout()
            {
                IncludeEventProperties = true,
                Attributes =
                {
                    new NLog.Layouts.JsonAttribute("timestamp", "${longdate}"),
                    new NLog.Layouts.JsonAttribute("level", "${level:uppercase=true}"),
                    new NLog.Layouts.JsonAttribute("message", "${message}"),
                    new NLog.Layouts.JsonAttribute("logger", "${logger}"),
                    new NLog.Layouts.JsonAttribute("dd.trace_id", "${dd.trace_id}"),
                    new NLog.Layouts.JsonAttribute("dd.span_id", "${dd.span_id}"),
                    new NLog.Layouts.JsonAttribute("service", "apm-lab-frontend"),
                    new NLog.Layouts.JsonAttribute("env", "lab"),
                    new NLog.Layouts.JsonAttribute("version", "1.0.0"),
                    new NLog.Layouts.JsonAttribute("node", "${event-properties:item=node}")
                }
            };
            var dir = @"C:\inetpub\logs\app";
            if (!System.IO.Directory.Exists(dir)) System.IO.Directory.CreateDirectory(dir);
            var target = new NLog.Targets.FileTarget()
            {
                FileName = dir + @"\app.log",
                Layout = json,
                KeepFileOpen = true,
                ConcurrentWrites = false
            };
            config.AddRule(NLog.LogLevel.Info, NLog.LogLevel.Fatal, target);
            LogManager.Configuration = config;
            _logger = LogManager.GetCurrentClassLogger();
            return _logger;
        }
    }

    protected async void Page_Load(object sender, EventArgs e)
    {
        Response.ContentType = "application/json";
        var logger = GetLogger();

        var evtStart = new NLog.LogEventInfo(NLog.LogLevel.Info, logger.Name,
            "front.request.start node=" + Environment.MachineName);
        evtStart.Properties["node"] = Environment.MachineName;
        logger.Log(evtStart);

        var delayMs = "100";
        if (!string.IsNullOrEmpty(Request.QueryString["delayMs"])) delayMs = Request.QueryString["delayMs"];

        var backendBase = Environment.GetEnvironmentVariable("BACKEND_URL")
            ?? "http://apm-lab-backend.apm-lab-canary.svc.cluster.local";

        string backendBody = null;
        int backendStatus = -1;
        var sw = Stopwatch.StartNew();
        try
        {
            var resp = await Http.GetAsync(backendBase.TrimEnd('/') + "/work?delayMs=" + delayMs);
            backendStatus = (int)resp.StatusCode;
            backendBody = await resp.Content.ReadAsStringAsync();
        }
        catch (Exception ex)
        {
            backendStatus = -2;
            backendBody = ex.Message;
        }
        sw.Stop();

        var evtEnd = new NLog.LogEventInfo(NLog.LogLevel.Info, logger.Name,
            string.Format(System.Globalization.CultureInfo.InvariantCulture,
                "front.request.end node={0} backendStatus={1} ms={2}", Environment.MachineName, backendStatus, sw.ElapsedMilliseconds));
        evtEnd.Properties["node"] = Environment.MachineName;
        logger.Log(evtEnd);

        var traceId = string.Empty;
        try { traceId = Datadog.Trace.CorrelationIdentifier.TraceId.ToString(); }
        catch { traceId = "correlation-unavailable"; }

        var json = string.Format(
            System.Globalization.CultureInfo.InvariantCulture,
            "{{\"ok\":true,\"role\":\"frontend-windows\",\"node\":\"{0}\",\"runtime\":\".NET Framework {1}\",\"iis\":true,\"backendStatus\":{2},\"backendMs\":{3},\"traceId\":\"{4}\"}}",
            Environment.MachineName,
            Environment.Version.ToString(),
            backendStatus,
            sw.ElapsedMilliseconds,
            traceId);

        Response.Write(json);
    }
</script>
