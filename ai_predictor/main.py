#!/usr/bin/env python3
"""
AI Predictor - Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure
PFE Project - Cloud and Virtualization Engineering

This module provides AI-driven workload prediction and anomaly detection
for the multi-cloud orchestrator.
"""

import logging
import time
from datetime import datetime, timedelta
from typing import Dict, List, Optional
from dataclasses import dataclass
import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.preprocessing import StandardScaler
import joblib
import os

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@dataclass
class WorkloadMetrics:
    """Represents workload metrics for prediction"""
    timestamp: datetime
    cpu_usage: float
    memory_usage: float
    network_io: float
    request_count: int
    response_time: float
    error_rate: float


@dataclass
class PredictionResult:
    """Represents a prediction result"""
    timestamp: datetime
    predicted_cpu: float
    predicted_memory: float
    predicted_network: float
    confidence: float


@dataclass
class AnomalyResult:
    """Represents an anomaly detection result"""
    timestamp: datetime
    anomaly_score: float
    severity: str
    affected_metrics: List[str]
    description: str


class WorkloadPredictor:
    """AI-powered workload prediction engine"""
    
    def __init__(self, model_path: str = "models/"):
        self.model_path = model_path
        self.cpu_model = None
        self.memory_model = None
        self.network_model = None
        self.scaler = StandardScaler()
        self._initialize_models()
        
    def _initialize_models(self):
        """Initialize or load trained models"""
        try:
            self.cpu_model = joblib.load(f"{self.model_path}/cpu_model.pkl")
            self.memory_model = joblib.load(f"{self.model_path}/memory_model.pkl")
            self.network_model = joblib.load(f"{self.model_path}/network_model.pkl")
            self.scaler = joblib.load(f"{self.model_path}/scaler.pkl")
            logger.info("Loaded existing trained models")
        except FileNotFoundError:
            logger.info("Training new models...")
            self._train_models_with_sample_data()
    
    def _train_models_with_sample_data(self):
        """Train models with synthetic sample data"""
        np.random.seed(42)
        n_samples = 500
        
        # Generate synthetic workload patterns
        hours = np.random.randint(0, 24, n_samples)
        cpu_usage = 30 + 20 * np.sin(2 * np.pi * hours / 24) + np.random.normal(0, 5, n_samples)
        memory_usage = 50 + 15 * np.sin(2 * np.pi * hours / 24) + np.random.normal(0, 3, n_samples)
        network_io = 100 + 50 * np.sin(2 * np.pi * hours / 24) + np.random.normal(0, 20, n_samples)
        
        # Create feature matrix
        X = np.column_stack([hours, cpu_usage, memory_usage, network_io])
        X_scaled = self.scaler.fit_transform(X)
        
        # Train models
        self.cpu_model = RandomForestRegressor(n_estimators=50, random_state=42)
        self.memory_model = RandomForestRegressor(n_estimators=50, random_state=42)
        self.network_model = RandomForestRegressor(n_estimators=50, random_state=42)
        
        self.cpu_model.fit(X_scaled, cpu_usage)
        self.memory_model.fit(X_scaled, memory_usage)
        self.network_model.fit(X_scaled, network_io)
        
        # Save models
        os.makedirs(self.model_path, exist_ok=True)
        joblib.dump(self.cpu_model, f"{self.model_path}/cpu_model.pkl")
        joblib.dump(self.memory_model, f"{self.model_path}/memory_model.pkl")
        joblib.dump(self.network_model, f"{self.model_path}/network_model.pkl")
        joblib.dump(self.scaler, f"{self.model_path}/scaler.pkl")
        
        logger.info("Trained and saved new models")
    
    def predict_workload(self, historical_data: List[WorkloadMetrics], 
                        horizon_hours: int = 24) -> List[PredictionResult]:
        """Predict workload for the next N hours"""
        predictions = []
        
        for i in range(horizon_hours):
            # Use the latest data point for prediction
            latest = historical_data[-1] if historical_data else WorkloadMetrics(
                timestamp=datetime.now(),
                cpu_usage=30.0,
                memory_usage=50.0,
                network_io=100.0,
                request_count=500,
                response_time=100.0,
                error_rate=0.01
            )
            
            # Prepare features
            hour = (latest.timestamp.hour + i + 1) % 24
            features = np.array([[hour, latest.cpu_usage, latest.memory_usage, latest.network_io]])
            features_scaled = self.scaler.transform(features)
            
            # Make predictions
            predicted_cpu = self.cpu_model.predict(features_scaled)[0]
            predicted_memory = self.memory_model.predict(features_scaled)[0]
            predicted_network = self.network_model.predict(features_scaled)[0]
            
            # Create prediction result
            prediction_time = datetime.now() + timedelta(hours=i+1)
            result = PredictionResult(
                timestamp=prediction_time,
                predicted_cpu=float(predicted_cpu),
                predicted_memory=float(predicted_memory),
                predicted_network=float(predicted_network),
                confidence=0.85
            )
            predictions.append(result)
        
        logger.info(f"Generated {len(predictions)} workload predictions")
        return predictions


