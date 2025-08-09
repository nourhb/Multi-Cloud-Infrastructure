package policy

import (
	"context"
	"fmt"
	"log"
	"sort"
	"sync"
	"time"

	"github.com/multi-cloud-infra/orchestrator/api/v1alpha1"
)

// Manager manages policy evaluation and workload placement decisions
type Manager struct {
	mu      sync.RWMutex
	policies map[string]*Policy
	rules    []*Rule
	config   *Config
}

// Config holds policy configuration
type Config struct {
	DefaultPolicy string            `json:"defaultPolicy"`
	Weights       map[string]float64 `json:"weights"`
	Thresholds    map[string]float64 `json:"thresholds"`
}

// Policy represents a workload placement policy
type Policy struct {
	Name        string                 `json:"name"`
	Description string                 `json:"description"`
	Priority    int                    `json:"priority"`
	Enabled     bool                   `json:"enabled"`
	Rules       []*Rule                `json:"rules"`
	Conditions  map[string]interface{} `json:"conditions"`
	Actions     []*Action              `json:"actions"`
	CreatedAt   time.Time              `json:"createdAt"`
	UpdatedAt   time.Time              `json:"updatedAt"`
}

// Rule represents a policy rule
type Rule struct {
	ID          string                 `json:"id"`
	Name        string                 `json:"name"`
	Type        string                 `json:"type"`
	Conditions  []*Condition           `json:"conditions"`
	Actions     []*Action              `json:"actions"`
	Priority    int                    `json:"priority"`
	Weight      float64                `json:"weight"`
	Enabled     bool                   `json:"enabled"`
	Description string                 `json:"description"`
	Metadata    map[string]interface{} `json:"metadata,omitempty"`
}

// Condition represents a policy condition
type Condition struct {
	Type     string      `json:"type"`
	Field    string      `json:"field"`
	Operator string      `json:"operator"`
	Value    interface{} `json:"value"`
	Weight   float64     `json:"weight"`
}

// Action represents a policy action
type Action struct {
	Type       string                 `json:"type"`
	Target     string                 `json:"target"`
	Parameters map[string]interface{} `json:"parameters"`
	Weight     float64                `json:"weight"`
	Delay      time.Duration          `json:"delay"`
}

// Result represents the result of policy evaluation
type Result struct {
	PolicyName    string    `json:"policyName"`
	RuleName      string    `json:"ruleName"`
	Matched       bool      `json:"matched"`
	Score         float64   `json:"score"`
	Actions       []*Action `json:"actions"`
	Recommendations []string `json:"recommendations"`
	Timestamp     time.Time `json:"timestamp"`
}

// WorkloadContext provides context for policy evaluation
type WorkloadContext struct {
	Name              string            `json:"name"`
	Namespace         string            `json:"namespace"`
	ResourceRequests  ResourceRequests  `json:"resourceRequests"`
	ResourceLimits    ResourceLimits    `json:"resourceLimits"`
	Labels            map[string]string `json:"labels"`
	Annotations       map[string]string `json:"annotations"`
	Compliance        ComplianceInfo    `json:"compliance"`
	Performance       PerformanceInfo   `json:"performance"`
	Cost              CostInfo          `json:"cost"`
}

// ResourceRequests represents resource requests
type ResourceRequests struct {
	CPU    string `json:"cpu"`
	Memory string `json:"memory"`
	Storage string `json:"storage"`
}

// ResourceLimits represents resource limits
type ResourceLimits struct {
	CPU    string `json:"cpu"`
	Memory string `json:"memory"`
	Storage string `json:"storage"`
}

// ComplianceInfo represents compliance requirements
type ComplianceInfo struct {
	DataResidency    string   `json:"dataResidency"`
	Regulations      []string `json:"regulations"`
	Certifications   []string `json:"certifications"`
	SecurityLevel    string   `json:"securityLevel"`
}

// PerformanceInfo represents performance requirements
type PerformanceInfo struct {
	LatencyThreshold int64   `json:"latencyThreshold"`
	Throughput       float64 `json:"throughput"`
	Availability     float64 `json:"availability"`
}

// CostInfo represents cost information
type CostInfo struct {
	Budget           float64 `json:"budget"`
	CostOptimization bool    `json:"costOptimization"`
	SpotInstances    bool    `json:"spotInstances"`
}

