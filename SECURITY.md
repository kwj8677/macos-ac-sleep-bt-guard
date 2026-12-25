# Security

Use private vulnerability reporting on the hosting service when available.
Withhold sensitive details from public issues. Redact command output and logs.
Only install reviewed code from trusted directories. Keep root paths and their
parents root-controlled. Agent commands run through the session shell (/bin/sh)
with user privileges and are stored in plain text. Never embed secrets.
