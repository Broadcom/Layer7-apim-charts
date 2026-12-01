# MinIO to SeaweedFS data migration

This guide describes the current chart behavior. For a fresh installation or an
installation already using SeaweedFS, keep both `global.deepStorage.minio` and
`global.deepStorage.enableDataMigration` false; no migration is needed.

## Before upgrading an installation that still uses MinIO

Back up the existing data and release configuration. Record the existing MinIO
image, credentials, replica count, PVC names, storage settings and source analytics
bucket. Preserve those settings so the legacy workload can read the existing data.
Use the compatible image from that installation; the chart does not ship a default
MinIO image. Distributed MinIO requires its existing replica/storage topology.

Plan an analytics maintenance window. **Druid switches to SeaweedFS during the
upgrade, before migration completes.** Historical analytics can be incomplete or
unavailable until the copy and integrity check finish. Application startup is not
gated on migration. This procedure does not provide uninterrupted historical queries.

## Upgrade and copy

Merge these settings into your complete environment overrides:

```yaml
global:
  deepStorage:
    minio: false
    enableDataMigration: true
portal:
  analytics:
    enabled: true
  seaweedFs:
    enabled: true
druid:
  image:
    minioLegacy: "minio:5.4.2" # Example only: use your compatible existing image.
```

`minioLegacy` must include `name:tag`, without whitespace and without the
`global.portalRepository` prefix. A bare version such as `5.4.2` is rejected.
The old `druid.image.minio` key is ignored. The chart validates the reference format,
not image availability or data-format compatibility. Migration with `minio=true`
or analytics disabled is rejected before Helm applies resources.

```bash
helm upgrade <release> ./charts/portal -n <namespace> -f <environment-values.yaml>
```

Migration independently keeps the legacy MinIO workload, Service and ConfigMap
running while Druid uses SeaweedFS. The Job copies via the MinIO S3 API; it does
not read PVCs directly. It copies the configured analytics bucket
(`seaweedfs.minio.bucketName` to `global.deepStorage.analytics.bucketName`) and
runs `rclone check`. It does not migrate other buckets such as `apim-patches`.

The copy runs as a regular Kubernetes Job, not a Helm hook. Helm does not wait for
it by default; a successful upgrade alone does not prove migration completed.
Find the Job and monitor its init-container and copy-container logs:

```bash
kubectl get jobs -n <namespace> -l component=data-migration
kubectl logs -n <namespace> -f job/<migration-job-name> -c wait-for-services
kubectl logs -n <namespace> -f job/<migration-job-name> -c data-copier
kubectl wait -n <namespace> --for=condition=complete job/<migration-job-name> --timeout=3h
```

Choose the monitoring timeout for your data size. The Job is configured for
cleanup 24 hours after completion; capture logs and status before then.
`global.deepStorage.migrationInitialDelaySeconds` controls the init container's
service-readiness wait, not the copy duration. On failure, inspect Job status,
credentials, service connectivity and logs before retrying. An unchanged existing
Job is not restarted by an ordinary Helm upgrade. Copying again can skip unchanged
objects, but completion and integrity must still be checked.

## Verify and remove legacy MinIO

Confirm the Job completed successfully and its logs show both copying and integrity
verification succeeded. Verify historical analytics in Portal and check Druid and
ingestion logs for S3 errors. Keep MinIO and its data until verification is complete.

Then change the complete environment overrides to:

```yaml
global:
  deepStorage:
    minio: false
    enableDataMigration: false
```

Run the upgrade again. This removes the migration Job and legacy MinIO workload,
Service and ConfigMap. **Do not disable migration while copying:** Helm removes
the running Job and MinIO, interrupting the copy. There is no `minioRemoved` flag.
Retain the old PVCs/backups until your recovery and retention requirements are met;
PVC deletion is a separate destructive operation outside this migration procedure.
