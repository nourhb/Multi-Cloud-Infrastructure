package cloud

import (
	"context"
	"fmt"
	"time"

	"cloud.google.com/go/compute/apiv1/computepb"
	"cloud.google.com/go/container/apiv1/containerpb"
	compute "cloud.google.com/go/compute/apiv1"
	container "cloud.google.com/go/container/apiv1"
	"google.golang.org/api/iterator"
	"google.golang.org/api/option"
	"github.com/sirupsen/logrus"
)

// GCPProvider implements the Provider interface for Google Cloud Platform
type GCPProvider struct {
	projectID      string
	region         string
	computeClient  *compute.InstancesClient
	containerClient *container.ClusterManagerClient
	logger         *logrus.Logger
}

// newGCPProvider creates a new GCP provider instance
func newGCPProvider(ctx context.Context, projectID, region string, logger *logrus.Logger) (*GCPProvider, error) {
	computeClient, err := compute.NewInstancesRESTClient(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to create compute client: %w", err)
	}

	containerClient, err := container.NewClusterManagerClient(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to create container client: %w", err)
	}

	return &GCPProvider{
		projectID:       projectID,
		region:          region,
		computeClient:   computeClient,
		containerClient: containerClient,
		logger:          logger,
	}, nil
}

// GetName returns the provider name
func (p *GCPProvider) GetName() string {
	return "gcp"
}

// GetRegion returns the GCP region
func (p *GCPProvider) GetRegion() string {
	return p.region
}

// ListClusters returns all GKE clusters in the project
func (p *GCPProvider) ListClusters(ctx context.Context) ([]Cluster, error) {
	req := &containerpb.ListClustersRequest{
		Parent: fmt.Sprintf("projects/%s/locations/%s", p.projectID, p.region),
	}

	it := p.containerClient.ListClusters(ctx, req)
	var clusters []Cluster

	for {
		cluster, err := it.Next()
		if err == iterator.Done {
			break
		}
		if err != nil {
			return nil, fmt.Errorf("failed to iterate clusters: %w", err)
		}

		clusters = append(clusters, Cluster{
			ID:       cluster.Name,
			Name:     cluster.Name,
			Provider: GCP,
			Region:   p.region,
			Status:   cluster.Status.String(),
			Version:  cluster.CurrentMasterVersion,
			Created:  time.Unix(cluster.CreateTime.Seconds, int64(cluster.CreateTime.Nanos)),
		})
	}

	return clusters, nil
}

// ListInstances returns all Compute Engine instances in the project
func (p *GCPProvider) ListInstances(ctx context.Context) ([]Instance, error) {
	req := &computepb.ListInstancesRequest{
		Project:  p.projectID,
		Zone:     p.region + "-a", // Using zone-a as default
	}

	it := p.computeClient.List(ctx, req)
	var instances []Instance

	for {
		instance, err := it.Next()
		if err == iterator.Done {
			break
		}
		if err != nil {
			return nil, fmt.Errorf("failed to iterate instances: %w", err)
		}

		// Extract IP addresses
		var privateIP, publicIP string
		for _, networkInterface := range instance.NetworkInterfaces {
			if networkInterface.NetworkIP != nil {
				privateIP = *networkInterface.NetworkIP
			}
			if networkInterface.AccessConfigs != nil && len(networkInterface.AccessConfigs) > 0 {
				if networkInterface.AccessConfigs[0].NatIP != nil {
					publicIP = *networkInterface.AccessConfigs[0].NatIP
				}
			}
		}

		instances = append(instances, Instance{
			ID:         instance.Name,
			Name:       instance.Name,
			Provider:   GCP,
			Region:     p.region,
			Type:       instance.MachineType,
			State:      instance.Status,
			PrivateIP:  privateIP,
			PublicIP:   publicIP,
			Created:    time.Unix(instance.CreationTimestamp.Seconds, int64(instance.CreationTimestamp.Nanos)),
			Zone:       instance.Zone,
			Spot:       instance.Scheduling != nil && instance.Scheduling.Preemptible,
		})
	}

	return instances, nil
}

