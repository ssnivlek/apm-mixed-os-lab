<%@ Page Language="C#" %>
<%@ Import Namespace="System" %>
<script runat="server">
    protected void Page_Load(object sender, EventArgs e) { Response.ContentType = "text/html; charset=utf-8"; }
</script>
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Laudo Lab &mdash; Front (Web Forms + IIS, Windows)</title>
<script>
  (function(h,o,u,n,d) {
    h=h[d]=h[d]||{q:[],onReady:function(c){h.q.push(c)}}
    d=o.createElement(u);d.async=1;d.src=n;d.crossOrigin=''
    n=o.getElementsByTagName(u)[0];n.parentNode.insertBefore(d,n)
  })(window,document,'script','https://www.datadoghq-browser-agent.com/us1/v7/datadog-rum.js','DD_RUM')
  window.DD_RUM.onReady(function() {
    window.DD_RUM.init({
        applicationId: '<RUM_APP_ID>',
        clientToken: '<RUM_CLIENT_TOKEN>',
        remoteConfiguration: { id: '<RUM_REMOTE_CONFIG_ID>' },
        site: 'datadoghq.com',
        service: 'apm-lab-front-win', env: 'lab', version: '1.0.0',
        sessionSampleRate: 100, sessionReplaySampleRate: 100,
        trackResources: true, trackUserInteractions: true, trackLongTasks: true,
        allowedTracingUrls: [window.location.origin]
    });
  })
</script>
<style>
  * { box-sizing: border-box; }
  body { font-family: -apple-system, "Segoe UI", sans-serif; background: #f0f2f5; margin: 0; padding: 2rem; color: #1a1a2e; }
  .card { max-width: 680px; margin: 0 auto 1.5rem; background: #fff; border-radius: 12px; padding: 1.5rem 2rem; box-shadow: 0 2px 12px rgba(0,0,0,.08); }
  h1 { margin: 0 0 .25rem; font-size: 1.4rem; } 
  .sub { color: #666; margin: 0 0 1.25rem; font-size: .85rem; }
  label { display: block; font-weight: 600; margin: .75rem 0 .25rem; font-size: .85rem; }
  input, select { width: 100%; padding: .6rem .8rem; border: 1px solid #ccd; border-radius: 8px; font-size: .95rem; }
  button { margin-top: 1.25rem; padding: .7rem 1.6rem; background: #6c2bd9; color: #fff; border: 0; border-radius: 8px; font-size: 1rem; cursor: pointer; }
  button:hover { background: #5a1fc4; }
  button.err { background: #c0392b; margin-left: .6rem; }
  #hist { list-style: none; margin: 0; padding: 0; }
  #hist li { padding: .5rem .75rem; border-bottom: 1px solid #eee; font-family: ui-monospace, monospace; font-size: .8rem; }
  .ok { color: #1e8449; } .bad { color: #c0392b; }
  pre#out { background: #14141f; color: #9ff3c3; padding: 1rem; border-radius: 8px; min-height: 2.2rem; font-size: .85rem; white-space: pre-wrap; }
</style>
</head>
<body>
<div class="card">
  <h1>Laudo Lab</h1>
  <p class="sub">Front Web Forms (.NET Framework 4.8 + IIS) no node Windows chamando o backend .NET Core 6 no node Linux. RUM + APM + logs correlacionados.</p>
  <label for="pac">Nome do paciente (sintético)</label>
  <input id="pac" value="Paciente Sintético 01" />
  <label for="tipo">Tipo de exame</label>
  <select id="tipo">
    <option value="raio-x">Raio-X</option>
    <option value="tomografia">Tomografia</option>
    <option value="ultrassom">Ultrassom</option>
    <option value="mamografia">Mamografia</option>
  </select>
  <label for="tenant">Clínica (tenant)</label>
  <select id="tenant">
    <option value="clinica-alvorada">Clínica Alvorada</option>
    <option value="clinica-bela-vista">Clínica Bela Vista</option>
    <option value="hospital-central">Hospital Central</option>
  </select>
  <button id="btn-enviar">Enviar exame</button>
  <button id="btn-erro" class="err">Forçar erro</button>
</div>
<div class="card">
  <label>Histórico de envios (desta sessão)</label>
  <ul id="hist"></ul>
  <pre id="out">pronto.</pre>
</div>
<script>
  const n = () => Math.floor(1000 + Math.random()*9000);
  function hist(txt, ok) {
    const li = document.createElement('li');
    li.textContent = txt;
    li.className = ok ? 'ok' : 'bad';
    document.getElementById('hist').prepend(li);
  }
  async function enviar(forceErr) {
    const pac = document.getElementById('pac').value || 'Paciente Sintético';
    const tipo = document.getElementById('tipo').value;
    const tenant = document.getElementById('tenant').value;
    const protocolo = 'LAUDO-' + n();
    const url = '/default.aspx?delayMs=' + (forceErr ? 50 : 300) + '&tenant=' + encodeURIComponent(tenant) +
                '&pac=' + encodeURIComponent(pac) + '&tipo=' + encodeURIComponent(tipo) + '&protocolo=' + protocolo + (forceErr ? '&error=1' : '');
    document.getElementById('out').textContent = 'enviando ' + protocolo + ' (' + tipo + ', ' + tenant + ')...';
    try {
      const r = await fetch(url, { headers: { 'x-lab': '1' } });
      const t = await r.text();
      document.getElementById('out').textContent = 'HTTP ' + r.status + ' | ' + t;
      hist(new Date().toLocaleTimeString('pt-BR') + '  ' + protocolo + '  ' + pac + ' (' + tipo + ')  ->  ' + r.status, r.ok);
    } catch (e) {
      document.getElementById('out').textContent = 'erro de rede: ' + e;
      hist(new Date().toLocaleTimeString('pt-BR') + '  ' + protocolo + '  ->  FALHA', false);
    }
  }
  document.getElementById('btn-enviar').addEventListener('click', () => enviar(false));
  document.getElementById('btn-erro').addEventListener('click', () => enviar(true));
  setTimeout(() => enviar(false), 1200);
  setTimeout(() => enviar(false), 4500);
</script>
</body>
</html>
