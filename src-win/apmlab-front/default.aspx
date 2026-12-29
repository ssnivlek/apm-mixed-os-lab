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
                    new NLog.Layouts.JsonAttribute("service", "apm-lab-front-win"),
                    new NLog.Layouts.JsonAttribute("env", "lab"),
                    new NLog.Layouts.JsonAttribute("version", "1.0.0"),
                    new NLog.Layouts.JsonAttribute("node", "${event-properties:item=node}"),
                    new NLog.Layouts.JsonAttribute("tenant", "${event-properties:item=tenant}")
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

    private static void Log(Logger logger, NLog.LogLevel level, string message, string tenant)
    {
        var evt = new NLog.LogEventInfo(level, logger.Name, message);
        evt.Properties["node"] = Environment.MachineName;
        evt.Properties["tenant"] = tenant;
        logger.Log(evt);
    }

    protected async void Page_Load(object sender, EventArgs e)
    {
        Response.ContentType = "application/json";
        var logger = GetLogger();
        var tenant = Request.QueryString["tenant"] ?? "clinica-sintetica-a";
        var delayMs = Request.QueryString["delayMs"] ?? "150";
        var forceError = Request.QueryString["error"] == "1";

        Log(logger, NLog.LogLevel.Info, "front.request.start node=" + Environment.MachineName + " tenant=" + tenant, tenant);

        if (forceError)
        {
            Log(logger, NLog.LogLevel.Error, "front.synthetic.failure tenant=" + tenant, tenant);
            Response.StatusCode = 500;
            Response.Write("{\"ok\":false,\"role\":\"frontend-windows\",\"error\":\"synthetic\"}");
            return;
        }

        var backendBase = Environment.GetEnvironmentVariable("BACKEND_URL")
            ?? "http://apm-lab-backend.apm-lab-canary.svc.cluster.local";

        int backendStatus = -1;
        string backendBody = null;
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
            Log(logger, NLog.LogLevel.Error, "front.backend.failed tenant=" + tenant + " err=" + ex.Message, tenant);
        }
        sw.Stop();

        Log(logger, NLog.LogLevel.Info,
            string.Format(System.Globalization.CultureInfo.InvariantCulture,
                "front.request.end tenant={0} backendStatus={1} ms={2}", tenant, backendStatus, sw.ElapsedMilliseconds), tenant);

        var traceId = "correlation-unavailable";
        try { traceId = Datadog.Trace.CorrelationIdentifier.TraceId.ToString(); } catch { }

        var json = string.Format(
            System.Globalization.CultureInfo.InvariantCulture,
            "{{\"ok\":true,\"role\":\"frontend-windows\",\"node\":\"{0}\",\"tenant\":\"{1}\",\"runtime\":\".NET Framework {2}\",\"iis\":true,\"backendStatus\":{3},\"backendMs\":{4},\"traceId\":\"{5}\",\"backend\":{6}}}",
            Environment.MachineName,
            tenant,
            Environment.Version.ToString(),
            backendStatus,
            sw.ElapsedMilliseconds,
            traceId,
            backendBody ?? "null");

        Response.Write(json);
    }
</script>
