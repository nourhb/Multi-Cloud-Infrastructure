package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// WorkloadMigration represents a workload migration operation across cloud providers
// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:printcolumn:name="Source",type="string",JSONPath=".spec.sourceProvider"
// +kubebuilder:printcolumn:name="Target",type="string",JSONPath=".spec.targetProvider"
// +kubebuilder:printcolumn:name="Status",type="string",JSONPath=".status.phase"
// +kubebuilder:printcolumn:name="Age",type="date",JSONPath=".metadata.creationTimestamp"
type WorkloadMigration struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   WorkloadMigrationSpec   `json:"spec,omitempty"`
	Status WorkloadMigrationStatus `json:"status,omitempty"`
}

// WorkloadMigrationSpec defines the desired state of WorkloadMigration
type WorkloadMigrationSpec struct {
	// SourceProvider is the cloud provider where the workload currently runs
	// +kubebuilder:validation:Enum=aws;azure;gcp
	SourceProvider string `json:"sourceProvider"`

	// TargetProvider is the cloud provider where the workload should be migrated
	// +kubebuilder:validation:Enum=aws;azure;gcp
	TargetProvider string `json:"targetProvider,omitempty"`

	// WorkloadName is the name of the workload to migrate
	WorkloadName string `json:"workloadName"`

	// Namespace is the Kubernetes namespace of the workload
	Namespace string `json:"namespace"`

	// MigrationReason describes why the migration is needed
	MigrationReason string `json:"migrationReason,omitempty"`

	// EstimatedCost is the estimated cost of running the workload in the target provider
	EstimatedCost float64 `json:"estimatedCost,omitempty"`

	// EstimatedLatency is the estimated latency in milliseconds
	EstimatedLatency int64 `json:"estimatedLatency,omitempty"`

	// ComplianceRequired indicates if compliance requirements must be met
	ComplianceRequired bool `json:"complianceRequired,omitempty"`

	// DataResidencyRegion specifies the required data residency region
	DataResidencyRegion string `json:"dataResidencyRegion,omitempty"`

	// RemoveFromSource indicates if the workload should be removed from the source provider
	RemoveFromSource bool `json:"removeFromSource,omitempty"`

	// MigrationStrategy defines how the migration should be performed
	// +kubebuilder:validation:Enum=blue-green;rolling;cutover
	MigrationStrategy string `json:"migrationStrategy,omitempty"`

	// RollbackEnabled indicates if automatic rollback is enabled
	RollbackEnabled bool `json:"rollbackEnabled,omitempty"`

	// HealthCheckTimeout is the timeout for health checks during migration
	HealthCheckTimeout metav1.Duration `json:"healthCheckTimeout,omitempty"`
}

// WorkloadMigrationStatus defines the observed state of WorkloadMigration
type WorkloadMigrationStatus struct {
	// Phase represents the current phase of the migration
	// +kubebuilder:validation:Enum=Pending;InProgress;Completed;Failed;RolledBack
	Phase string `json:"phase,omitempty"`

	// TargetProvider is the actual target provider used for migration
	TargetProvider string `json:"targetProvider,omitempty"`

	// StartTime is when the migration started
	StartTime *metav1.Time `json:"startTime,omitempty"`

	// CompletionTime is when the migration completed
	CompletionTime *metav1.Time `json:"completionTime,omitempty"`

	// Conditions represent the latest available observations of the migration's current state
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// Message provides additional information about the migration status
	Message string `json:"message,omitempty"`

	// Reason provides a brief reason for the current status
	Reason string `json:"reason,omitempty"`

	// MigrationMetrics contains metrics about the migration
	MigrationMetrics MigrationMetrics `json:"migrationMetrics,omitempty"`
}

// MigrationMetrics contains metrics about the migration operation
type MigrationMetrics struct {
	// ActualCost is the actual cost incurred during migration
	ActualCost float64 `json:"actualCost,omitempty"`

	// ActualLatency is the actual latency measured
	ActualLatency int64 `json:"actualLatency,omitempty"`

	// Downtime is the downtime during migration in seconds
	Downtime int64 `json:"downtime,omitempty"`

	// DataTransferred is the amount of data transferred in bytes
	DataTransferred int64 `json:"dataTransferred,omitempty"`
}

// WorkloadMigrationList contains a list of WorkloadMigration
// +kubebuilder:object:root=true
type WorkloadMigrationList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []WorkloadMigration `json:"items"`
}

// PolicyRule represents a policy rule for workload placement and migration
// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:printcolumn:name="Priority",type="integer",JSONPath=".spec.priority"
// +kubebuilder:printcolumn:name="Enabled",type="boolean",JSONPath=".spec.enabled"
// +kubebuilder:printcolumn:name="Age",type="date",JSONPath=".metadata.creationTimestamp"
type PolicyRule struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   PolicyRuleSpec   `json:"spec,omitempty"`
	Status PolicyRuleStatus `json:"status,omitempty"`
}

// PolicyRuleSpec defines the desired state of PolicyRule
type PolicyRuleSpec struct {
	// Description provides a human-readable description of the policy
	Description string `json:"description,omitempty"`

	// Priority determines the order in which policies are evaluated (higher = more important)
	Priority int32 `json:"priority"`

	// Enabled indicates if the policy is active
	Enabled bool `json:"enabled"`

	// Conditions define when the policy should be applied
	Conditions []PolicyCondition `json:"conditions"`

	// Actions define what actions to take when conditions are met
	Actions []PolicyAction `json:"actions"`

	// Scope defines the scope of the policy
	// +kubebuilder:validation:Enum=global;namespace;workload
	Scope string `json:"scope,omitempty"`

	// NamespaceSelector selects namespaces where this policy applies
	NamespaceSelector *metav1.LabelSelector `json:"namespaceSelector,omitempty"`

	// WorkloadSelector selects workloads where this policy applies
	WorkloadSelector *metav1.LabelSelector `json:"workloadSelector,omitempty"`
}

