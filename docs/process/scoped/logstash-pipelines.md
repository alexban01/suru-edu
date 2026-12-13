---
description: Logstash ingest pipelines and OpenSearch index templates — ECS v8, event time, routing, dead letter.
globs: "tier3-core/config/logstash-*/**, tier3-core/config/opensearch/**, tier3-core/ingestion/**"
---

- Follow `tier3-core/docs/extending.md` (REQ-001 to REQ-010): file naming, the pipeline registry, the `suru.log_type` routing tag, the mandatory ECS fields, the output block, the documentation.
- Every event is ECS v8. `@timestamp` is parsed from the event's own time, never left as ingest time; a test proves it for the new format, as `tier3-core/config/logstash-pfsense/tests/test-40-pfblockerng-timestamp.sh` does.
- Set `suru.log_type` so the event does not fall into `90-deadletter.conf`; do not change the dead-letter pipeline.
- Map ATT&CK metadata present in the raw event to `threat.tactic.id` and `threat.technique.id`.
- A new field is added to `suru-ecs-template.json` and to the field table in `tier2-telemetry/opensearch/field-mappings/README.md` in the same change; never index a field the template does not map.
- Credentials come from `${ENV}` references; no literal host, user or password in a pipeline.
- Validate a pipeline in a throwaway container, never with `docker exec` into the live Logstash: a second JVM there can crash production ingestion (`tier3-core/config/logstash-pfsense/pipelines/README.md`, "Validating a pipeline").
- Verify: the pipeline's tests (`tests/test-*.sh` beside it), `logstash --config.test_and_exit` in a throwaway container; the index templates and ISM policies are Dev Tools requests (`PUT <path>` and a JSON body), so check the body parses: `sed -n '/^{/,$p' <file> | jq empty`; then `make verify`.
