# Multi-Cloud Infrastructure API Documentation

## Overview

This document provides comprehensive API documentation for the Multi-Cloud Infrastructure system. All APIs follow RESTful principles and use JSON for data exchange.

## Base URLs

| Environment | Base URL | Description |
|-------------|----------|-------------|
| Development | `http://localhost:8080` | Local development |
| Staging | `https://staging-api.multicloud.com` | Staging environment |
| Production | `https://api.multicloud.com` | Production environment |

## Authentication

All APIs require authentication using JWT tokens. Include the token in the Authorization header:

```
Authorization: Bearer <your-jwt-token>
```

## Common Response Format

All API responses follow this standard format:

```json
{
  "success": true,
  "data": {},
  "message": "Operation completed successfully",
  "timestamp": "2024-01-15T10:30:00Z",
  "request_id": "req-123456789"
}
```

Error responses:

```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Invalid input parameters",
    "details": {}
  },
  "timestamp": "2024-01-15T10:30:00Z",
  "request_id": "req-123456789"
}
```

---

# 1. Multi-Cloud Orchestrator API

## Base URL: `/api/v1/orchestrator`

### Health Check

```http
GET /health
```

**Response:**
```json
{
  "success": true,
  "data": {
    "status": "healthy",
    "uptime": "2h 15m 30s",
    "version": "1.0.0",
    "components": {
      "aws_provider": "connected",
      "azure_provider": "connected",
      "gcp_provider": "connected"
    }
  }
}
```

### List Cloud Providers

```http
GET /providers
```

**Response:**
```json
{
  "success": true,
  "data": {
    "providers": [
      {
        "id": "aws",
        "name": "Amazon Web Services",
        "status": "active",
        "regions": ["us-east-1", "us-west-2", "eu-west-1"],
        "resources": {
          "clusters": 5,
          "instances": 25,
          "storage_gb": 1024
        }
      },
      {
        "id": "azure",
        "name": "Microsoft Azure",
        "status": "active",
        "regions": ["eastus", "westus2", "northeurope"],
        "resources": {
          "clusters": 3,
          "instances": 18,
          "storage_gb": 768
        }
      },
      {
        "id": "gcp",
        "name": "Google Cloud Platform",
        "status": "active",
        "regions": ["us-central1", "europe-west1", "asia-southeast1"],
        "resources": {
          "clusters": 2,
          "instances": 12,
          "storage_gb": 512
        }
      }
    ]
  }
}
```

### List Clusters

```http
GET /clusters
```

**Query Parameters:**
- `provider` (string): Filter by cloud provider
- `region` (string): Filter by region
- `status` (string): Filter by status (running, stopped, error)

**Response:**
```json
{
  "success": true,
  "data": {
    "clusters": [
      {
        "id": "cluster-123",
        "name": "production-cluster",
        "provider": "aws",
        "region": "us-east-1",
        "status": "running",
        "version": "1.24",
        "node_count": 5,
        "cpu_cores": 20,
        "memory_gb": 80,
        "created_at": "2024-01-10T08:00:00Z",
        "tags": {
          "environment": "production",
          "team": "platform"
        }
      }
    ],
    "pagination": {
      "page": 1,
      "per_page": 20,
      "total": 10,
      "total_pages": 1
    }
  }
}
```

### Create Cluster

```http
POST /clusters
```

**Request Body:**
```json
{
  "name": "new-cluster",
  "provider": "aws",
  "region": "us-east-1",
  "node_count": 3,
  "instance_type": "t3.medium",
  "tags": {
    "environment": "staging",
    "team": "development"
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "cluster_id": "cluster-456",
    "status": "creating",
    "estimated_completion": "2024-01-15T11:00:00Z"
  }
}
```

### Get Cluster Details

```http
GET /clusters/{cluster_id}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "id": "cluster-123",
    "name": "production-cluster",
    "provider": "aws",
    "region": "us-east-1",
    "status": "running",
    "version": "1.24",
    "node_count": 5,
    "cpu_cores": 20,
    "memory_gb": 80,
    "storage_gb": 500,
    "created_at": "2024-01-10T08:00:00Z",
    "updated_at": "2024-01-15T10:30:00Z",
    "nodes": [
      {
        "id": "node-1",
        "name": "worker-1",
        "status": "ready",
        "instance_type": "t3.medium",
        "private_ip": "10.0.1.10",
        "public_ip": "52.23.45.67"
      }
    ],
    "tags": {
      "environment": "production",
      "team": "platform"
    }
  }
}
```

