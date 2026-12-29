# APM Mixed-OS Lab (Datadog)

Apps de laboratório para piloto de APM Datadog em cluster Kubernetes misto (Linux + Windows), reproduzindo o padrão de um cliente: backend .NET Core 6 em pods Linux, front Web Forms (.NET Framework 4.8) + IIS em pods Windows.

- `Dockerfile.linux`: backend .NET Core 6, Linux. Instrumentado por SSI (admission controller).
- `Dockerfile.windows`: front Web Forms + IIS em Windows container, tracer Datadog .NET embutido na imagem (SSI não cobre pods Windows) e LogMonitor encaminhando o log NLog para stdout.

Build:
```
docker build -t <repo>/apm-lab-api-linux:1.0.0 -f Dockerfile.linux .
docker build -t <repo>/apm-lab-front-win:1.0.0 -f Dockerfile.windows .   # requer host Windows
```

Env esperados no deploy: `DD_SERVICE`, `DD_ENV`, `DD_VERSION`, `DD_TRACE_PROPAGATION_STYLE=tracecontext,datadog`; no Windows, `DD_AGENT_HOST` (status.hostIP) e `DD_TRACE_AGENT_PORT=8126` (TCP).
