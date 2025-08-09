-- Database Initialization Script
-- Multi-Cloud Infrastructure PFE Project
--
-- This script initializes the PostgreSQL database with required tables
-- and sample data for the multi-cloud infrastructure project.

-- Create database if it doesn't exist
-- Note: This is handled by Docker environment variables

-- Create extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

-- Create schemas
CREATE SCHEMA IF NOT EXISTS multi_cloud;
CREATE SCHEMA IF NOT EXISTS monitoring;
CREATE SCHEMA IF NOT EXISTS audit;

-- Set search path
SET search_path TO multi_cloud, public;

-- Create tables for multi-cloud infrastructure

-- Cloud providers table
CREATE TABLE IF NOT EXISTS cloud_providers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(50) NOT NULL UNIQUE,
    provider_type VARCHAR(20) NOT NULL CHECK (provider_type IN ('aws', 'azure', 'gcp')),
    region VARCHAR(50) NOT NULL,
    credentials JSONB,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'error')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Infrastructure resources table
CREATE TABLE IF NOT EXISTS infrastructure_resources (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    provider_id UUID REFERENCES cloud_providers(id) ON DELETE CASCADE,
    resource_type VARCHAR(50) NOT NULL,
    resource_id VARCHAR(255) NOT NULL,
    name VARCHAR(255),
    status VARCHAR(50) NOT NULL,
    region VARCHAR(50),
    specifications JSONB,
    cost_per_hour DECIMAL(10,6),
    tags JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(provider_id, resource_id)
);

-- Workload deployments table
CREATE TABLE IF NOT EXISTS workload_deployments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    namespace VARCHAR(100) NOT NULL,
    workload_type VARCHAR(50) NOT NULL CHECK (workload_type IN ('deployment', 'statefulset', 'daemonset', 'job', 'cronjob')),
    replicas INTEGER DEFAULT 1,
    resource_requirements JSONB,
    status VARCHAR(50) DEFAULT 'pending',
    target_provider_id UUID REFERENCES cloud_providers(id),
    current_provider_id UUID REFERENCES cloud_providers(id),
    migration_history JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Health checks table
CREATE TABLE IF NOT EXISTS health_checks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    resource_id UUID REFERENCES infrastructure_resources(id) ON DELETE CASCADE,
    check_type VARCHAR(50) NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('healthy', 'unhealthy', 'warning')),
    details JSONB,
    checked_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Cost tracking table
CREATE TABLE IF NOT EXISTS cost_tracking (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    resource_id UUID REFERENCES infrastructure_resources(id) ON DELETE CASCADE,
    provider_id UUID REFERENCES cloud_providers(id) ON DELETE CASCADE,
    cost_amount DECIMAL(10,6) NOT NULL,
    currency VARCHAR(3) DEFAULT 'USD',
    billing_period_start TIMESTAMP WITH TIME ZONE NOT NULL,
    billing_period_end TIMESTAMP WITH TIME ZONE NOT NULL,
    recorded_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- AI predictions table
CREATE TABLE IF NOT EXISTS ai_predictions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    resource_id UUID REFERENCES infrastructure_resources(id) ON DELETE CASCADE,
    prediction_type VARCHAR(50) NOT NULL CHECK (prediction_type IN ('demand', 'cost', 'failure')),
    predicted_value DECIMAL(10,6),
    confidence_score DECIMAL(3,2) CHECK (confidence_score >= 0 AND confidence_score <= 1),
    prediction_horizon_hours INTEGER NOT NULL,
    model_version VARCHAR(50),
    features JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- WASM functions table
CREATE TABLE IF NOT EXISTS wasm_functions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL UNIQUE,
    function_hash VARCHAR(64) NOT NULL,
    runtime VARCHAR(50) DEFAULT 'wasmtime',
    memory_limit_mb INTEGER DEFAULT 128,
    execution_timeout_ms INTEGER DEFAULT 30000,
    invocation_count INTEGER DEFAULT 0,
    last_invoked_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'error')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Chaos experiments table
