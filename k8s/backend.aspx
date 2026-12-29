<%@ Page Language="C#" %>
<%@ Import Namespace="NLog" %>
<%@ Import Namespace="System.Diagnostics" %>
<script runat="server">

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
                    new NLog.Layouts.JsonAttribute("service", "apm-lab-backend-win"),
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
                FileName = dir + @"\backend-win.log",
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

    protected void Page_Load(object sender, EventArgs e)
    {
        Response.ContentType = "application/json";
        var logger = GetLogger();
        var tenant = Request.QueryString["tenant"] ?? "clinica-sintetica-a";
        var protocolo = Request.QueryString["protocolo"] ?? "LAUDO-0000";
        var delayMs = 120;
        int.TryParse(Request.QueryString["delayMs"] ?? "120", out delayMs);
        if (delayMs < 0) delayMs = 0;
        if (delayMs > 5000) delayMs = 5000;
        var forceError = Request.QueryString["error"] == "1";

        Log(logger, NLog.LogLevel.Info,
            "backendwin.exame.recebido protocolo=" + protocolo + " tenant=" + tenant + " node=" + Environment.MachineName, tenant);

        var sw = Stopwatch.StartNew();

        if (forceError)
        {
            System.Threading.Thread.Sleep(delayMs);
            Log(logger, NLog.LogLevel.Error,
                "backendwin.exame.falhou protocolo=" + protocolo + " tenant=" + tenant + " motivo=erro-simulado", tenant);
            Response.TrySkipIisCustomErrors = true;
            Response.StatusCode = 500;
            Response.Write("{\"ok\":false,\"role\":\"backend-windows\",\"node\":\"" + Environment.MachineName +
                           "\",\"protocolo\":\"" + protocolo + "\",\"error\":\"synthetic\"}");
            return;
        }

        System.Threading.Thread.Sleep(delayMs);
        sw.Stop();

        Log(logger, NLog.LogLevel.Info,
            "backendwin.exame.registrado protocolo=" + protocolo + " tenant=" + tenant + " ms=" + sw.ElapsedMilliseconds, tenant);

        Response.Write("{\"ok\":true,\"role\":\"backend-windows\",\"node\":\"" + Environment.MachineName +
                       "\",\"tenant\":\"" + tenant + "\",\"protocolo\":\"" + protocolo +
                       "\",\"ms\":" + sw.ElapsedMilliseconds +
                       ",\"registradoEm\":\"" + DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ") + "\"}");
    }
</script>