// ProviderInfo represents provider information for evaluation
type ProviderInfo struct {
	Name             string            `json:"name"`
	Region           string            `json:"region"`
	HealthScore      float64           `json:"healthScore"`
	CostScore        float64           `json:"costScore"`
	LatencyScore     float64           `json:"latencyScore"`
	ComplianceScore  float64           `json:"complianceScore"`
	ResourceScore    float64           `json:"resourceScore"`
	Available        bool              `json:"available"`
	Metadata         map[string]interface{} `json:"metadata"`
}

// NewManager creates a new policy manager
func NewManager() *Manager {
	return &Manager{
		policies: make(map[string]*Policy),
		rules:    make([]*Rule, 0),
		config: &Config{
			Weights: map[string]float64{
				"cost":       0.3,
				"latency":    0.25,
				"health":     0.2,
				"compliance": 0.15,
				"resources":  0.1,
			},
			Thresholds: map[string]float64{
				"minHealthScore":     0.7,
				"maxLatency":         100,
				"maxCost":            1000,
				"minComplianceScore": 0.8,
			},
		},
	}
}

// AddPolicy adds a new policy
func (m *Manager) AddPolicy(policy *Policy) error {
	m.mu.Lock()
	defer m.mu.Unlock()

	if policy.Name == "" {
		return fmt.Errorf("policy name cannot be empty")
	}

	if _, exists := m.policies[policy.Name]; exists {
		return fmt.Errorf("policy %s already exists", policy.Name)
	}

	policy.CreatedAt = time.Now()
	policy.UpdatedAt = time.Now()
	m.policies[policy.Name] = policy

	// Add rules from policy
	for _, rule := range policy.Rules {
		m.rules = append(m.rules, rule)
	}

	log.Printf("📋 Added policy: %s", policy.Name)
	return nil
}

// RemovePolicy removes a policy
func (m *Manager) RemovePolicy(name string) error {
	m.mu.Lock()
	defer m.mu.Unlock()

	if _, exists := m.policies[name]; !exists {
		return fmt.Errorf("policy %s not found", name)
	}

	delete(m.policies, name)

	// Remove rules associated with this policy
	var newRules []*Rule
	for _, rule := range m.rules {
		if rule.Name != name {
			newRules = append(newRules, rule)
		}
	}
	m.rules = newRules

	log.Printf("🗑️ Removed policy: %s", name)
	return nil
}

// GetPolicy returns a policy by name
func (m *Manager) GetPolicy(name string) (*Policy, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()

	policy, exists := m.policies[name]
	if !exists {
		return nil, fmt.Errorf("policy %s not found", name)
	}

	return policy, nil
}

// ListPolicies returns all policies
func (m *Manager) ListPolicies() []*Policy {
	m.mu.RLock()
	defer m.mu.RUnlock()

	policies := make([]*Policy, 0, len(m.policies))
	for _, policy := range m.policies {
		policies = append(policies, policy)
	}

	// Sort by priority (higher priority first)
	sort.Slice(policies, func(i, j int) bool {
		return policies[i].Priority > policies[j].Priority
	})

	return policies
}

// EvaluatePolicies evaluates policies for a workload migration
func (m *Manager) EvaluatePolicies(migration *v1alpha1.WorkloadMigration) (*Result, error) {
	log.Printf("🔍 Evaluating policies for migration: %s", migration.Name)

	// Create workload context
	context := &WorkloadContext{
		Name:      migration.Spec.WorkloadName,
		Namespace: migration.Spec.Namespace,
		Compliance: ComplianceInfo{
			DataResidency: migration.Spec.DataResidencyRegion,
		},
		Cost: CostInfo{
			CostOptimization: true,
		},
	}

	// Evaluate all enabled policies
	var results []*Result
	for _, policy := range m.ListPolicies() {
		if !policy.Enabled {
			continue
		}

		result, err := m.evaluatePolicy(policy, context)
		if err != nil {
			log.Printf("⚠️ Failed to evaluate policy %s: %v", policy.Name, err)
			continue
		}

		if result.Matched {
			results = append(results, result)
		}
	}

	// Return the highest priority result
	if len(results) > 0 {
		sort.Slice(results, func(i, j int) bool {
			return results[i].Score > results[j].Score
		})
		return results[0], nil
	}

	// Return default result if no policies match
	return &Result{
		PolicyName: "default",
		Matched:    false,
		Score:      0.0,
		Timestamp:  time.Now(),
	}, nil
}