### Scale Cluster

```http
PATCH /clusters/{cluster_id}/scale
```

**Request Body:**
```json
{
  "node_count": 7,
  "reason": "Increased load requirements"
}
```

### Delete Cluster

```http
DELETE /clusters/{cluster_id}
```

**Query Parameters:**
- `force` (boolean): Force deletion even if resources exist

### List Instances

```http
GET /instances
```

**Query Parameters:**
- `provider` (string): Filter by cloud provider
- `region` (string): Filter by region
- `instance_type` (string): Filter by instance type
- `status` (string): Filter by status

**Response:**
```json
{
  "success": true,
  "data": {
    "instances": [
      {
        "id": "i-1234567890abcdef0",
        "name": "web-server-1",
        "provider": "aws",
        "region": "us-east-1",
        "instance_type": "t3.medium",
        "status": "running",
        "private_ip": "10.0.1.10",
        "public_ip": "52.23.45.67",
        "cpu_cores": 2,
        "memory_gb": 4,
        "storage_gb": 20,
        "launched_at": "2024-01-10T08:00:00Z",
        "tags": {
          "environment": "production",
          "role": "web-server"
        }
      }
    ]
  }
}
```

### Workload Migration

```http
POST /migrations
```

**Request Body:**
```json
{
  "source_cluster": "cluster-123",
  "target_cluster": "cluster-456",
  "workloads": [
    {
      "namespace": "default",
      "deployment": "web-app",
      "replicas": 3
    }
  ],
  "strategy": "rolling",
  "scheduled_at": "2024-01-15T14:00:00Z"
}
```

### Get Migration Status

```http
GET /migrations/{migration_id}
```

---

# 2. AI Predictor API

## Base URL: `/api/v1/ai-predictor`

### Health Check

```http
GET /health
```

### Predict Workload

```http
POST /predict/workload
```

**Request Body:**
```json
{
  "cluster_id": "cluster-123",
  "timeframe": "24h",
  "metrics": {
    "cpu_usage": [45, 52, 78, 85, 72, 58],
    "memory_usage": [60, 65, 80, 85, 75, 68],
    "request_count": [1000, 1200, 1800, 2000, 1600, 1400]
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "predictions": [
      {
        "timestamp": "2024-01-16T10:00:00Z",
        "cpu_usage": 75.2,
        "memory_usage": 82.1,
        "request_count": 1850,
        "confidence": 0.89
      }
    ],
    "recommendations": [
      {
        "type": "scale_up",
        "resource": "cpu",
        "current": 2,
        "recommended": 3,
        "reason": "Predicted CPU usage will exceed 80%"
      }
    ]
  }
}
```

### Detect Anomalies

```http
POST /detect/anomalies
```

**Request Body:**
```json
{
  "cluster_id": "cluster-123",
  "metrics": {
    "cpu_usage": 95.5,
    "memory_usage": 88.2,
    "error_rate": 12.5,
    "response_time": 2500
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "anomalies": [
      {
        "metric": "cpu_usage",
        "value": 95.5,
        "threshold": 80.0,
        "severity": "high",
        "description": "CPU usage is significantly above normal levels"
      },
      {
        "metric": "error_rate",
        "value": 12.5,
        "threshold": 5.0,
        "severity": "critical",
        "description": "Error rate is critically high"
      }
    ],
    "recommendations": [
      {
        "action": "scale_up",
        "priority": "high",
        "description": "Scale up CPU resources immediately"
      }
    ]
  }
}
```

### Train Model

```http
POST /models/train
```

**Request Body:**
```json
{
  "model_type": "workload_predictor",
  "parameters": {
    "algorithm": "random_forest",
    "n_estimators": 100,
    "max_depth": 10
  },
  "training_data": {
    "start_date": "2024-01-01T00:00:00Z",
    "end_date": "2024-01-14T23:59:59Z",
    "cluster_id": "cluster-123"
  }
}
```

### Get Model Status

```http
GET /models/{model_id}
```

---

# 3. WASM Runtime API

