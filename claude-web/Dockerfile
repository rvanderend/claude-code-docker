FROM debian:bookworm-slim

# ttyd, de eigen pagina (webapp) en het projectmenu; zelfde script als claude-code in één container
COPY pwa.html icon.png claude-menu.sh install-ttyd.sh /tmp/web/
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git fzf perl \
 && rm -rf /var/lib/apt/lists/* \
 && sh /tmp/web/install-ttyd.sh /tmp/web \
 && rm -rf /tmp/web

# Docker CLI (alleen de client), om via de socket in claude-code te komen
RUN curl -fsSL https://download.docker.com/linux/static/stable/x86_64/docker-27.3.1.tgz \
      -o /tmp/docker.tgz \
 && tar -xzf /tmp/docker.tgz -C /tmp \
 && cp /tmp/docker/docker /usr/local/bin/docker && chmod +x /usr/local/bin/docker \
 && rm -rf /tmp/docker /tmp/docker.tgz

EXPOSE 7681
CMD ["ttyd", "-W", "-p", "7681", "/usr/local/bin/claude-menu.sh"]