// GetPricing returns pricing information for instance types
func (p *GCPProvider) GetPricing(ctx context.Context, instanceType string) (*Pricing, error) {
	// Note: GCP Pricing API requires special setup
	// For demo purposes, we'll return mock pricing data
	pricing := &Pricing{
		Provider:    GCP,
		Region:      p.region,
		InstanceType: instanceType,
		OnDemand:     getGCPMockPricing(instanceType, "on-demand"),
		Spot:         getGCPMockPricing(instanceType, "spot"),
		Reserved:     getGCPMockPricing(instanceType, "reserved"),
		Updated:      time.Now(),
	}

	return pricing, nil
}

// GetHealth returns health metrics for the GCP project
func (p *GCPProvider) GetHealth(ctx context.Context) (*HealthScore, error) {
	// Collect various health metrics
	clusters, err := p.ListClusters(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to get clusters for health check: %w", err)
	}

	instances, err := p.ListInstances(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to get instances for health check: %w", err)
	}

	// Calculate health score based on various factors
	score := calculateGCPHealthScore(clusters, instances)

	return &HealthScore{
		Provider: GCP,
		Region:   p.region,
		Score:    score,
		Status:   getHealthStatus(score),
		Metrics: map[string]float64{
			"cluster_count":    float64(len(clusters)),
			"instance_count":   float64(len(instances)),
			"running_instances": float64(countGCPRunningInstances(instances)),
		},
		Updated: time.Now(),
	}, nil
}

// Close closes the GCP provider connections
func (p *GCPProvider) Close() error {
	if err := p.computeClient.Close(); err != nil {
		return fmt.Errorf("failed to close compute client: %w", err)
	}
	if err := p.containerClient.Close(); err != nil {
		return fmt.Errorf("failed to close container client: %w", err)
	}
	return nil
}

// Helper functions

func getGCPMockPricing(instanceType, pricingType string) float64 {
	// Mock pricing data for GCP instance types
	basePrices := map[string]float64{
		"e2-micro":   0.0085,
		"e2-small":   0.0170,
		"e2-medium":  0.0340,
		"n1-standard-1": 0.0475,
		"n1-standard-2": 0.0950,
		"c2-standard-4": 0.2089,
		"c2-standard-8": 0.4178,
	}

	basePrice, exists := basePrices[instanceType]
	if !exists {
		basePrice = 0.1 // default price
	}

	switch pricingType {
	case "on-demand":
		return basePrice
	case "spot":
		return basePrice * 0.3 // 70% discount
	case "reserved":
		return basePrice * 0.6 // 40% discount
	default:
		return basePrice
	}
}

func calculateGCPHealthScore(clusters []Cluster, instances []Instance) float64 {
	score := 100.0

	// Check cluster health
	for _, cluster := range clusters {
		if cluster.Status != "RUNNING" {
			score -= 10
		}
	}

	// Check instance health
	runningCount := 0
	for _, instance := range instances {
		if instance.State == "RUNNING" {
			runningCount++
		} else if instance.State == "STOPPED" {
			score -= 5
		} else if instance.State == "STOPPING" {
			score -= 2
		} else if instance.State == "TERMINATED" {
			score -= 3
		}
	}

	// Bonus for good resource utilization
	if len(instances) > 0 {
		utilizationRate := float64(runningCount) / float64(len(instances))
		if utilizationRate > 0.8 {
			score += 5
		}
	}

	// Ensure score is within bounds
	if score < 0 {
		score = 0
	} else if score > 100 {
		score = 100
	}

	return score
}

func countGCPRunningInstances(instances []Instance) int {
	count := 0
	for _, instance := range instances {
		if instance.State == "RUNNING" {
			count++
		}
	}
	return count
}
