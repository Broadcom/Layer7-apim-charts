# Portal Chart - Ingress v1 Examples

These examples demonstrate how to configure the Layer7 API Developer Portal Helm Chart using standard Kubernetes [Ingress v1](https://kubernetes.io/docs/concepts/services-networking/ingress/) resources.

For full parameter reference, see the [Ingress Options](../../../../charts/portal/README.md#ingress-options) section in the Portal chart README.

## Overview

The Portal requires **SSL/TLS passthrough** for all ingress traffic. Portal backends terminate TLS themselves, so the ingress controller must pass TLS connections through without termination. 

```
 Client                  Ingress Controller       Portal Services
 ──────                  ──────────────────       ───────────────
   │         TLS (end-to-end, passthrough)            │
   ├─────────────────────────────────────────────────►│
   │                         │                        │
   │  Ingress controller     │  Portal backends       │
   │  passes TLS through     │  terminate TLS         │
   │  without termination    │  directly              │
```

The chart supports the following ingress type:
- **Standard Ingress** -- uses `nginx.ingress.kubernetes.io/ssl-passthrough: "true"` annotation (enabled via `ingress.type.kubernetes: true`)

For Gateway API (Envoy Gateway), see the [Gateway API examples](../gateway/). Ingress v1 and Gateway API can be enabled simultaneously, allowing a gradual DNS migration without downtime.

---

> **Ingress NGINX Deprecation Notice**
>
> The Kubernetes project has announced the [retirement of Ingress NGINX](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/). Best-effort maintenance continues until **March 2026**, after which there will be no further releases, bug fixes, or security patches.
>
> The default `ingress.class.name` in the Portal chart is `nginx`. Existing configurations will continue to work, but migrating to the [Kubernetes Gateway API](../gateway/) or Envoy Gateway is recommended.

---

## Tenant IDs

The `ingress.tenantIds` list is used by **all** ingress configurations -- Ingress v1 and Kubernetes Gateway API. Each tenant ID generates ingress rules/routes for `<tenantId>.<portal.domain>`, routing to the dispatcher service on port 443.

```yaml
ingress:
  tenantIds:
    - tenant1
    - tenant2
```

When you add a tenant to this list, the corresponding ingress rule (or TLSRoute) is automatically created regardless of which ingress approach is active.

---

## Example 1: Default Configuration (nginx)

The chart ships with a default nginx Ingress v1 configuration using SSL passthrough.

```yaml
ingress:
  class:
    name: nginx
    enabled: true
  type:
    kubernetes: true
    openshift: false
  secretName: dispatcher-tls
  create: true
  annotations:
    nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
    nginx.ingress.kubernetes.io/ssl-passthrough: "true"
  tenantIds:
    - tenant1
```

**Key points:**
- `ssl-passthrough: "true"` is **required** -- portal backends must terminate TLS directly
- `backend-protocol: "HTTPS"` tells nginx the backend speaks HTTPS
- `ingress.secretName` references the TLS certificate secret used by the portal dispatcher
- `ingress.tenantIds` generates additional ingress rules for each tenant hostname

---

## Example 2: OpenShift Routes

For OpenShift environments, Routes can be used instead of Ingress:

```yaml
ingress:
  class:
    name: nginx
    enabled: true
  type:
    kubernetes: false
    openshift: true
  secretName: dispatcher-tls
  create: false
  tenantIds:
    - tenant1
```

---

## Example 3: Custom Routes

Custom routes allow routing additional hostnames to specific portal backend services. They are supported in all ingress modes.

```yaml
ingress:
  class:
    name: nginx
    enabled: true
  type:
    kubernetes: true
  create: true
  tenantIds:
    - tenant1
  customRoutes:
    - subdomain: custom-app
      service: dispatcher
      port: 443
```

This creates an additional ingress rule (or TLSRoute when using Gateway API) for `custom-app.<portal.domain>`.

---

## Migrating to Gateway API

All ingress types (`ingress.type.kubernetes` and `ingress.type.gatewayAPI`) can coexist simultaneously, allowing a gradual migration without a hard DNS cutover.

If you are planning to migrate from Ingress v1 to the Kubernetes Gateway API, see the [Gateway API examples](../gateway/). The Portal migration is straightforward because all configurations use TLS passthrough:

| Feature                  | Ingress v1                          | Gateway API (TLSRoute)             |
|--------------------------|------------------------------------|------------------------------------|
| TLS mode                 | Passthrough                        | Passthrough                        |
| Route generation         | Auto from `ingress.tenantIds`      | Auto from `ingress.tenantIds`      |
| Custom routes            | Auto from `ingress.customRoutes`   | Auto from `ingress.customRoutes`   |
| Certificate management   | None (backends terminate TLS)      | None (backends terminate TLS)      |
| Configuration complexity | Annotations required (nginx)       | No annotations needed              |

The `ingress.tenantIds` and `ingress.customRoutes` lists are shared across all ingress approaches -- switching from Ingress v1 to Gateway API does not require changes to these values.
