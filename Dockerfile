FROM debian:bookworm-slim

# netcat-openbsd is required for the -N flag used in wisecow.sh
RUN apt-get update && \
    apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay netcat-openbsd && \
    rm -rf /var/lib/apt/lists/*

# fortune and cowsay are installed under /usr/games on Debian
ENV PATH="/usr/games:${PATH}"

WORKDIR /app
COPY wisecow.sh .
RUN chmod +x wisecow.sh && chown -R nobody:nogroup /app

USER nobody

EXPOSE 4499

CMD ["./wisecow.sh"]
