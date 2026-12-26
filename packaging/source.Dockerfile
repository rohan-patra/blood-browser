# Builds the browser from source. Needs about 20 GB of memory: docker build -f packaging/source.Dockerfile -t blood-browser .
# The Dockerfile in the root takes the finished program instead and is done in seconds.
FROM ubuntu:24.04 AS build
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git clang lld
WORKDIR /src
COPY install.sh workspace.blood package.lock ./
COPY pkg/ ./pkg/
COPY tests/ ./tests/
COPY bench/js/ ./bench/js/
RUN ./install.sh build --prefix /opt

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates fonts-dejavu-core fonts-liberation \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /opt/bin/blood-browser /usr/local/bin/
COPY LICENSE LICENSE-MIT THIRD-PARTY.md UNICODE-LICENSE.txt pkg/fonts/OFL.txt pkg/avif/NOTICE pkg/profile/LICENSE-tls-client pkg/webaudio/LICENSE-chromium packaging/blood-notices.md /usr/share/doc/blood-browser/
COPY pkg/webcrypto/LICENSE /usr/share/doc/blood-browser/LICENSE-blood
USER 65534:65534
ENV HOME=/tmp
ENTRYPOINT ["/usr/local/bin/blood-browser"]
CMD ["serve"]
