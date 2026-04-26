# =============================================================================
# Multi-Stage Dockerfile — ML Model Serving Platform
# =============================================================================
# Stage 1 (builder) : Installs dependencies and trains the model
# Stage 2 (runtime) : Slim production image with only the essentials
#
# Design decisions:
# - python:3.11-slim for minimal attack surface and image size
# - Non-root user for security (UID 1000)
# - Health check baked into the image
# - Model is trained during build, embedded in the image
# =============================================================================

# ---- Stage 1: Builder ----
FROM python:3.11-slim AS builder

WORKDIR /build

# Install build dependencies (gcc needed for some sklearn deps)
RUN apt-get update && \
    apt-get install -y --no-install-recommends gcc g++ && \
    rm -rf /var/lib/apt/lists/*

# Install Python dependencies
COPY app/requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# Copy application code and train the model
COPY app/ ./app/
RUN PYTHONPATH=/install/lib/python3.11/site-packages \
    python app/train_model.py

# ---- Stage 2: Runtime ----
FROM python:3.11-slim AS runtime

# Security: Run as non-root user
RUN groupadd -r mluser && \
    useradd -r -g mluser -d /app -s /sbin/nologin mluser

WORKDIR /app

# Copy installed Python packages from builder
COPY --from=builder /install /usr/local

# Copy application source code
COPY app/main.py .

# Copy the pre-trained model from builder
COPY --from=builder /build/models/ ./models/

# Set ownership
RUN chown -R mluser:mluser /app

# Switch to non-root user
USER mluser

# Environment variables (can be overridden at runtime)
ENV MODEL_PATH=/app/models/model.pkl \
    MODEL_VERSION=v1 \
    MODEL_NAME=iris-classifier \
    SERVER_PORT=8080 \
    LOG_LEVEL=INFO

# Expose the serving port
EXPOSE 8080

# Health check — K8s probes supplement this, but it's good practice
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import httpx; httpx.get('http://localhost:8080/health').raise_for_status()" || exit 1

# Start the inference server
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080", "--workers", "2"]
