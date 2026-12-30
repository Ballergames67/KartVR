# Baut das Spiel für den Browser und startet den Server. Aufruf im Hauptordner:
#   docker build -t kartvr . && docker run -p 8080:8080 kartvr
FROM node:22-bookworm-slim AS bau
ARG GODOT=4.7.2
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip fontconfig && rm -rf /var/lib/apt/lists/*
RUN set -e; \
	quelle="https://github.com/godotengine/godot/releases/download/${GODOT}-stable"; \
	vorlagen="/root/.local/share/godot/export_templates/${GODOT}.stable"; \
	curl -fsSL -o /tmp/godot.zip "$quelle/Godot_v${GODOT}-stable_linux.x86_64.zip"; \
	curl -fsSL -o /tmp/vorlagen.tpz "$quelle/Godot_v${GODOT}-stable_export_templates.tpz"; \
	unzip -q /tmp/godot.zip -d /opt; mv "/opt/Godot_v${GODOT}-stable_linux.x86_64" /usr/local/bin/godot; \
	mkdir -p "$vorlagen"; unzip -qj /tmp/vorlagen.tpz "templates/web_*" templates/version.txt -d "$vorlagen"; \
	rm /tmp/godot.zip /tmp/vorlagen.tpz
WORKDIR /spiel
COPY . .
RUN web/bauen.sh

FROM node:22-bookworm-slim
WORKDIR /spiel/web
COPY web/package.json web/package-lock.json ./
RUN npm ci --omit=dev
COPY web/server.js ./
COPY --from=bau /spiel/build/web ../build/web
ENV PORT=8080
EXPOSE 8080
USER node
CMD ["node", "server.js"]
