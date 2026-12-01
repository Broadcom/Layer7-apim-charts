## Broadcom APIM Portal Analytics Chart
This repository contains the Portal Apache Druid Analytics Stack.

This will later be merged into https://github.com/CAAPIM/apim-charts

## Usage - this is a sub-Chart of Portal
This Chart is not standalaone, please install Portal

## Note
This Helm Chart was created by Layer7 Broadcom.

MinIO has no default image. When enabling `global.deepStorage.minio`, set
`image.minioLegacy` (`druid.image.minioLegacy` in Portal overrides) to the compatible legacy
image, excluding the `global.portalRepository` prefix. The old `image.minio` key
is ignored, so existing overrides cannot silently select the migration image.

`global.deepStorage.enableDataMigration=true` also deploys the legacy MinIO
workload, Service and ConfigMap, independently of Druid backend selection. Keep
`global.deepStorage.minio=false` to use SeaweedFS during migration. Disabling
migration removes these MinIO resources when the MinIO backend is also disabled.