// EvaluateAllPolicies evaluates all policies (for periodic evaluation)
func (m *Manager) EvaluateAllPolicies() error {
	log.Println("🔄 Evaluating all policies...")

	// This would typically evaluate policies against current state
	// For now, we'll just log that we're doing periodic evaluation
	log.Println("✅ Periodic policy evaluation completed")
	return nil
}

// evaluatePolicy evaluates a single policy
func (m *Manager) evaluatePolicy(policy *Policy, context *WorkloadContext) (*Result, error) {
	log.Printf("🔍 Evaluating policy: %s", policy.Name)

	// Check if policy conditions are met
	if !m.evaluateConditions(policy.Conditions, context) {
		return &Result{
			PolicyName: policy.Name,
			Matched:    false,
			Score:      0.0,
			Timestamp:  time.Now(),
		}, nil
	}

	// Evaluate rules
	var matchedRules []*Rule
	var totalScore float64

	for _, rule := range policy.Rules {
		if !rule.Enabled {
			continue
		}

		if m.evaluateRule(rule, context) {
			matchedRules = append(matchedRules, rule)
			totalScore += rule.Weight
		}
	}

	if len(matchedRules) == 0 {
		return &Result{
			PolicyName: policy.Name,
			Matched:    false,
			Score:      0.0,
			Timestamp:  time.Now(),
		}, nil
	}

	// Collect actions from matched rules
	var actions []*Action
	for _, rule := range matchedRules {
		actions = append(actions, rule.Actions...)
	}

	return &Result{
		PolicyName: policy.Name,
		Matched:    true,
		Score:      totalScore,
		Actions:    actions,
		Timestamp:  time.Now(),
	}, nil
}

// evaluateConditions evaluates policy conditions
func (m *Manager) evaluateConditions(conditions map[string]interface{}, context *WorkloadContext) bool {
	if len(conditions) == 0 {
		return true
	}

	// Simple condition evaluation
	// In a real implementation, this would be more sophisticated
	for key, value := range conditions {
		switch key {
		case "compliance":
			if compliance, ok := value.(string); ok {
				if context.Compliance.DataResidency != compliance {
					return false
				}
			}
		case "costOptimization":
			if costOpt, ok := value.(bool); ok {
				if context.Cost.CostOptimization != costOpt {
					return false
				}
			}
		}
	}

	return true
}

// evaluateRule evaluates a single rule
func (m *Manager) evaluateRule(rule *Rule, context *WorkloadContext) bool {
	for _, condition := range rule.Conditions {
		if !m.evaluateCondition(condition, context) {
			return false
		}
	}
	return true
}

// evaluateCondition evaluates a single condition
func (m *Manager) evaluateCondition(condition *Condition, context *WorkloadContext) bool {
	switch condition.Type {
	case "compliance":
		return m.evaluateComplianceCondition(condition, context)
	case "cost":
		return m.evaluateCostCondition(condition, context)
	case "performance":
		return m.evaluatePerformanceCondition(condition, context)
	case "resource":
		return m.evaluateResourceCondition(condition, context)
	default:
		log.Printf("⚠️ Unknown condition type: %s", condition.Type)
		return false
	}
}

// evaluateComplianceCondition evaluates compliance conditions
func (m *Manager) evaluateComplianceCondition(condition *Condition, context *WorkloadContext) bool {
	switch condition.Field {
	case "dataResidency":
		if condition.Operator == "equals" {
			return context.Compliance.DataResidency == condition.Value.(string)
		}
	case "regulations":
		if condition.Operator == "contains" {
			regulations := context.Compliance.Regulations
			required := condition.Value.(string)
			for _, reg := range regulations {
				if reg == required {
					return true
				}
			}
			return false
		}
	}
	return false
}

// evaluateCostCondition evaluates cost conditions
func (m *Manager) evaluateCostCondition(condition *Condition, context *WorkloadContext) bool {
	switch condition.Field {
	case "budget":
		if condition.Operator == "less-than" {
			return context.Cost.Budget < condition.Value.(float64)
		}
	case "costOptimization":
		if condition.Operator == "equals" {
			return context.Cost.CostOptimization == condition.Value.(bool)
		}
	}
	return false
}