CREATE TABLE IF NOT EXISTS chaos_experiments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    experiment_type VARCHAR(50) NOT NULL CHECK (experiment_type IN ('pod-failure', 'network-latency', 'cpu-stress', 'memory-stress')),
    target_namespace VARCHAR(100),
    target_labels JSONB,
    parameters JSONB,
    status VARCHAR(20) DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'running', 'completed', 'failed')),
    scheduled_at TIMESTAMP WITH TIME ZONE,
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    results JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_infrastructure_resources_provider_id ON infrastructure_resources(provider_id);
CREATE INDEX IF NOT EXISTS idx_infrastructure_resources_type ON infrastructure_resources(resource_type);
CREATE INDEX IF NOT EXISTS idx_infrastructure_resources_status ON infrastructure_resources(status);
CREATE INDEX IF NOT EXISTS idx_workload_deployments_namespace ON workload_deployments(namespace);
CREATE INDEX IF NOT EXISTS idx_workload_deployments_status ON workload_deployments(status);
CREATE INDEX IF NOT EXISTS idx_health_checks_resource_id ON health_checks(resource_id);
CREATE INDEX IF NOT EXISTS idx_health_checks_checked_at ON health_checks(checked_at);
CREATE INDEX IF NOT EXISTS idx_cost_tracking_resource_id ON cost_tracking(resource_id);
CREATE INDEX IF NOT EXISTS idx_cost_tracking_billing_period ON cost_tracking(billing_period_start, billing_period_end);
CREATE INDEX IF NOT EXISTS idx_ai_predictions_resource_id ON ai_predictions(resource_id);
CREATE INDEX IF NOT EXISTS idx_ai_predictions_type ON ai_predictions(prediction_type);
CREATE INDEX IF NOT EXISTS idx_chaos_experiments_status ON chaos_experiments(status);
CREATE INDEX IF NOT EXISTS idx_chaos_experiments_scheduled_at ON chaos_experiments(scheduled_at);

-- Create triggers for updated_at timestamps
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_cloud_providers_updated_at BEFORE UPDATE ON cloud_providers FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_infrastructure_resources_updated_at BEFORE UPDATE ON infrastructure_resources FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_workload_deployments_updated_at BEFORE UPDATE ON workload_deployments FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_wasm_functions_updated_at BEFORE UPDATE ON wasm_functions FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Insert sample data

-- Sample cloud providers
INSERT INTO cloud_providers (name, provider_type, region, credentials, status) VALUES
('aws-west-2', 'aws', 'us-west-2', '{"access_key_id": "mock-aws-key", "secret_access_key": "mock-aws-secret"}', 'active'),
('azure-westus2', 'azure', 'westus2', '{"subscription_id": "mock-azure-sub", "tenant_id": "mock-azure-tenant"}', 'active'),
('gcp-us-central1', 'gcp', 'us-central1', '{"project_id": "mock-gcp-project", "service_account_key": "mock-gcp-key"}', 'active')
ON CONFLICT (name) DO NOTHING;

-- Sample infrastructure resources
INSERT INTO infrastructure_resources (provider_id, resource_type, resource_id, name, status, region, specifications, cost_per_hour, tags) 
SELECT 
    cp.id,
    'ec2-instance',
    'i-1234567890abcdef0',
    'web-server-1',
    'running',
    'us-west-2',
    '{"instance_type": "t3.micro", "cpu": 2, "memory_gb": 1}',
    0.0104,
    '{"environment": "development", "application": "web"}'
FROM cloud_providers cp WHERE cp.name = 'aws-west-2'
ON CONFLICT (provider_id, resource_id) DO NOTHING;

INSERT INTO infrastructure_resources (provider_id, resource_type, resource_id, name, status, region, specifications, cost_per_hour, tags)
SELECT 
    cp.id,
    'vm-instance',
    'vm-test1',
    'app-server-1',
    'running',
    'westus2',
    '{"vm_size": "Standard_B1s", "cpu": 1, "memory_gb": 1}',
    0.0124,
    '{"environment": "development", "application": "api"}'
FROM cloud_providers cp WHERE cp.name = 'azure-westus2'
ON CONFLICT (provider_id, resource_id) DO NOTHING;

-- Sample workload deployments
INSERT INTO workload_deployments (name, namespace, workload_type, replicas, resource_requirements, status, target_provider_id, current_provider_id)
SELECT 
    'nginx-deployment',
    'multi-cloud-infra',
    'deployment',
    3,
    '{"cpu": "100m", "memory": "128Mi"}',
    'running',
    cp.id,
    cp.id
FROM cloud_providers cp WHERE cp.name = 'aws-west-2'
ON CONFLICT DO NOTHING;

-- Sample health checks
INSERT INTO health_checks (resource_id, check_type, status, details)
SELECT 
    ir.id,
    'http',
    'healthy',
    '{"response_time_ms": 45, "status_code": 200}'
FROM infrastructure_resources ir 
JOIN cloud_providers cp ON ir.provider_id = cp.id 
WHERE cp.name = 'aws-west-2' AND ir.resource_type = 'ec2-instance'
ON CONFLICT DO NOTHING;

-- Sample cost tracking
INSERT INTO cost_tracking (resource_id, provider_id, cost_amount, billing_period_start, billing_period_end)
SELECT 
    ir.id,
    ir.provider_id,
    0.0104,
    CURRENT_TIMESTAMP - INTERVAL '1 hour',
    CURRENT_TIMESTAMP
