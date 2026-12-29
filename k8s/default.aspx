<%@ Page Language="C#" %>
<%@ Import Namespace="NLog" %>
<%@ Import Namespace="System.Net" %>
<%@ Import Namespace="System.IO" %>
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

    private static string Call(string baseUrl, string path, int timeoutMs)
    {
        var req = (HttpWebRequest)WebRequest.Create(baseUrl.TrimEnd('/') + path);
        req.Timeout = timeoutMs;
        req.ReadWriteTimeout = timeoutMs;
        req.Method = "GET";
        try
        {
            using (var resp = (HttpWebResponse)req.GetResponse())
            using (var sr = new StreamReader(resp.GetResponseStream()))
            {
                return sr.ReadToEnd();
            }
        }
        catch (WebException wex)
        {
            var resp = wex.Response as HttpWebResponse;
            if (resp != null)
            {
                using (var sr = new StreamReader(resp.GetResponseStream()))
                {
                    return "{\"ok\":false,\"status\":" + (int)resp.StatusCode + ",\"body\":" + NewtonsoftEscape(sr.ReadToEnd()) + "}";
                }
            }
            return "{\"ok\":false,\"error\":" + NewtonsoftEscape(wex.Message) + "}";
        }
        catch (Exception ex)
        {
            return "{\"ok\":false,\"error\":" + NewtonsoftEscape(ex.Message) + "}";
        }
    }

    private static string NewtonsoftEscape(string s)
    {
        if (s == null) return "\"\"";
        return "\"" + s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", " ").Replace("\n", " ") + "\"";
    }

    protected void Page_Load(object sender, EventArgs e)
    {
        Response.ContentType = "application/json";
        var logger = GetLogger();
        var tenant = Request.QueryString["tenant"] ?? "clinica-sintetica-a";
        var pac = Request.QueryString["pac"] ?? "paciente-sintetico";
        var tipo = Request.QueryString["tipo"] ?? "raio-x";
        var protocolo = Request.QueryString["protocolo"] ?? ("LAUDO-" + DateTime.Now.ToString("HHmmss"));
        var delayMs = Request.QueryString["delayMs"] ?? "200";
        var forceError = Request.QueryString["error"] == "1";

        Log(logger, NLog.LogLevel.Info,
            "exame.recebido protocolo=" + protocolo + " paciente=" + pac + " tipo=" + tipo + " tenant=" + tenant, tenant);

        if (forceError)
        {
            Log(logger, NLog.LogLevel.Error, "exame.falhou protocolo=" + protocolo + " tenant=" + tenant + " motivo=erro-simulado", tenant);
        }

        var linuxBase = Environment.GetEnvironmentVariable("BACKEND_URL");
        if (string.IsNullOrEmpty(linuxBase)) linuxBase = "http://apm-lab-backend.apm-lab-canary.svc.cluster.local";
        var winBase = Environment.GetEnvironmentVariable("BACKEND_WIN_URL");
        if (string.IsNullOrEmpty(winBase)) winBase = "http://apm-lab-backend-win.apm-lab-canary.svc.cluster.local";

        var qs = "?tenant=" + Server.UrlEncode(tenant) + "&protocolo=" + Server.UrlEncode(protocolo);
        var linuxPath = forceError
            ? "/error" + qs
            : "/work" + qs + "&delayMs=" + Server.UrlEncode(delayMs);
        var winPath = "/backend.aspx" + qs + "&delayMs=" + Server.UrlEncode(delayMs) + (forceError ? "&error=1" : "");

        var sw = Stopwatch.StartNew();
        var linuxBody = Call(linuxBase, linuxPath, 8000);
        var winBody = Call(winBase, winPath, 8000);
        sw.Stop();

        var linuxOk = linuxBody.IndexOf("\"ok\":true") >= 0 || linuxBody.IndexOf("work.start") >= 0 || linuxBody.IndexOf("activeSpan") >= 0;
        var winOk = winBody.IndexOf("\"ok\":true") >= 0;

        if (forceError)
        {
            Log(logger, NLog.LogLevel.Error,
                "exame.falhou protocolo=" + protocolo + " tenant=" + tenant + " linuxOk=False winOk=False ms=" + sw.ElapsedMilliseconds, tenant);
            Response.TrySkipIisCustomErrors = true;
            Response.StatusCode = 500;
        }
        else
        {
            Log(logger, NLog.LogLevel.Info,
                "exame.registrado protocolo=" + protocolo + " paciente=" + pac + " tipo=" + tipo + " tenant=" + tenant +
                " linuxOk=" + linuxOk + " winOk=" + winOk + " ms=" + sw.ElapsedMilliseconds, tenant);
        }

        var json = "{\"ok\":" + (forceError ? "false" : "true") +
                   ",\"role\":\"frontend-windows\",\"node\":\"" + Environment.MachineName +
                   "\",\"tenant\":\"" + tenant + "\",\"runtime\":\".NET Framework " + Environment.Version +
                   "\",\"iis\":true,\"ms\":" + sw.ElapsedMilliseconds +
                   ",\"exame\":{\"protocolo\":\"" + protocolo + "\",\"paciente\":\"" + pac + "\",\"tipo\":\"" + tipo +
                   "\",\"registradoEm\":\"" + DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ") + "\"}" +
                   ",\"backends\":{\"linux\":" + linuxBody + ",\"windows\":" + winBody + "}}";

        Response.Write(json);
    }
</script>