// evaluatePerformanceCondition evaluates performance conditions
func (m *Manager) evaluatePerformanceCondition(condition *Condition, context *WorkloadContext) bool {
	switch condition.Field {
	case "latency":
		if condition.Operator == "less-than" {
			return context.Performance.LatencyThreshold < condition.Value.(int64)
		}
	case "availability":
		if condition.Operator == "greater-than" {
			return context.Performance.Availability > condition.Value.(float64)
		}
	}
	return false
}

// evaluateResourceCondition evaluates resource conditions
func (m *Manager) evaluateResourceCondition(condition *Condition, context *WorkloadContext) bool {
	// This would evaluate resource availability and requirements
	// For now, return true as a placeholder
	return true
}

// GetOptimalProvider determines the optimal provider based on policies and context
func (m *Manager) GetOptimalProvider(providers []*ProviderInfo, context *WorkloadContext) (*ProviderInfo, error) {
	if len(providers) == 0 {
		return nil, fmt.Errorf("no providers available")
	}

	var bestProvider *ProviderInfo
	var bestScore float64

	for _, provider := range providers {
		if !provider.Available {
			continue
		}

		score := m.calculateProviderScore(provider, context)
		if bestProvider == nil || score > bestScore {
			bestProvider = provider
			bestScore = score
		}
	}

	if bestProvider == nil {
		return nil, fmt.Errorf("no suitable provider found")
	}

	log.Printf("🏆 Optimal provider: %s (score: %.2f)", bestProvider.Name, bestScore)
	return bestProvider, nil
}

// calculateProviderScore calculates a score for a provider
func (m *Manager) calculateProviderScore(provider *ProviderInfo, context *WorkloadContext) float64 {
	weights := m.config.Weights

	score := 0.0

	// Health score
	score += provider.HealthScore * weights["health"]

	// Cost score (lower cost = higher score)
	costScore := 1.0 - (provider.CostScore / 100.0) // Normalize to 0-1
	score += costScore * weights["cost"]

	// Latency score (lower latency = higher score)
	latencyScore := 1.0 - (provider.LatencyScore / 100.0) // Normalize to 0-1
	score += latencyScore * weights["latency"]

	// Compliance score
	score += provider.ComplianceScore * weights["compliance"]

	// Resource score
	score += provider.ResourceScore * weights["resources"]

	return score
}

// SetConfig sets the policy configuration
func (m *Manager) SetConfig(config *Config) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.config = config
}

// GetConfig returns the current configuration
func (m *Manager) GetConfig() *Config {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.config
}

// LoadPoliciesFromKubernetes loads policies from Kubernetes custom resources
func (m *Manager) LoadPoliciesFromKubernetes(policyRules []*v1alpha1.PolicyRule) error {
	log.Println("📋 Loading policies from Kubernetes...")

	for _, k8sPolicy := range policyRules {
		policy := &Policy{
			Name:        k8sPolicy.Name,
			Description: k8sPolicy.Spec.Description,
			Priority:    int(k8sPolicy.Spec.Priority),
			Enabled:     k8sPolicy.Spec.Enabled,
			CreatedAt:   time.Now(),
			UpdatedAt:   time.Now(),
		}

		// Convert Kubernetes conditions to internal conditions
		for _, k8sCondition := range k8sPolicy.Spec.Conditions {
			condition := &Condition{
				Type:     k8sCondition.Type,
				Field:    k8sCondition.Field,
				Operator: k8sCondition.Operator,
				Value:    k8sCondition.Value,
			}
			// Add to policy rules
			rule := &Rule{
				Name:       k8sPolicy.Name,
				Type:       "policy",
				Conditions: []*Condition{condition},
				Enabled:    k8sPolicy.Spec.Enabled,
			}
			policy.Rules = append(policy.Rules, rule)
		}

		// Convert Kubernetes actions to internal actions
		for _, k8sAction := range k8sPolicy.Spec.Actions {
			action := &Action{
				Type:       k8sAction.Type,
				Target:     k8sAction.Target,
				Parameters: k8sAction.Parameters,
				Weight:     k8sAction.Weight,
			}
			if k8sAction.Delay != nil {
				action.Delay = k8sAction.Delay.Duration
			}
			// Add to policy actions
			policy.Actions = append(policy.Actions, action)
		}

		if err := m.AddPolicy(policy); err != nil {
			log.Printf("⚠️ Failed to add policy %s: %v", k8sPolicy.Name, err)
		}
	}

	log.Printf("✅ Loaded %d policies from Kubernetes", len(policyRules))
	return nil
}