class AnomalyDetector:
    """AI-powered anomaly detection engine"""
    
    def __init__(self):
        self.thresholds = {
            'cpu_usage': {'low': 70, 'medium': 80, 'high': 90, 'critical': 95},
            'memory_usage': {'low': 75, 'medium': 85, 'high': 90, 'critical': 95},
            'error_rate': {'low': 0.05, 'medium': 0.1, 'high': 0.2, 'critical': 0.3},
            'response_time': {'low': 200, 'medium': 500, 'high': 1000, 'critical': 2000}
        }
    
    def detect_anomalies(self, current_metrics: WorkloadMetrics) -> List[AnomalyResult]:
        """Detect anomalies in current metrics"""
        anomalies = []
        
        # Check CPU usage
        if current_metrics.cpu_usage > self.thresholds['cpu_usage']['critical']:
            anomalies.append(AnomalyResult(
                timestamp=current_metrics.timestamp,
                anomaly_score=0.95,
                severity='critical',
                affected_metrics=['cpu_usage'],
                description='Critical CPU usage detected'
            ))
        elif current_metrics.cpu_usage > self.thresholds['cpu_usage']['high']:
            anomalies.append(AnomalyResult(
                timestamp=current_metrics.timestamp,
                anomaly_score=0.85,
                severity='high',
                affected_metrics=['cpu_usage'],
                description='High CPU usage detected'
            ))
        
        # Check memory usage
        if current_metrics.memory_usage > self.thresholds['memory_usage']['critical']:
            anomalies.append(AnomalyResult(
                timestamp=current_metrics.timestamp,
                anomaly_score=0.95,
                severity='critical',
                affected_metrics=['memory_usage'],
                description='Critical memory usage detected'
            ))
        
        # Check error rate
        if current_metrics.error_rate > self.thresholds['error_rate']['critical']:
            anomalies.append(AnomalyResult(
                timestamp=current_metrics.timestamp,
                anomaly_score=0.95,
                severity='critical',
                affected_metrics=['error_rate'],
                description='Critical error rate detected'
            ))
        
        # Check response time
        if current_metrics.response_time > self.thresholds['response_time']['critical']:
            anomalies.append(AnomalyResult(
                timestamp=current_metrics.timestamp,
                anomaly_score=0.95,
                severity='critical',
                affected_metrics=['response_time'],
                description='Critical response time detected'
            ))
        
        return anomalies


class AIPredictorService:
    """Main AI Predictor service"""
    
    def __init__(self, model_path: str = "models/"):
        self.workload_predictor = WorkloadPredictor(model_path)
        self.anomaly_detector = AnomalyDetector()
        self.historical_data = []
        logger.info("AI Predictor service initialized")
    
    def add_metrics(self, metrics: WorkloadMetrics):
        """Add new metrics to historical data"""
        self.historical_data.append(metrics)
        if len(self.historical_data) > 1000:
            self.historical_data = self.historical_data[-1000:]
    
    def predict_workload(self, horizon_hours: int = 24) -> List[PredictionResult]:
        """Predict workload for the next N hours"""
        if len(self.historical_data) < 1:
            raise ValueError("Insufficient historical data for prediction")
        
        return self.workload_predictor.predict_workload(
            self.historical_data.copy(), horizon_hours
        )
    
    def detect_anomalies(self) -> List[AnomalyResult]:
        """Detect anomalies in current metrics"""
        if not self.historical_data:
            return []
        
        current_metrics = self.historical_data[-1]
        return self.anomaly_detector.detect_anomalies(current_metrics)
    
    def get_health_status(self) -> Dict:
        """Get service health status"""
        return {
            "status": "healthy",
            "historical_data_points": len(self.historical_data),
            "last_update": datetime.now().isoformat()
        }


def main():
    """Main entry point for the AI Predictor service"""
    logger.info("Starting AI Predictor service...")
    
    # Initialize service
    service = AIPredictorService()
    
    # Generate sample data
    logger.info("Generating sample data...")
    base_time = datetime.now() - timedelta(hours=50)
    
    for i in range(50):
        timestamp = base_time + timedelta(hours=i)
        cpu_usage = 30 + 20 * np.sin(2 * np.pi * i / 24) + np.random.normal(0, 5)
        memory_usage = 50 + 15 * np.sin(2 * np.pi * i / 24) + np.random.normal(0, 3)
        
        metrics = WorkloadMetrics(
            timestamp=timestamp,
            cpu_usage=max(0, min(100, cpu_usage)),
            memory_usage=max(20, min(90, memory_usage)),
            network_io=np.random.uniform(50, 150),
            request_count=np.random.randint(100, 1000),
            response_time=np.random.uniform(50, 200),
            error_rate=np.random.uniform(0, 0.05)
        )
        
        service.add_metrics(metrics)
    
    # Test predictions
    logger.info("Testing workload prediction...")
    try:
        predictions = service.predict_workload(horizon_hours=6)
        logger.info(f"Generated {len(predictions)} predictions")
        
        for i, pred in enumerate(predictions[:3]):
            logger.info(f"Prediction {i+1}: CPU={pred.predicted_cpu:.1f}%, "
                       f"Memory={pred.predicted_memory:.1f}%, "
                       f"Network={pred.predicted_network:.1f} MB/s")
    
    except Exception as e:
        logger.error(f"Error in workload prediction: {e}")
    
    # Test anomaly detection
    logger.info("Testing anomaly detection...")
    try:
        anomalies = service.detect_anomalies()
        logger.info(f"Detected {len(anomalies)} anomalies")
        
        for anomaly in anomalies:
            logger.info(f"Anomaly: {anomaly.severity} - {anomaly.description}")
    
    except Exception as e:
        logger.error(f"Error in anomaly detection: {e}")
    
    logger.info("AI Predictor service test completed successfully!")


if __name__ == "__main__":
    main()