// PolicyCondition defines a condition that must be met for the policy to apply
type PolicyCondition struct {
	// Type is the type of condition
	// +kubebuilder:validation:Enum=cost;latency;compliance;health;resource
	Type string `json:"type"`

	// Operator is the comparison operator
	// +kubebuilder:validation:Enum=equals;not-equals;greater-than;less-than;contains;not-contains
	Operator string `json:"operator"`

	// Value is the value to compare against
	Value string `json:"value"`

	// Field is the field to evaluate (e.g., "cost", "latency", "region")
	Field string `json:"field,omitempty"`
}

// PolicyAction defines an action to take when policy conditions are met
type PolicyAction struct {
	// Type is the type of action
	// +kubebuilder:validation:Enum=migrate;scale;optimize;alert
	Type string `json:"type"`

	// Target is the target cloud provider
	// +kubebuilder:validation:Enum=aws;azure;gcp
	Target string `json:"target,omitempty"`

	// Parameters contains action-specific parameters
	Parameters map[string]string `json:"parameters,omitempty"`

	// Weight is the weight of this action (used for scoring)
	Weight float64 `json:"weight,omitempty"`

	// Delay is the delay before executing the action
	Delay *metav1.Duration `json:"delay,omitempty"`
}

// PolicyRuleStatus defines the observed state of PolicyRule
type PolicyRuleStatus struct {
	// LastEvaluated is when the policy was last evaluated
	LastEvaluated *metav1.Time `json:"lastEvaluated,omitempty"`

	// EvaluationCount is the number of times the policy has been evaluated
	EvaluationCount int32 `json:"evaluationCount,omitempty"`

	// TriggerCount is the number of times the policy has been triggered
	TriggerCount int32 `json:"triggerCount,omitempty"`

	// Conditions represent the latest available observations of the policy's current state
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// Message provides additional information about the policy status
	Message string `json:"message,omitempty"`
}

// PolicyRuleList contains a list of PolicyRule
// +kubebuilder:object:root=true
type PolicyRuleList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []PolicyRule `json:"items"`
}

// CloudProvider represents a cloud provider configuration
// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:printcolumn:name="Provider",type="string",JSONPath=".spec.provider"
// +kubebuilder:printcolumn:name="Region",type="string",JSONPath=".spec.region"
// +kubebuilder:printcolumn:name="Status",type="string",JSONPath=".status.phase"
type CloudProvider struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   CloudProviderSpec   `json:"spec,omitempty"`
	Status CloudProviderStatus `json:"status,omitempty"`
}

// CloudProviderSpec defines the desired state of CloudProvider
type CloudProviderSpec struct {
	// Provider is the cloud provider name
	// +kubebuilder:validation:Enum=aws;azure;gcp
	Provider string `json:"provider"`

	// Region is the cloud provider region
	Region string `json:"region"`

	// CredentialsSecret is the name of the secret containing credentials
	CredentialsSecret string `json:"credentialsSecret,omitempty"`

	// Config contains provider-specific configuration
	Config map[string]string `json:"config,omitempty"`

	// Enabled indicates if this provider is enabled
	Enabled bool `json:"enabled"`

	// Priority is the priority of this provider (lower = higher priority)
	Priority int32 `json:"priority,omitempty"`

	// CostMultiplier is the cost multiplier for this provider
	CostMultiplier float64 `json:"costMultiplier,omitempty"`

	// LatencyMultiplier is the latency multiplier for this provider
	LatencyMultiplier float64 `json:"latencyMultiplier,omitempty"`
}

// CloudProviderStatus defines the observed state of CloudProvider
type CloudProviderStatus struct {
	// Phase represents the current phase of the provider
	// +kubebuilder:validation:Enum=Initializing;Ready;Failed;Disconnected
	Phase string `json:"phase,omitempty"`

	// HealthScore is the health score of the provider (0-100)
	HealthScore float64 `json:"healthScore,omitempty"`

	// LastHealthCheck is when the last health check was performed
	LastHealthCheck *metav1.Time `json:"lastHealthCheck,omitempty"`

	// Conditions represent the latest available observations of the provider's current state
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// Message provides additional information about the provider status
	Message string `json:"message,omitempty"`

	// AvailableResources contains information about available resources
	AvailableResources ResourceInfo `json:"availableResources,omitempty"`
}

// ResourceInfo contains information about available resources
type ResourceInfo struct {
	// CPU is the available CPU in cores
	CPU float64 `json:"cpu,omitempty"`

	// Memory is the available memory in bytes
	Memory int64 `json:"memory,omitempty"`

	// Storage is the available storage in bytes
	Storage int64 `json:"storage,omitempty"`

	// Instances is the number of available instances
	Instances int32 `json:"instances,omitempty"`
}

// CloudProviderList contains a list of CloudProvider
// +kubebuilder:object:root=true
type CloudProviderList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []CloudProvider `json:"items"`
}

func init() {
	SchemeBuilder.Register(&WorkloadMigration{}, &WorkloadMigrationList{})
	SchemeBuilder.Register(&PolicyRule{}, &PolicyRuleList{})
	SchemeBuilder.Register(&CloudProvider{}, &CloudProviderList{})
}