## Base URL: `/api/v1/wasm-runtime`

### Health Check

```http
GET /health
```

### Deploy Function

```http
POST /functions
```

**Request Body:**
```json
{
  "name": "hello-world",
  "description": "Simple hello world function",
  "wasm_bytes": "base64-encoded-wasm-bytes",
  "entry_point": "main",
  "memory_limit": "128MB",
  "timeout": "30s",
  "environment": {
    "NODE_ENV": "production"
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "function_id": "func-123",
    "status": "deployed",
    "endpoint": "https://wasm-runtime.example.com/invoke/func-123",
    "deployed_at": "2024-01-15T10:30:00Z"
  }
}
```

### Invoke Function

```http
POST /functions/{function_id}/invoke
```

**Request Body:**
```json
{
  "input": {
    "name": "World",
    "data": "Hello from client"
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "output": {
      "message": "Hello World!",
      "timestamp": "2024-01-15T10:30:00Z"
    },
    "execution_time": "15ms",
    "memory_used": "64MB"
  }
}
```

### List Functions

```http
GET /functions
```

**Response:**
```json
{
  "success": true,
  "data": {
    "functions": [
      {
        "id": "func-123",
        "name": "hello-world",
        "status": "active",
        "invocations": 1250,
        "avg_execution_time": "12ms",
        "memory_usage": "64MB",
        "deployed_at": "2024-01-10T08:00:00Z"
      }
    ]
  }
}
```

### Get Function Metrics

```http
GET /functions/{function_id}/metrics
```

**Query Parameters:**
- `period` (string): Time period (1h, 24h, 7d, 30d)

**Response:**
```json
{
  "success": true,
  "data": {
    "invocations": 1250,
    "errors": 5,
    "avg_execution_time": "12ms",
    "max_execution_time": "45ms",
    "memory_usage": "64MB",
    "cold_starts": 10,
    "warm_starts": 1240
  }
}
```

---

# 4. Self-Healing API

## Base URL: `/api/v1/self-healing`

### Health Check

```http
GET /health
```

### Get System Health

```http
GET /health/overall
```

**Response:**
```json
{
  "success": true,
  "data": {
    "overall_status": "healthy",
    "score": 95.5,
    "components": {
      "orchestrator": {
        "status": "healthy",
        "score": 98.0,
        "last_check": "2024-01-15T10:30:00Z"
      },
      "ai_predictor": {
        "status": "healthy",
        "score": 92.0,
        "last_check": "2024-01-15T10:30:00Z"
      },
      "wasm_runtime": {
        "status": "healthy",
        "score": 96.0,
        "last_check": "2024-01-15T10:30:00Z"
      }
    }
  }
}
```

### Check Component Health

```http
GET /health/components/{component_name}
```

### Create Chaos Experiment

```http
POST /chaos/experiments
```

**Request Body:**
```json
{
  "name": "pod-failure-test",
  "description": "Test pod failure recovery",
  "type": "pod-failure",
  "target": "default/web-app",
  "parameters": {
    "duration": "5m",
    "failure_rate": 0.3
  }
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "experiment_id": "exp-123",
    "status": "pending",
    "created_at": "2024-01-15T10:30:00Z"
  }
}
```

### Start Chaos Experiment

```http
POST /chaos/experiments/{experiment_id}/start
```

### Stop Chaos Experiment

```http
POST /chaos/experiments/{experiment_id}/stop
```

### Get Experiment Results

```http
GET /chaos/experiments/{experiment_id}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "id": "exp-123",
    "name": "pod-failure-test",
    "status": "completed",
    "results": {
      "success": true,
      "duration": "5m",
      "impact": "medium",
      "recovery_time": "45s",
      "metrics": {
        "cpu_usage": 85.2,
        "memory_usage": 78.5,
        "error_rate": 2.1
      }
    }
  }
}
```

### List Healing Actions

```http
GET /healing/actions
```

**Response:**
```json
{
  "success": true,
  "data": {
    "actions": [
      {
        "id": "action-1",
        "name": "restart_service",
        "description": "Restart failed service",
        "type": "recovery",
        "parameters": {
          "service_name": "web-app",
          "namespace": "default"
        }
      },
      {
        "id": "action-2",
        "name": "scale_up",
        "description": "Scale up resources",
        "type": "scaling",
        "parameters": {
          "resource": "cpu",
          "increment": 1
        }
      }
    ]
  }
}
```

