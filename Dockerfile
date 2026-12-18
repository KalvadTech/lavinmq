FROM cloudamqp/lavinmq:2.12.1

COPY --chmod=0755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/usr/bin/lavinmq", "-b", "0.0.0.0", "--default-user-only-loopback=false"]
