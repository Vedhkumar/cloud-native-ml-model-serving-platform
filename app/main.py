"""
ML Model Serving Application
=============================
A production-grade FastAPI application that serves ML model predictions via
REST API. Supports:
- Model versioning and hot-swapping
- Health checks (liveness + readiness probes for K8s)
- Structured JSON logging
- Request/response validation with Pydantic
- Prometheus metrics endpoint
- Graceful shutdown
"""

import os
import time
import json
import logging
import pickle
import numpy as np
from contextlib import asynccontextmanager
from typing import List, Optional, Dict, Any

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from prometheus_client import (
    Counter,
    Histogram,
    Gauge,
    generate_latest,
    CONTENT_TYPE_LATEST,
)
from starlette.responses import Response

# =============================================================================
# Configuration
# =============================================================================
MODEL_PATH = os.getenv("MODEL_PATH", "/app/models/model.pkl")
MODEL_VERSION = os.getenv("MODEL_VERSION", "v1")
MODEL_NAME = os.getenv("MODEL_NAME", "iris-classifier")
SERVER_PORT = int(os.getenv("SERVER_PORT", "8080"))
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO")

# =============================================================================
# Structured Logging
# =============================================================================
class JSONFormatter(logging.Formatter):
    """Produces JSON-formatted log lines for structured log aggregation."""

    def format(self, record):
        log_entry = {
            "timestamp": self.formatTime(record),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "model_version": MODEL_VERSION,
        }
        if record.exc_info:
            log_entry["exception"] = self.formatException(record.exc_info)
        return json.dumps(log_entry)


handler = logging.StreamHandler()
handler.setFormatter(JSONFormatter())
logger = logging.getLogger("ml-server")
logger.addHandler(handler)
logger.setLevel(getattr(logging, LOG_LEVEL))

# =============================================================================
# Prometheus Metrics
# =============================================================================
PREDICTION_COUNTER = Counter(
    "ml_predictions_total",
    "Total number of predictions served",
    ["model_name", "model_version", "status"],
)
PREDICTION_LATENCY = Histogram(
    "ml_prediction_latency_seconds",
    "Prediction latency in seconds",
    ["model_name", "model_version"],
    buckets=[0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0],
)
MODEL_LOADED = Gauge(
    "ml_model_loaded",
    "Whether the model is currently loaded (1) or not (0)",
    ["model_name", "model_version"],
)
ACTIVE_REQUESTS = Gauge(
    "ml_active_requests",
    "Number of currently active prediction requests",
)

# =============================================================================
# Model Manager
# =============================================================================
class ModelManager:
    """Handles model loading, versioning, and inference."""

    def __init__(self):
        self.model = None
        self.model_name = MODEL_NAME
        self.model_version = MODEL_VERSION
        self.model_path = MODEL_PATH
        self.loaded_at = None
        self.prediction_count = 0

    def load_model(self):
        """Load the serialised model from disk."""
        try:
            logger.info(f"Loading model from {self.model_path}")

            if os.path.exists(self.model_path):
                with open(self.model_path, "rb") as f:
                    self.model = pickle.load(f)
                logger.info(
                    f"Model loaded successfully: {self.model_name} {self.model_version}"
                )
            else:
                # Fallback: create a simple demo model if no pickle exists
                logger.warning(
                    f"Model file not found at {self.model_path}. "
                    "Creating a demo RandomForest model."
                )
                self._create_demo_model()

            self.loaded_at = time.time()
            MODEL_LOADED.labels(
                model_name=self.model_name, model_version=self.model_version
            ).set(1)

        except Exception as e:
            logger.error(f"Failed to load model: {e}")
            MODEL_LOADED.labels(
                model_name=self.model_name, model_version=self.model_version
            ).set(0)
            raise

    def _create_demo_model(self):
        """Create a demo sklearn model for demonstration purposes."""
        from sklearn.ensemble import RandomForestClassifier
        from sklearn.datasets import load_iris

        iris = load_iris()
        clf = RandomForestClassifier(n_estimators=100, random_state=42)
        clf.fit(iris.data, iris.target)
        self.model = clf

        # Save the model for future loads
        os.makedirs(os.path.dirname(self.model_path), exist_ok=True)
        with open(self.model_path, "wb") as f:
            pickle.dump(clf, f)
        logger.info("Demo model created and saved.")

    def predict(self, features: List[List[float]]) -> Dict[str, Any]:
        """Run inference on the provided feature vectors."""
        if self.model is None:
            raise RuntimeError("Model not loaded")

        start_time = time.time()
        try:
            input_array = np.array(features)
            predictions = self.model.predict(input_array).tolist()
            probabilities = None

            if hasattr(self.model, "predict_proba"):
                probabilities = self.model.predict_proba(input_array).tolist()

            latency = time.time() - start_time
            self.prediction_count += 1

            PREDICTION_COUNTER.labels(
                model_name=self.model_name,
                model_version=self.model_version,
                status="success",
            ).inc()
            PREDICTION_LATENCY.labels(
                model_name=self.model_name,
                model_version=self.model_version,
            ).observe(latency)

            return {
                "predictions": predictions,
                "probabilities": probabilities,
                "model_name": self.model_name,
                "model_version": self.model_version,
                "latency_ms": round(latency * 1000, 2),
            }

        except Exception as e:
            PREDICTION_COUNTER.labels(
                model_name=self.model_name,
                model_version=self.model_version,
                status="error",
            ).inc()
            raise

    def get_info(self) -> Dict[str, Any]:
        """Return metadata about the currently loaded model."""
        return {
            "model_name": self.model_name,
            "model_version": self.model_version,
            "model_path": self.model_path,
            "loaded": self.model is not None,
            "loaded_at": self.loaded_at,
            "total_predictions": self.prediction_count,
            "model_type": type(self.model).__name__ if self.model else None,
        }