### Trigger Healing Action

```http
POST /healing/actions/{action_id}/trigger
```

**Request Body:**
```json
{
  "parameters": {
    "service_name": "web-app",
    "namespace": "default"
  }
}
```

---

# 5. Dashboard API

## Base URL: `/api/v1/dashboard`

### Get Dashboard Overview

```http
GET /overview
```

**Response:**
```json
{
  "success": true,
  "data": {
    "summary": {
      "total_clusters": 12,
      "total_instances": 156,
      "active_workloads": 89,
      "cost_savings": 23.5
    },
    "health": {
      "overall_score": 95.5,
      "critical_alerts": 0,
      "warning_alerts": 2
    },
    "performance": {
      "avg_cpu_usage": 68.2,
      "avg_memory_usage": 72.1,
      "avg_response_time": 125
    }
  }
}
```

### Get Metrics

```http
GET /metrics
```

**Query Parameters:**
- `metric` (string): Metric name (cpu, memory, cost, etc.)
- `period` (string): Time period (1h, 24h, 7d, 30d)
- `cluster_id` (string): Filter by cluster

**Response:**
```json
{
  "success": true,
  "data": {
    "metric": "cpu_usage",
    "period": "24h",
    "data": [
      {
        "timestamp": "2024-01-15T00:00:00Z",
        "value": 45.2
      },
      {
        "timestamp": "2024-01-15T01:00:00Z",
        "value": 52.8
      }
    ]
  }
}
```

### Get Alerts

```http
GET /alerts
```

**Query Parameters:**
- `severity` (string): Filter by severity (critical, warning, info)
- `status` (string): Filter by status (active, resolved)

---

# Error Codes

| Code | Description | HTTP Status |
|------|-------------|-------------|
| `VALIDATION_ERROR` | Invalid input parameters | 400 |
| `UNAUTHORIZED` | Authentication required | 401 |
| `FORBIDDEN` | Insufficient permissions | 403 |
| `NOT_FOUND` | Resource not found | 404 |
| `CONFLICT` | Resource conflict | 409 |
| `RATE_LIMITED` | Rate limit exceeded | 429 |
| `INTERNAL_ERROR` | Internal server error | 500 |
| `SERVICE_UNAVAILABLE` | Service temporarily unavailable | 503 |

## Rate Limiting

APIs are rate-limited to prevent abuse:

- **Authentication endpoints**: 10 requests per minute
- **Read operations**: 1000 requests per minute
- **Write operations**: 100 requests per minute
- **Admin operations**: 50 requests per minute

Rate limit headers are included in responses:

```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 999
X-RateLimit-Reset: 1642248600
```

## Pagination

List endpoints support pagination:

**Query Parameters:**
- `page` (integer): Page number (default: 1)
- `per_page` (integer): Items per page (default: 20, max: 100)

**Response Headers:**
```
X-Total-Count: 150
X-Page-Count: 8
```

## Webhooks

The system supports webhooks for real-time notifications:

### Register Webhook

```http
POST /webhooks
```

**Request Body:**
```json
{
  "url": "https://your-app.com/webhook",
  "events": ["cluster.created", "alert.triggered"],
  "secret": "your-webhook-secret"
}
```

### Webhook Payload Format

```json
{
  "event": "cluster.created",
  "timestamp": "2024-01-15T10:30:00Z",
  "data": {
    "cluster_id": "cluster-123",
    "name": "new-cluster",
    "provider": "aws"
  },
  "signature": "sha256-hash"
}
```

## SDKs and Libraries

Official SDKs are available for:

- **Go**: `github.com/multicloud/sdk-go`
- **Python**: `pip install multicloud-sdk`
- **JavaScript**: `npm install @multicloud/sdk`
- **Java**: `com.multicloud:multicloud-sdk`

## API Versioning

API versions are included in the URL path (`/api/v1/`). Breaking changes will be introduced in new versions while maintaining backward compatibility for at least 12 months.

## Support

For API support and questions:

- **Documentation**: https://docs.multicloud.com/api
- **Status Page**: https://status.multicloud.com
- **Support Email**: api-support@multicloud.com
- **Community Forum**: https://community.multicloud.com
