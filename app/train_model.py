# =============================================================================
# Model Training & Serialisation Script
# =============================================================================
# Trains a simple Iris classifier and serialises it as a pickle file.
# This script is run during the Docker build to embed a pre-trained model
# inside the container image, enabling immediate inference on startup.
#
# In production, models would typically be pulled from S3 or a model registry.
# =============================================================================

import pickle
import os
import json
import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.datasets import load_iris
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report, accuracy_score


def train_and_save_model(output_path: str = "models/model.pkl"):
    """Train an Iris classifier and save it to disk."""

    print("=" * 60)
    print("ML Model Training Pipeline")
    print("=" * 60)

    # ---- Load Dataset ----
    print("\n[1/4] Loading Iris dataset...")
    iris = load_iris()
    X, y = iris.data, iris.target
    feature_names = iris.feature_names
    target_names = iris.target_names.tolist()

    print(f"       Samples: {len(X)}")
    print(f"       Features: {len(feature_names)} — {feature_names}")
    print(f"       Classes: {len(target_names)} — {target_names}")

    # ---- Split Data ----
    print("\n[2/4] Splitting data (80/20 train/test)...")
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42, stratify=y
    )
    print(f"       Training samples: {len(X_train)}")
    print(f"       Test samples:     {len(X_test)}")

    # ---- Train Model ----
    print("\n[3/4] Training RandomForestClassifier...")
    model = RandomForestClassifier(
        n_estimators=100,
        max_depth=5,
        random_state=42,
        n_jobs=-1,
    )
    model.fit(X_train, y_train)

    # ---- Evaluate ----
    y_pred = model.predict(X_test)
    accuracy = accuracy_score(y_test, y_pred)
    print(f"\n       Accuracy: {accuracy:.4f}")
    print("\n       Classification Report:")
    print(
        classification_report(
            y_test, y_pred, target_names=target_names, digits=4
        )
    )

    # ---- Save Model ----
    print(f"[4/4] Saving model to {output_path}...")
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, "wb") as f:
        pickle.dump(model, f)

    # ---- Save Metadata ----
    metadata = {
        "model_type": "RandomForestClassifier",
        "n_estimators": 100,
        "max_depth": 5,
        "accuracy": float(accuracy),
        "feature_names": feature_names,
        "target_names": target_names,
        "training_samples": len(X_train),
        "test_samples": len(X_test),
    }
    metadata_path = output_path.replace(".pkl", "_metadata.json")
    with open(metadata_path, "w") as f:
        json.dump(metadata, f, indent=2)

    model_size = os.path.getsize(output_path) / 1024
    print(f"       Model size: {model_size:.1f} KB")
    print(f"       Metadata:   {metadata_path}")
    print("\n" + "=" * 60)
    print("Training complete!")
    print("=" * 60)

    return model, metadata


if __name__ == "__main__":
    train_and_save_model("models/model.pkl")
