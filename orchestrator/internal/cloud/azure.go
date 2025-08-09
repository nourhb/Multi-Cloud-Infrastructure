package cloud

import (
	"context"
	"fmt"
	"time"

	"github.com/Azure/azure-sdk-for-go/sdk/azcore"
	"github.com/Azure/azure-sdk-for-go/sdk/azcore/to"
	"github.com/Azure/azure-sdk-for-go/sdk/resourcemanager/compute/armcompute"
	"github.com/Azure/azure-sdk-for-go/sdk/resourcemanager/containerservice/armcontainerservice"
	"github.com/Azure/azure-sdk-for-go/sdk/resourcemanager/resources/armresources"
	"github.com/sirupsen/logrus"
)

// AzureProvider implements the Provider interface for Azure
type AzureProvider struct {
	credential    azcore.TokenCredential
	subscription  string
	resourceGroup string
	computeClient *armcompute.VirtualMachinesClient
	aksClient     *armcontainerservice.ManagedClustersClient
	resourcesClient *armresources.Client
	logger        *logrus.Logger
	region        string
}

// newAzureProvider creates a new Azure provider instance
func newAzureProvider(ctx context.Context, subscription, resourceGroup, region string, credential azcore.TokenCredential, logger *logrus.Logger) (*AzureProvider, error) {
	computeClient, err := armcompute.NewVirtualMachinesClient(subscription, credential, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create compute client: %w", err)
	}

	aksClient, err := armcontainerservice.NewManagedClustersClient(subscription, credential, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create AKS client: %w", err)
	}

	resourcesClient, err := armresources.NewClient(subscription, credential, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create resources client: %w", err)
	}

	return &AzureProvider{
		credential:      credential,
		subscription:    subscription,
		resourceGroup:   resourceGroup,
		computeClient:   computeClient,
		aksClient:       aksClient,
		resourcesClient: resourcesClient,
		logger:          logger,
		region:          region,
	}, nil
}

// GetName returns the provider name
func (p *AzureProvider) GetName() string {
	return "azure"
}

// GetRegion returns the Azure region
func (p *AzureProvider) GetRegion() string {
	return p.region
}

// ListClusters returns all AKS clusters in the resource group
func (p *AzureProvider) ListClusters(ctx context.Context) ([]Cluster, error) {
	pager := p.aksClient.NewListByResourceGroupPager(p.resourceGroup, nil)
	
	var clusters []Cluster
	for pager.More() {
		page, err := pager.NextPage(ctx)
		if err != nil {
			return nil, fmt.Errorf("failed to get AKS clusters page: %w", err)
		}

		for _, cluster := range page.Value {
			clusters = append(clusters, Cluster{
				ID:       *cluster.ID,
				Name:     *cluster.Name,
				Provider: Azure,
				Region:   p.region,
				Status:   string(*cluster.Properties.ProvisioningState),
				Version:  *cluster.Properties.CurrentKubernetesVersion,
				Created:  time.Now(), // Azure doesn't provide creation time in basic response
			})
		}
	}

	return clusters, nil
}

// ListInstances returns all VMs in the resource group
func (p *AzureProvider) ListInstances(ctx context.Context) ([]Instance, error) {
	pager := p.computeClient.NewListPager(p.resourceGroup, nil)
	
	var instances []Instance
	for pager.More() {
		page, err := pager.NextPage(ctx)
		if err != nil {
			return nil, fmt.Errorf("failed to get VMs page: %w", err)
		}

		for _, vm := range page.Value {
			// Get VM status
			status, err := p.computeClient.InstanceView(ctx, p.resourceGroup, *vm.Name, nil)
			if err != nil {
				p.logger.Warnf("Failed to get VM status for %s: %v", *vm.Name, err)
				continue
			}

			// Extract IP addresses
			var privateIP, publicIP string
			if vm.Properties.NetworkProfile.NetworkInterfaces != nil && len(vm.Properties.NetworkProfile.NetworkInterfaces) > 0 {
				// Note: In a real implementation, you'd need to get the actual IP from the NIC
				privateIP = "10.0.0.1" // Mock IP for demo
			}

			instances = append(instances, Instance{
				ID:         *vm.ID,
				Name:       *vm.Name,
				Provider:   Azure,
				Region:     p.region,
				Type:       string(vm.Properties.HardwareProfile.VMSize),
				State:      getAzureVMState(status),
				PrivateIP:  privateIP,
				PublicIP:   publicIP,
				Created:    time.Now(), // Azure doesn't provide creation time in basic response
				Zone:       getAzureZone(vm),
				Spot:       false, // Azure Spot instances are handled differently
			})
		}
	}

	return instances, nil
}

