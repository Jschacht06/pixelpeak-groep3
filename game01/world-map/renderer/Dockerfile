FROM debian:13-slim AS build

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates cmake g++ git make libfmt-dev libpng-dev libspdlog-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch v3.0.4 https://github.com/spoutn1k/mcmap.git /src \
    && cmake -S /src -B /build \
    && cmake --build /build --target mcmap --parallel 1

FROM debian:13-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends libgomp1 libpng16-16t64 libstdc++6 zlib1g \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /build/bin/mcmap /usr/local/bin/mcmap
COPY --chmod=0755 render.sh /usr/local/bin/render-map
ENTRYPOINT ["/usr/local/bin/render-map"]
