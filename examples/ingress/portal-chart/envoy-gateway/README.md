# Portal Chart - Envoy Gateway Example

Deploys Envoy Gateway with the Portal (the chart creates the GatewayClass and Gateway) and routes with Gateway API `TLSRoute` (TLS passthrough). The Portal chart itself stays controller-agnostic; Envoy Gateway is an optional, reference-only subchart (`ingress.createEnvoyGateway`, default `false`).

> The examples use the release name `my-portal` and the namespace `portal`. Change them to match your own.

## Steps

1. Install the CRDs once per cluster, before the Portal. The chart does not manage them (`envoy-gateway.crds.enabled` is `false`), because CRDs owned by a release are deleted for the whole cluster when it is uninstalled. Skip this if your cluster already has them.
   ```
   helm template eg-crds oci://docker.io/envoyproxy/gateway-crds-helm --version 1.10.0 \
     --set crds.gatewayAPI.enabled=true --set crds.gatewayAPI.channel=standard \
     --set crds.envoyGateway.enabled=true | kubectl apply --server-side -f -
   ```
   This includes the Gateway API standard channel (with TLSRoute) and the Envoy Gateway CRDs. Match the version to the Envoy Gateway version bundled in the chart.

   Envoy Gateway v1.10 requires the Gateway API CRDs to be **v1.6.1**. If your cluster already has Gateway API CRDs, check the installed version before you continue:
   ```
   kubectl get crd gateways.gateway.networking.k8s.io -o jsonpath='{.metadata.annotations.gateway\.networking\.k8s\.io/bundle-version}'
   ```
2. Install the Portal with [values.yaml](./values.yaml):
   ```
   helm install my-portal layer7/portal -n portal --create-namespace \
     --set-file "portal.registryCredentials=/path/to/docker-secret.yaml" \
     -f values.yaml
   ```
3. Get the external address (the Envoy proxy `LoadBalancer` IP, shown under `EXTERNAL-IP`): `kubectl get svc -n portal | grep envoy`
4. Create DNS records for the Portal hostnames (the hosts in `portal.domain`, for example the tenant, `*-ssg`, `enroll-*` and `analytics-*` hosts) pointing to that address, or use a wildcard record for your domain. Use `ingress.gatewayAPI.addresses` (type `IPAddress`) to request a fixed IP so the DNS records stay valid. Then open the Portal at `https://<tenant>-<subdomainPrefix>.<portal.domain>`.

### Install with `--set` flags instead of values.yaml

The chart creates the GatewayClass itself, so no `kubectl apply` is needed. The GatewayClass name defaults to `eg-<namespace>-<fullname>` because a GatewayClass is cluster-wide. Install the CRDs first (step 1).

```
helm install my-portal layer7/portal -n portal --create-namespace \
  --set global.subdomainPrefix=my-portal \
  --set portal.domain=example.com \
  --set-file "portal.registryCredentials=/path/to/docker-secret.yaml" \
  --set ingress.create=false \
  --set ingress.type.kubernetes=false \
  --set ingress.createEnvoyGateway=true \
  --set ingress.type.gatewayAPI=true \
  --set ingress.gatewayAPI.create=true
```

Add `--dry-run=server --debug` to check the rendered resources first. `ingress.create=false` is needed because the bundled Nginx subchart is on by default (and deprecated).

## Upgrading an existing release (for example from the bundled Nginx)

Use the same settings with `helm upgrade`. Keep `ingress.create=false`, which removes the bundled Nginx from the release. `--reset-then-reuse-values` needs Helm 3.14 or later.

```
helm upgrade my-portal layer7/portal -n portal --reset-then-reuse-values \
  --set ingress.create=false \
  --set ingress.type.kubernetes=false \
  --set ingress.createEnvoyGateway=true \
  --set ingress.type.gatewayAPI=true \
  --set ingress.gatewayAPI.create=true
```

If you created the GatewayClass manually in an earlier install, the upgrade fails because it already exists. Delete it first (`kubectl delete gatewayclass <name>`), or let Helm adopt it by adding the label `app.kubernetes.io/managed-by=Helm` and the annotations `meta.helm.sh/release-name` and `meta.helm.sh/release-namespace`.

## Running more than one Portal with its own Envoy Gateway in the same cluster

Each Envoy Gateway controller watches the whole cluster and claims every GatewayClass with its controller name. If two installs share the default name, each controller also creates Envoy proxies and LoadBalancer Services for the other install's Gateway (duplicate pods, and two Services fighting over one IP). Give every install a unique controller name:

```
--set envoy-gateway.config.envoyGateway.gateway.controllerName=gateway.envoyproxy.io/gatewayclass-controller-<namespace>
```

The GatewayClass created by the chart uses the same value. A GatewayClass cannot change its controller name, so for an existing install delete the GatewayClass (`kubectl delete gatewayclass <name>`) before the upgrade. Traffic through that Gateway is interrupted until the upgrade recreates it.

## Using an existing Envoy Gateway

When `ingress.createEnvoyGateway=true` the chart always creates its own GatewayClass named `eg-<namespace>-<fullname>` and ignores `gatewayClassName`, so it cannot clash with an existing class.

To use an existing GatewayClass, the controller that serves it must already be running. With `ingress.createEnvoyGateway=false` the chart creates no GatewayClass and installs no controller; the Gateway only refers to the class you name, so it must already exist.

Set `ingress.createEnvoyGateway=false`, and either keep `gatewayAPI.create=true` with the `gatewayClassName` of your existing GatewayClass (for example `eg`), or set `gatewayAPI.create=false` and `gatewayAPI.existingRef.name` to your Gateway.

See also [Gateway API examples](../gateway/).