// GetPricing returns pricing information for VM types
func (p *AzureProvider) GetPricing(ctx context.Context, instanceType string) (*Pricing, error) {
	// Note: Azure Pricing API requires special setup
	// For demo purposes, we'll return mock pricing data
	pricing := &Pricing{
		Provider:    Azure,
		Region:      p.region,
		InstanceType: instanceType,
		OnDemand:     getAzureMockPricing(instanceType, "on-demand"),
		Spot:         getAzureMockPricing(instanceType, "spot"),
		Reserved:     getAzureMockPricing(instanceType, "reserved"),
		Updated:      time.Now(),
	}

	return pricing, nil
}

// GetHealth returns health metrics for the Azure subscription/resource group
func (p *AzureProvider) GetHealth(ctx context.Context) (*HealthScore, error) {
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
	score := calculateAzureHealthScore(clusters, instances)

	return &HealthScore{
		Provider: Azure,
		Region:   p.region,
		Score:    score,
		Status:   getHealthStatus(score),
		Metrics: map[string]float64{
			"cluster_count":    float64(len(clusters)),
			"instance_count":   float64(len(instances)),
			"running_instances": float64(countAzureRunningInstances(instances)),
		},
		Updated: time.Now(),
	}, nil
}

// Close closes the Azure provider connections
func (p *AzureProvider) Close() error {
	// Azure SDK handles connection cleanup automatically
	return nil
}

// Helper functions

func getAzureVMState(status *armcompute.VirtualMachineInstanceView) string {
	if status == nil || status.Statuses == nil {
		return "unknown"
	}

	// Look for the power state
	for _, status := range status.Statuses {
		if status.Code != nil && len(*status.Code) > 0 {
			code := *status.Code
			if len(code) > 8 && code[:8] == "PowerState" {
				switch code {
				case "PowerState/starting":
					return "starting"
				case "PowerState/running":
					return "running"
				case "PowerState/stopping":
					return "stopping"
				case "PowerState/stopped":
					return "stopped"
				case "PowerState/deallocating":
					return "deallocating"
				case "PowerState/deallocated":
					return "deallocated"
				default:
					return "unknown"
				}
			}
		}
	}

	return "unknown"
}

func getAzureZone(vm *armcompute.VirtualMachine) string {
	if vm.Zones != nil && len(vm.Zones) > 0 {
		return vm.Zones[0]
	}
	return ""
}

func getAzureMockPricing(instanceType, pricingType string) float64 {
	// Mock pricing data for Azure VM types
	basePrices := map[string]float64{
		"Standard_B1s":  0.0104,
		"Standard_B1ms": 0.0208,
		"Standard_B2s":  0.0416,
		"Standard_D2s_v3": 0.096,
		"Standard_D4s_v3": 0.192,
		"Standard_F2s_v2": 0.085,
		"Standard_F4s_v2": 0.17,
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

func calculateAzureHealthScore(clusters []Cluster, instances []Instance) float64 {
	score := 100.0

	// Check cluster health
	for _, cluster := range clusters {
		if cluster.Status != "Succeeded" {
			score -= 10
		}
	}

	// Check instance health
	runningCount := 0
	for _, instance := range instances {
		if instance.State == "running" {
			runningCount++
		} else if instance.State == "stopped" {
			score -= 5
		} else if instance.State == "starting" {
			score -= 2
		} else if instance.State == "deallocated" {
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

func countAzureRunningInstances(instances []Instance) int {
	count := 0
	for _, instance := range instances {
		if instance.State == "running" {
			count++
		}
	}
	return count
}
