package types

import (
	"time"
)

// Cluster represents a Kubernetes cluster
type Cluster struct {
	Name       string            `json:"name"`
	Provider   string            `json:"provider"`
	Region     string            `json:"region"`
	Zone       string            `json:"zone"`
	Version    string            `json:"version"`
	Status     string            `json:"status"`
	Labels     map[string]string `json:"labels,omitempty"`
	CreatedAt  time.Time         `json:"created_at"`
	UpdatedAt  time.Time         `json:"updated_at"`
}

// Node represents a Kubernetes node
type Node struct {
	Name       string            `json:"name"`
	Cluster    string            `json:"cluster"`
	Provider   string            `json:"provider"`
	InstanceID string            `json:"instance_id"`
	InstanceType string          `json:"instance_type"`
	Zone       string            `json:"zone"`
	Status     string            `json:"status"`
	CPU        ResourceCapacity  `json:"cpu"`
	Memory     ResourceCapacity  `json:"memory"`
	Storage    ResourceCapacity  `json:"storage"`
	Labels     map[string]string `json:"labels,omitempty"`
	CreatedAt  time.Time         `json:"created_at"`
}

// Pod represents a Kubernetes pod
type Pod struct {
	Name       string            `json:"name"`
	Namespace  string            `json:"namespace"`
	Cluster    string            `json:"cluster"`
	Provider   string            `json:"provider"`
	Node       string            `json:"node"`
	Status     string            `json:"status"`
	CPU        ResourceUsage     `json:"cpu"`
	Memory     ResourceUsage     `json:"memory"`
	Labels     map[string]string `json:"labels,omitempty"`
	CreatedAt  time.Time         `json:"created_at"`
}

// Workload represents a workload to be deployed
type Workload struct {
	Name        string            `json:"name"`
	Namespace   string            `json:"namespace"`
	ClusterName string            `json:"cluster_name"`
	Provider    string            `json:"provider"`
	Type        string            `json:"type"` // deployment, statefulset, daemonset
	Replicas    int32             `json:"replicas"`
	Image       string            `json:"image"`
	CPU         ResourceRequest   `json:"cpu"`
	Memory      ResourceRequest   `json:"memory"`
	Storage     ResourceRequest   `json:"storage,omitempty"`
	Ports       []Port            `json:"ports,omitempty"`
	EnvVars     map[string]string `json:"env_vars,omitempty"`
	Labels      map[string]string `json:"labels,omitempty"`
	Annotations map[string]string `json:"annotations,omitempty"`
	CreatedAt   time.Time         `json:"created_at"`
	UpdatedAt   time.Time         `json:"updated_at"`
}

// ResourceCapacity represents resource capacity
type ResourceCapacity struct {
	Total     int64   `json:"total"`
	Used      int64   `json:"used"`
	Available int64   `json:"available"`
	Unit      string  `json:"unit"`
}

// ResourceUsage represents current resource usage
type ResourceUsage struct {
	Requested int64   `json:"requested"`
	Used      int64   `json:"used"`
	Limit     int64   `json:"limit"`
	Unit      string  `json:"unit"`
}

// ResourceRequest represents a resource request
type ResourceRequest struct {
	CPU    int64  `json:"cpu"`
	Memory int64  `json:"memory"`
	Unit   string `json:"unit"`
}

// Port represents a container port
type Port struct {
	Name          string `json:"name"`
	ContainerPort int32  `json:"container_port"`
	Protocol      string `json:"protocol"`
	HostPort      int32  `json:"host_port,omitempty"`
}

// HealthData represents cluster health information
type HealthData struct {
	ClusterName string    `json:"cluster_name"`
	Provider    string    `json:"provider"`
	Score       float64   `json:"score"` // 0-1, where 1 is healthy
	Status      string    `json:"status"`
	Issues      []Issue   `json:"issues,omitempty"`
	LastCheck   time.Time `json:"last_check"`
}

// Issue represents a health issue
type Issue struct {
	Type        string    `json:"type"`
	Severity    string    `json:"severity"` // low, medium, high, critical
	Description string    `json:"description"`
	DetectedAt  time.Time `json:"detected_at"`
}

// CostData represents cost information
type CostData struct {
	ClusterName string    `json:"cluster_name"`
	Provider    string    `json:"provider"`
	Period      Period    `json:"period"`
	TotalCost   float64   `json:"total_cost"`
	Currency    string    `json:"currency"`
	Breakdown   CostBreakdown `json:"breakdown"`
}

// Period represents a time period
type Period struct {
	Start time.Time `json:"start"`
	End   time.Time `json:"end"`
}

