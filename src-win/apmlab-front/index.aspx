<%@ Page Language="C#" %>
<%@ Import Namespace="System.Net" %>
<script runat="server">
    // Identificadores do RUM browser SDK vêm do deploy (nenhum token/ID fica no repositório).
    protected string RumApplicationId = System.Environment.GetEnvironmentVariable("DD_RUM_APPLICATION_ID") ?? "";
    protected string RumClientToken = System.Environment.GetEnvironmentVariable("DD_RUM_CLIENT_TOKEN") ?? "";
    protected string RumRemoteConfigId = System.Environment.GetEnvironmentVariable("DD_RUM_REMOTE_CONFIGURATION_ID") ?? "";

    protected void Page_Load(object sender, EventArgs e)
    {
        Response.ContentType = "text/html; charset=utf-8";
    }
</script>
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8" />
<title>APM Lab - Front (Web Forms)</title>
<script>
  (function(h,o,u,n,d) {
    h=h[d]=h[d]||{q:[],onReady:function(c){h.q.push(c)}}
    d=o.createElement(u);d.async=1;d.src=n;d.crossOrigin=''
    n=o.getElementsByTagName(u)[0];n.parentNode.insertBefore(d,n)
  })(window,document,'script','https://www.datadoghq-browser-agent.com/us1/v7/datadog-rum.js','DD_RUM')
  window.DD_RUM.onReady(function() {
    window.DD_RUM.init({
        applicationId: '<%= RumApplicationId %>',
        clientToken: '<%= RumClientToken %>',
        remoteConfiguration: { id: '<%= RumRemoteConfigId %>' },
        site: 'datadoghq.com',
        service: 'apm-lab-front-win',
        env: 'lab',
        version: '1.0.0',
        sessionSampleRate: 100,
        sessionReplaySampleRate: 20,
        trackResources: true,
        trackUserInteractions: true,
        trackLongTasks: true,
        allowedTracingUrls: [window.location.origin]
    });
  })
</script>
<style>
  body { font-family: -apple-system, Segoe UI, sans-serif; margin: 2rem; }
  button { padding: .6rem 1rem; margin-right: .5rem; cursor: pointer; }
  pre { background: #f4f4f4; padding: 1rem; border-radius: 6px; min-height: 4rem; }
</style>
</head>
<body>
<h1>APM Lab &mdash; Front Web Forms</h1>
<p>Front (.NET Framework 4.8 + IIS, container Windows) chamando o backend (.NET Core 6, pod Linux).</p>
<p>
  <button id="btn-laudo">Chamar backend (fluxo de laudo)</button>
  <button id="btn-erro">Forçar erro</button>
  <button id="btn-rapido">Resposta rápida</button>
</p>
<pre id="out">aguardando...</pre>
<script>
  function mostrar(txt) { document.getElementById('out').textContent = txt; }

  async function chamar(url) {
    mostrar('chamando ' + url);
    try {
      const r = await fetch(url, { headers: { 'x-lab-click': '1' } });
      const t = await r.text();
      mostrar('HTTP ' + r.status + '\n' + t);
    } catch (e) {
      mostrar('erro: ' + e);
    }
  }

  document.getElementById('btn-laudo').addEventListener('click', () => chamar('/default.aspx?delayMs=350'));
  document.getElementById('btn-erro').addEventListener('click', () => chamar('/default.aspx?error=1'));
  document.getElementById('btn-rapido').addEventListener('click', () => chamar('/health.aspx'));
</script>
</body>
</html>