# Global model manager instance
model_manager = ModelManager()

# =============================================================================
# FastAPI Application
# =============================================================================
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifecycle: load model on startup, cleanup on shutdown."""
    logger.info("Starting ML Model Serving Platform")
    model_manager.load_model()
    yield
    logger.info("Shutting down ML Model Serving Platform")
    MODEL_LOADED.labels(
        model_name=model_manager.model_name,
        model_version=model_manager.model_version,
    ).set(0)


app = FastAPI(
    title="ML Model Serving Platform",
    description="Production-grade ML inference API with model versioning",
    version=MODEL_VERSION,
    lifespan=lifespan,
)

# =============================================================================
# Request / Response Schemas
# =============================================================================
class PredictionRequest(BaseModel):
    """Schema for prediction requests."""
    features: List[List[float]] = Field(
        ...,
        description="2D array of feature vectors for inference",
        example=[[5.1, 3.5, 1.4, 0.2], [6.7, 3.1, 4.7, 1.5]],
    )


class PredictionResponse(BaseModel):
    """Schema for prediction responses."""
    predictions: List[int]
    probabilities: Optional[List[List[float]]] = None
    model_name: str
    model_version: str
    latency_ms: float


class HealthResponse(BaseModel):
    """Schema for health check responses."""
    status: str
    model_loaded: bool
    model_version: str
    uptime_seconds: Optional[float] = None


class ModelInfoResponse(BaseModel):
    """Schema for model metadata responses."""
    model_name: str
    model_version: str
    model_path: str
    loaded: bool
    loaded_at: Optional[float]
    total_predictions: int
    model_type: Optional[str]


# =============================================================================
# API Endpoints
# =============================================================================

@app.get("/", tags=["Root"])
async def root():
    """Root endpoint — platform identity."""
    return {
        "service": "ML Model Serving Platform",
        "version": MODEL_VERSION,
        "docs": "/docs",
    }


@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check():
    """
    Liveness probe endpoint.
    Returns 200 if the server process is running.
    """
    return HealthResponse(
        status="healthy",
        model_loaded=model_manager.model is not None,
        model_version=MODEL_VERSION,
        uptime_seconds=(
            round(time.time() - model_manager.loaded_at, 2)
            if model_manager.loaded_at
            else None
        ),
    )


@app.get("/ready", response_model=HealthResponse, tags=["Health"])
async def readiness_check():
    """
    Readiness probe endpoint.
    Returns 200 only if the model is loaded and ready for inference.
    Returns 503 if the model is not yet loaded.
    """
    if model_manager.model is None:
        raise HTTPException(status_code=503, detail="Model not loaded")

    return HealthResponse(
        status="ready",
        model_loaded=True,
        model_version=MODEL_VERSION,
        uptime_seconds=round(time.time() - model_manager.loaded_at, 2),
    )


@app.post("/predict", response_model=PredictionResponse, tags=["Inference"])
async def predict(request: PredictionRequest):
    """
    Primary inference endpoint.
    Accepts a batch of feature vectors and returns model predictions.
    """
    ACTIVE_REQUESTS.inc()
    try:
        result = model_manager.predict(request.features)
        return PredictionResponse(**result)
    except RuntimeError as e:
        raise HTTPException(status_code=503, detail=str(e))
    except ValueError as e:
        raise HTTPException(status_code=400, detail=f"Invalid input: {e}")
    except Exception as e:
        logger.error(f"Prediction error: {e}")
        raise HTTPException(status_code=500, detail="Internal prediction error")
    finally:
        ACTIVE_REQUESTS.dec()


@app.get("/model/info", response_model=ModelInfoResponse, tags=["Model"])
async def model_info():
    """Returns metadata about the currently loaded model."""
    return ModelInfoResponse(**model_manager.get_info())


@app.get("/metrics", tags=["Monitoring"])
async def metrics():
    """Prometheus-compatible metrics endpoint."""
    return Response(
        content=generate_latest(),
        media_type=CONTENT_TYPE_LATEST,
    )


# =============================================================================
# Error Handlers
# =============================================================================
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    logger.error(f"Unhandled exception: {exc}")
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error", "type": type(exc).__name__},
    )


# =============================================================================
# Entry Point
# =============================================================================
if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=SERVER_PORT,
        log_level=LOG_LEVEL.lower(),
        access_log=True,
    )
