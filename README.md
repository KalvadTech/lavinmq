# LavinMQ image with safe defaults

A thin wrapper around the official [`cloudamqp/lavinmq`](https://hub.docker.com/r/cloudamqp/lavinmq) image.
It adds an entrypoint that never starts the broker with `guest:guest`.

```
ghcr.io/kalvadtech/lavinmq
```

## What it changes

- The default user is `admin`, not `guest`.
- If you give no password on first start, a random 32 character password is made for you.
- The passwords `guest` and the stock guest hash are refused.
- You can pass the password as plain text, as a file (Docker secrets), or as a hash.
- The plain text password is removed from the broker process environment after it is hashed.
- You can create a vhost on start and give the default user full rights on it.

Everything else is the upstream image: same binary, same ports, same data path.

## Quick start

```sh
docker run -d --name lavinmq \
  -p 5672:5672 -p 15672:15672 \
  -v lavinmq-data:/var/lib/lavinmq \
  ghcr.io/kalvadtech/lavinmq:latest

docker logs lavinmq 2>&1 | grep docker-entrypoint
```

The log shows the generated password. It is also saved in the data volume:

```sh
docker exec lavinmq cat /var/lib/lavinmq/default_password
```

The file is mode `0600`. Delete it once you have stored the password elsewhere.

## Environment variables

| Variable | Default | Meaning |
| --- | --- | --- |
| `LAVINMQ_DEFAULT_USER` | `admin` | Name of the default user. |
| `LAVINMQ_DEFAULT_PASS` | generated | Plain text password. Hashed by the entrypoint. |
| `LAVINMQ_DEFAULT_PASS_FILE` | unset | Path to a file that holds the password, for example `/run/secrets/lavinmq_password`. Cannot be used with `LAVINMQ_DEFAULT_PASS`. |
| `LAVINMQ_DEFAULT_PASSWORD` | unset | Password hash, as printed by `lavinmqctl hash_password`. Used as is. |
| `LAVINMQ_DEFAULT_VHOST` | unset | Vhost to create on start. The default user gets `.*` rights on it. |
| `LAVINMQ_DATADIR` | `/var/lib/lavinmq` | Data directory. |

All other `LAVINMQ_*` variables are read by LavinMQ itself.

## How the password works

LavinMQ creates the default user only on first start, when the data directory has no `users.json`.
The entrypoint follows the same rule:

- **First start, no password given:** a password is generated, printed once, and saved to `default_password`.
- **First start, password given:** that password is used.
- **Later starts:** nothing is generated. Changing the password variables has no effect.
  Use `lavinmqctl change_password` to change it.

## Docker secrets

```yaml
services:
  lavinmq:
    image: ghcr.io/kalvadtech/lavinmq:latest
    environment:
      LAVINMQ_DEFAULT_PASS_FILE: /run/secrets/lavinmq_password
      LAVINMQ_DEFAULT_VHOST: app
    secrets:
      - lavinmq_password
    volumes:
      - lavinmq-data:/var/lib/lavinmq
    ports:
      - "5672:5672"
      - "15672:15672"

secrets:
  lavinmq_password:
    file: ./lavinmq_password.txt

volumes:
  lavinmq-data:
```

## Ports

| Port | Use |
| --- | --- |
| `5672` | AMQP |
| `15672` | HTTP API and management UI |
| `1883` | MQTT |

## Tags

| Tag | Source |
| --- | --- |
| `latest` | Last build of `main`. |
| `2.12.1` | LavinMQ version in the `Dockerfile`, built from `main`. |
| `sha-<commit>` | Exact commit. |

The image version always matches the LavinMQ version in the `Dockerfile`, in the tag, the `org.opencontainers.image.version` label, and the manifest and index annotations.

Images are built for `linux/amd64` and `linux/arm64`, with SBOM and provenance attached.

## Build locally

```sh
docker build -t lavinmq:local .
```

To bump LavinMQ, change the `FROM` line in the `Dockerfile`.
