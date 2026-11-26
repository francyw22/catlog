FROM python:3.12-slim

WORKDIR /app
ARG LUNE_VERSION=0.8.9
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates unzip libseccomp2 \
 && curl -fsSL "https://github.com/lune-org/lune/releases/download/v${LUNE_VERSION}/lune-${LUNE_VERSION}-linux-x86_64.zip" -o /tmp/lune.zip \
 && unzip /tmp/lune.zip -d /usr/local/bin \
 && chmod 0755 /usr/local/bin/lune \
 && rm /tmp/lune.zip \
 && rm -rf /var/lib/apt/lists/*
COPY requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
# Copy an explicit allowlist: never bake .env, logs, uploads or the host checkout
# into the image. User input runs in a separate Landlock/seccomp worker.
COPY bot.py router.py main.luau ./
COPY bot/*.py ./bot/
COPY bot/fingerprints.json ./bot/
COPY catlog/*.py ./catlog/
COPY core/io/apidump.json ./core/io/apidump.json
COPY core/io/hash/init.luau ./core/io/hash/init.luau
COPY core/io/datetime/init.luau ./core/io/datetime/init.luau
COPY core/io/graphemes/init.luau core/io/graphemes/data.luau ./core/io/graphemes/
COPY core/io/random/init.luau ./core/io/random/init.luau
COPY core/io/stellar/init.luau ./core/io/stellar/init.luau
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin catlog
USER 10001:10001
ENV LUNE_BIN=/usr/local/bin/lune PYTHONDONTWRITEBYTECODE=1
CMD ["python3", "bot.py", "bot"]
