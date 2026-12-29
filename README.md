# APM Mixed-OS Lab (Datadog)

Apps de laboratório para o piloto de APM Datadog em cluster Kubernetes misto (Linux + Windows).

- `Dockerfile.linux`: backend .NET Core 6 (reproduz o padrão de um cliente de saúde), Linux. Coletado por SSI (admission controller).
- `Dockerfile.windows`: front Web Forms (.NET Framework 4.8) + IIS em Windows container, com tracer Datadog .NET embutido na imagem (SSI não cobre pods Windows) e LogMonitor encaminhando o log NLog para stdout.

Build:
```
docker build -t <repo>/apm-lab-api-linux:1.0.0 -f Dockerfile.linux .
docker build -t <repo>/apm-lab-front-win:1.0.0 -f Dockerfile.windows .   # requer host Windows
```

Env esperados no deploy: `DD_SERVICE`, `DD_ENV`, `DD_VERSION`, `DD_TRACE_PROPAGATION_STYLE=tracecontext,datadog`; no Windows, `DD_AGENT_HOST` (status.hostIP) e `DD_TRACE_AGENT_PORT=8126` (TCP).

## Live demo (AKS)

Cluster `aks-apm-lab` no resource group `rg-apm-lab` (East US), com dois node pools:

| Node pool | SO | VM | Runtime |
|---|---|---|---|
| Linux (default) | Ubuntu, Kubernetes 1.37.2 | Standard_D2s_v5 | containerd |
| `win01` | Windows Server 2025 Datacenter | Standard_D4s_v5 | containerd 2.0.14 |

Datadog: chart `3.293.1` (Agent `7.86.3`), dois releases Helm no mesmo cluster — `datadog` (Linux, `values-linux.yaml`) e `datadog-win` (Windows, `values-windows.yaml`). O release Windows usa `existingClusterAgent.join: true` e entra no **mesmo Cluster Agent** do release Linux (um único Cluster Agent, um único `clusterName`).

Workloads de laboratório (`k8s/`):

- `k8s/30-backend-net6-linux.yaml`: pod backend .NET Core 6 no node pool Linux, coletado por **SSI** (admission controller do Cluster Agent injeta os init containers `datadog-lib-dotnet-init` + `datadog-init-apm-inject`; label `observability.datadoghq.com/ssi: enabled`).
- `k8s/40-frontend-win-webforms.yaml`: pod front Web Forms (.NET Framework 4.8) + IIS no node pool Windows, com **tracer 3.61.1 embutido na imagem** (SSI não cobre pods Windows; APM por TCP 8126) e **LogMonitor v2.2.2** (`LogMonitorConfig.json`) que faz stream dos logs NLog em JSON — com `dd.trace_id` / `dd.span_id` injetados por `DD_LOGS_INJECTION` — para o stdout do container, permitindo correlação log ↔ trace no Datadog.
- `k8s/50-front-lb.yaml`: Service `LoadBalancer` que expõe o front.
- `k8s/60-traffic-job.yaml`: Job de tráfego sintético no Linux (`/work`, `/error`, `/out-of-span-log`).
- `k8s/70-backend-win.yaml`: variação do front com `backend.aspx` montado via ConfigMap, usada para provar a correlação RUM → APM no mesmo host Windows.

**RUM**: a página `index.aspx` carrega o **RUM browser SDK v7** (`datadog-rum.js`) com `allowedTracingUrls: [window.location.origin]`, que é o que correlaciona a sessão de browser com os traces do backend (RUM ↔ APM). Os identificadores do SDK (`applicationId`, `clientToken`, `remoteConfiguration.id`) **não ficam no repositório**: são lidos das variáveis `DD_RUM_APPLICATION_ID`, `DD_RUM_CLIENT_TOKEN` e `DD_RUM_REMOTE_CONFIGURATION_ID` no pod do front.

Demo pública: **http://57.162.181.2** — `index.aspx` dispara requisições automaticamente ao abrir (gera traces, logs e sessão RUM sem interação) e os botões da página chamam o backend sob demanda.

Imagens no ACR (build rápido via `az acr build`, plataforma `windows/amd64` para a imagem Windows):

```
pixeonlabregistry.azurecr.io/apm-lab-api-linux:1.0.0
pixeonlabregistry.azurecr.io/apm-lab-front-win:1.0.0
pixeonlabregistry.azurecr.io/apm-lab-front-win:1.1.0
pixeonlabregistry.azurecr.io/apm-lab-front-win:1.2.0
```

Os pods puxam do ACR com `imagePullSecrets: acr-pull` (nenhum dado de credencial neste repositório) e rodam no namespace `pixeon-canary`.

Deploy:

```
helm upgrade --install datadog datadog/datadog --version 3.293.1 -n datadog --create-namespace -f values-linux.yaml
helm upgrade --install datadog-win datadog/datadog --version 3.293.1 -n datadog -f values-windows.yaml
kubectl apply -f k8s/
```

Segredos esperados no cluster (criados fora do repositório): `datadog-api-key` (API key do Agent) e `datadog-cluster-agent` (token do Cluster Agent).

### Fluxo da demo (dois backends)

O front (IIS/Web Forms, node Windows) chama os DOIS backends na mesma requisicao:

- `apm-lab-backend` (.NET Core 6, node Linux, SSI) em `/work` e `/error`
- `apm-lab-backend-win` (.NET Fx 4.8, node Windows, tracer na imagem) em `/backend.aspx`

Resposta 200 traz `backends.linux` e `backends.windows`. Com `&error=1` o front responde 500 e os dois backends registram erro na mesma trace (erro e sucesso reverberam nos tres servicos).

Logs: `exame.recebido`, `exame.registrado`, `exame.falhou` no front; `work.start` no linux; `backendwin.exame.*` no windows, todos com `dd.trace_id`/`dd.span_id`.

RUM: browser SDK v7 com `sessionReplaySampleRate: 100` e `allowedTracingUrls: [window.location.origin]` (replay + ligacao RUM para APM). Ver `k8s/index.aspx`.
