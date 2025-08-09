package cloud

import (
	"context"
	"fmt"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/ec2"
	"github.com/aws/aws-sdk-go-v2/service/ec2/types"
	"github.com/aws/aws-sdk-go-v2/service/eks"
	"github.com/aws/aws-sdk-go-v2/service/pricing"
	"github.com/sirupsen/logrus"
)

// AWSProvider implements the Provider interface for AWS
type AWSProvider struct {
	config    aws.Config
	ec2Client *ec2.Client
	eksClient *eks.Client
	pricing   *pricing.Client
	logger    *logrus.Logger
	region    string
}

// newAWSProvider creates a new AWS provider instance
func newAWSProvider(ctx context.Context, region string, logger *logrus.Logger) (*AWSProvider, error) {
	cfg, err := config.LoadDefaultConfig(ctx, config.WithRegion(region))
	if err != nil {
		return nil, fmt.Errorf("failed to load AWS config: %w", err)
	}

	return &AWSProvider{
		config:    cfg,
		ec2Client: ec2.NewFromConfig(cfg),
		eksClient: eks.NewFromConfig(cfg),
		pricing:   pricing.NewFromConfig(cfg),
		logger:    logger,
		region:    region,
	}, nil
}

// GetName returns the provider name
func (p *AWSProvider) GetName() string {
	return "aws"
}

// GetRegion returns the AWS region
func (p *AWSProvider) GetRegion() string {
	return p.region
}

// ListClusters returns all EKS clusters in the region
func (p *AWSProvider) ListClusters(ctx context.Context) ([]Cluster, error) {
	input := &eks.ListClustersInput{}
	result, err := p.eksClient.ListClusters(ctx, input)
	if err != nil {
		return nil, fmt.Errorf("failed to list EKS clusters: %w", err)
	}

	var clusters []Cluster
	for _, clusterName := range result.Clusters {
		// Get detailed cluster info
		describeInput := &eks.DescribeClusterInput{
			Name: aws.String(clusterName),
		}
		clusterInfo, err := p.eksClient.DescribeCluster(ctx, describeInput)
		if err != nil {
			p.logger.Warnf("Failed to describe cluster %s: %v", clusterName, err)
			continue
		}

		clusters = append(clusters, Cluster{
			ID:       clusterName,
			Name:     clusterName,
			Provider: AWS,
			Region:   p.region,
			Status:   string(clusterInfo.Cluster.Status),
			Version:  aws.ToString(clusterInfo.Cluster.Version),
			Created:  aws.ToTime(clusterInfo.Cluster.CreatedAt),
		})
	}

	return clusters, nil
}

// ListInstances returns all EC2 instances in the region
func (p *AWSProvider) ListInstances(ctx context.Context) ([]Instance, error) {
	input := &ec2.DescribeInstancesInput{
		Filters: []types.Filter{
			{
				Name:   aws.String("instance-state-name"),
				Values: []string{"running", "stopped", "pending"},
			},
		},
	}

	result, err := p.ec2Client.DescribeInstances(ctx, input)
	if err != nil {
		return nil, fmt.Errorf("failed to describe EC2 instances: %w", err)
	}

	var instances []Instance
	for _, reservation := range result.Reservations {
		for _, instance := range reservation.Instances {
			instances = append(instances, Instance{
				ID:         aws.ToString(instance.InstanceId),
				Name:       getInstanceName(instance.Tags),
				Provider:   AWS,
				Region:     p.region,
				Type:       string(instance.InstanceType),
				State:      string(instance.State.Name),
				PrivateIP:  aws.ToString(instance.PrivateIpAddress),
				PublicIP:   aws.ToString(instance.PublicIpAddress),
				Created:    aws.ToTime(instance.LaunchTime),
				Zone:       aws.ToString(instance.Placement.AvailabilityZone),
				Spot:       instance.InstanceLifecycle == types.InstanceLifecycleTypeSpot,
			})
		}
	}

	return instances, nil
}

// GetPricing returns pricing information for instance types
func (p *AWSProvider) GetPricing(ctx context.Context, instanceType string) (*Pricing, error) {
	// Note: AWS Pricing API requires special permissions
	// For demo purposes, we'll return mock pricing data
	pricing := &Pricing{
		Provider:    AWS,
		Region:      p.region,
		InstanceType: instanceType,
		OnDemand:     getMockPricing(instanceType, "on-demand"),
		Spot:         getMockPricing(instanceType, "spot"),
		Reserved:     getMockPricing(instanceType, "reserved"),
		Updated:      time.Now(),
	}

	return pricing, nil
}

// GetHealth returns health metrics for the AWS account/region
func (p *AWSProvider) GetHealth(ctx context.Context) (*HealthScore, error) {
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
	score := calculateAWSHealthScore(clusters, instances)

	return &HealthScore{
		Provider: AWS,
		Region:   p.region,
		Score:    score,
		Status:   getHealthStatus(score),
		Metrics: map[string]float64{
			"cluster_count":    float64(len(clusters)),
			"instance_count":   float64(len(instances)),
			"running_instances": float64(countRunningInstances(instances)),
		},
		Updated: time.Now(),
	}, nil
}

// Close closes the AWS provider connections
func (p *AWSProvider) Close() error {
	// AWS SDK handles connection cleanup automatically
	return nil
}

// Helper functions

func getInstanceName(tags []types.Tag) string {
	for _, tag := range tags {
		if aws.ToString(tag.Key) == "Name" {
			return aws.ToString(tag.Value)
		}
	}
	return "unnamed"
}

func getMockPricing(instanceType, pricingType string) float64 {
	// Mock pricing data for demo purposes
	basePrices := map[string]float64{
		"t3.micro":    0.0104,
		"t3.small":    0.0208,
		"t3.medium":   0.0416,
		"m5.large":    0.096,
		"m5.xlarge":   0.192,
		"c5.large":    0.085,
		"c5.xlarge":   0.17,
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

func calculateAWSHealthScore(clusters []Cluster, instances []Instance) float64 {
	score := 100.0

	// Check cluster health
	for _, cluster := range clusters {
		if cluster.Status != "ACTIVE" {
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
		} else if instance.State == "pending" {
			score -= 2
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

func countRunningInstances(instances []Instance) int {
	count := 0
	for _, instance := range instances {
		if instance.State == "running" {
			count++
		}
	}
	return count
}