FROM infrastructure_resources ir 
JOIN cloud_providers cp ON ir.provider_id = cp.id 
WHERE cp.name = 'aws-west-2' AND ir.resource_type = 'ec2-instance'
ON CONFLICT DO NOTHING;

-- Sample AI predictions
INSERT INTO ai_predictions (resource_id, prediction_type, predicted_value, confidence_score, prediction_horizon_hours, model_version, features)
SELECT 
    ir.id,
    'demand',
    0.85,
    0.92,
    24,
    'v1.0.0',
    '{"cpu_usage": 0.65, "memory_usage": 0.72, "network_io": 1024}'
FROM infrastructure_resources ir 
JOIN cloud_providers cp ON ir.provider_id = cp.id 
WHERE cp.name = 'aws-west-2' AND ir.resource_type = 'ec2-instance'
ON CONFLICT DO NOTHING;

-- Sample WASM functions
INSERT INTO wasm_functions (name, function_hash, runtime, memory_limit_mb, execution_timeout_ms, invocation_count)
VALUES 
('image-processor', 'a1b2c3d4e5f6789012345678901234567890abcdef1234567890abcdef12345678', 'wasmtime', 256, 60000, 0),
('data-transformer', 'b2c3d4e5f6789012345678901234567890abcdef1234567890abcdef1234567890ab', 'wasmtime', 128, 30000, 0)
ON CONFLICT (name) DO NOTHING;

-- Sample chaos experiments
INSERT INTO chaos_experiments (name, experiment_type, target_namespace, target_labels, parameters, status, scheduled_at)
VALUES 
('pod-failure-test', 'pod-failure', 'multi-cloud-infra', '{"app": "nginx"}', '{"failure_rate": 0.1, "duration": 300}', 'scheduled', CURRENT_TIMESTAMP + INTERVAL '1 hour'),
('network-latency-test', 'network-latency', 'multi-cloud-infra', '{"app": "api"}', '{"latency_ms": 100, "duration": 600}', 'scheduled', CURRENT_TIMESTAMP + INTERVAL '2 hours')
ON CONFLICT DO NOTHING;

-- Create views for common queries

-- Resource overview view
CREATE OR REPLACE VIEW resource_overview AS
SELECT 
    cp.name as provider_name,
    cp.provider_type,
    ir.resource_type,
    ir.status,
    COUNT(*) as resource_count,
    SUM(ir.cost_per_hour) as total_cost_per_hour
FROM infrastructure_resources ir
JOIN cloud_providers cp ON ir.provider_id = cp.id
GROUP BY cp.name, cp.provider_type, ir.resource_type, ir.status;

-- Health status view
CREATE OR REPLACE VIEW health_status AS
SELECT 
    ir.name as resource_name,
    ir.resource_type,
    cp.name as provider_name,
    hc.status as health_status,
    hc.checked_at,
    hc.details
FROM health_checks hc
JOIN infrastructure_resources ir ON hc.resource_id = ir.id
JOIN cloud_providers cp ON ir.provider_id = cp.id
WHERE hc.checked_at = (
    SELECT MAX(checked_at) 
    FROM health_checks hc2 
    WHERE hc2.resource_id = hc.resource_id
);

-- Cost summary view
CREATE OR REPLACE VIEW cost_summary AS
SELECT 
    cp.name as provider_name,
    cp.provider_type,
    DATE_TRUNC('day', ct.billing_period_start) as billing_date,
    SUM(ct.cost_amount) as total_cost,
    COUNT(DISTINCT ct.resource_id) as resource_count
FROM cost_tracking ct
JOIN cloud_providers cp ON ct.provider_id = cp.id
GROUP BY cp.name, cp.provider_type, DATE_TRUNC('day', ct.billing_period_start)
ORDER BY billing_date DESC;

-- Grant permissions
GRANT USAGE ON SCHEMA multi_cloud TO admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA multi_cloud TO admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA multi_cloud TO admin;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA multi_cloud TO admin;

-- Create monitoring user
CREATE USER IF NOT EXISTS monitoring_user WITH PASSWORD 'monitoring123';
GRANT CONNECT ON DATABASE multi_cloud_infra TO monitoring_user;
GRANT USAGE ON SCHEMA multi_cloud TO monitoring_user;
GRANT SELECT ON ALL TABLES IN SCHEMA multi_cloud TO monitoring_user;

-- Log completion
DO $$
BEGIN
    RAISE NOTICE 'Database initialization completed successfully';
    RAISE NOTICE 'Sample data inserted for testing';
    RAISE NOTICE 'Views created for common queries';
    RAISE NOTICE 'Permissions configured';
END $$;
