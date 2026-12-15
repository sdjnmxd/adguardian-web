# Use Ubuntu 26.04 which has ttyd in package manager
FROM ubuntu:26.04

ARG ADGUARDIAN_VERSION=1.8.0
ARG TARGETARCH

# Install ttyd and dependencies from package manager
RUN apt-get update && \
    apt-get install -y \
    ttyd \
    curl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && apt-get clean

# Keep the upstream asset name until verification: SHA256SUMS has no "adguardian" entry
RUN set -eux; \
    case "${TARGETARCH:-}" in \
        amd64) asset="adguardian-linux" ;; \
        arm64) asset="adguardian-linux-arm64" ;; \
        *) echo "Unsupported TARGETARCH: '${TARGETARCH:-}'" >&2; exit 1 ;; \
    esac; \
    release_url="https://github.com/Lissy93/AdGuardian-Term/releases/download/${ADGUARDIAN_VERSION}"; \
    workdir="$(mktemp -d)"; \
    trap 'rm -rf "${workdir}"' EXIT; \
    curl --fail --location --output "${workdir}/${asset}" "${release_url}/${asset}"; \
    curl --fail --location --output "${workdir}/SHA256SUMS" "${release_url}/SHA256SUMS"; \
    awk -v asset="${asset}" '$2 == asset { print }' "${workdir}/SHA256SUMS" > "${workdir}/${asset}.sha256"; \
    if [ "$(wc -l < "${workdir}/${asset}.sha256")" -ne 1 ]; then \
        echo "Expected exactly one SHA256SUMS entry for ${asset}" >&2; \
        exit 1; \
    fi; \
    (cd "${workdir}" && sha256sum -c "${asset}.sha256"); \
    install -m 0755 "${workdir}/${asset}" /usr/local/bin/adguardian

# Copy entrypoint script
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Create non-root user
RUN groupadd -r appuser && useradd -r -g appuser appuser

# Switch to non-root user
USER appuser

# Expose port
EXPOSE 7681

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:7681/ || exit 1

# Start the application
CMD ["/usr/local/bin/entrypoint.sh"]