// CostBreakdown represents cost breakdown by service
type CostBreakdown struct {
	Compute   float64 `json:"compute"`
	Storage   float64 `json:"storage"`
	Network   float64 `json:"network"`
	Other     float64 `json:"other"`
}

// PerformanceData represents performance metrics
type PerformanceData struct {
	ClusterName      string    `json:"cluster_name"`
	Provider         string    `json:"provider"`
	AverageLatency   float64   `json:"average_latency"`
	P95Latency       float64   `json:"p95_latency"`
	P99Latency       float64   `json:"p99_latency"`
	Throughput       float64   `json:"throughput"`
	ErrorRate        float64   `json:"error_rate"`
	CPUUtilization   float64   `json:"cpu_utilization"`
	MemoryUtilization float64  `json:"memory_utilization"`
	Timestamp        time.Time `json:"timestamp"`
}

// MetricsData represents general metrics
type MetricsData struct {
	ClusterName string                 `json:"cluster_name"`
	Provider    string                 `json:"provider"`
	Timestamp   time.Time              `json:"timestamp"`
	Metrics     map[string]interface{} `json:"metrics"`
}

// ResourceData represents resource information
type ResourceData struct {
	ClusterName     string `json:"cluster_name"`
	Provider        string `json:"provider"`
	TotalCPU        int64  `json:"total_cpu"`
	AvailableCPU    int64  `json:"available_cpu"`
	TotalMemory     int64  `json:"total_memory"`
	AvailableMemory int64  `json:"available_memory"`
	TotalStorage    int64  `json:"total_storage"`
	AvailableStorage int64 `json:"available_storage"`
	NodeCount       int32  `json:"node_count"`
	PodCount        int32  `json:"pod_count"`
}

// MigrationRequest represents a workload migration request
type MigrationRequest struct {
	WorkloadName string `json:"workload_name"`
	Namespace    string `json:"namespace"`
	FromCluster  string `json:"from_cluster"`
	ToCluster    string `json:"to_cluster"`
	Reason       string `json:"reason"`
	Priority     string `json:"priority"` // low, medium, high, urgent
}

// MigrationStatus represents migration status
type MigrationStatus struct {
	RequestID   string    `json:"request_id"`
	Status      string    `json:"status"` // pending, in_progress, completed, failed
	Progress    float64   `json:"progress"` // 0-100
	StartedAt   time.Time `json:"started_at"`
	CompletedAt time.Time `json:"completed_at,omitempty"`
	Error       string    `json:"error,omitempty"`
}

// Policy represents a policy rule
type Policy struct {
	Name        string                 `json:"name"`
	Type        string                 `json:"type"` // cost, performance, security, compliance
	Priority    int                    `json:"priority"`
	Conditions  map[string]interface{} `json:"conditions"`
	Actions     []Action               `json:"actions"`
	Enabled     bool                   `json:"enabled"`
	CreatedAt   time.Time              `json:"created_at"`
	UpdatedAt   time.Time              `json:"updated_at"`
}

// Action represents a policy action
type Action struct {
	Type    string                 `json:"type"` // migrate, scale, alert, etc.
	Params  map[string]interface{} `json:"params"`
	Timeout time.Duration          `json:"timeout"`
}

// Alert represents an alert
type Alert struct {
	ID          string            `json:"id"`
	Type        string            `json:"type"`
	Severity    string            `json:"severity"`
	Title       string            `json:"title"`
	Description string            `json:"description"`
	Cluster     string            `json:"cluster"`
	Provider    string            `json:"provider"`
	Labels      map[string]string `json:"labels,omitempty"`
	CreatedAt   time.Time         `json:"created_at"`
	ResolvedAt  time.Time         `json:"resolved_at,omitempty"`
}

// Event represents a system event
type Event struct {
	ID          string            `json:"id"`
	Type        string            `json:"type"`
	Source      string            `json:"source"`
	Message     string            `json:"message"`
	Cluster     string            `json:"cluster,omitempty"`
	Provider    string            `json:"provider,omitempty"`
	Workload    string            `json:"workload,omitempty"`
	Severity    string            `json:"severity"`
	Timestamp   time.Time         `json:"timestamp"`
	Metadata    map[string]string `json:"metadata,omitempty"`
}

// APIResponse represents a generic API response
type APIResponse struct {
	Success bool        `json:"success"`
	Data    interface{} `json:"data,omitempty"`
	Error   string      `json:"error,omitempty"`
	Message string      `json:"message,omitempty"`
}

// Pagination represents pagination information
type Pagination struct {
	Page     int `json:"page"`
	PageSize int `json:"page_size"`
	Total    int `json:"total"`
	Pages    int `json:"pages"`
}

// PaginatedResponse represents a paginated API response
type PaginatedResponse struct {
	APIResponse
	Pagination Pagination `json:"pagination"`
}
