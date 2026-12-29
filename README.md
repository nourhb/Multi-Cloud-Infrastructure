# Autonomous Self-Healing Multi-Cloud Virtualized Infrastructure with Predictive Resource Optimization

## Screenshots

![Home screen](screenshots/home.png)

![Mobile view](screenshots/mobile.png)


## 🚀 Project Overview

This is an enterprise-grade, production-ready solution that demonstrates advanced cloud computing and virtualization expertise. The project orchestrates workloads across AWS, Azure, and GCP using AI-driven optimization, WebAssembly serverless runtime, and self-healing capabilities.

### 🎯 Key Features

- **Multi-Cloud Orchestration**: Seamless workload management across AWS EKS, Azure AKS, and GCP GKE
- **AI-Powered Optimization**: Predictive scaling using TensorFlow and anomaly detection
- **WebAssembly Runtime**: Lightweight serverless functions with Wasmtime
- **Self-Healing**: Automated recovery and chaos engineering with LitmusChaos
- **Enterprise Security**: IAM roles, mTLS, encryption, and GDPR compliance
- **Cost Optimization**: Real-time pricing analysis and spot instance utilization
- **Observability**: Comprehensive monitoring with Prometheus, Grafana, and OpenTelemetry

### 🏗️ Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   AWS EKS       │    │   Azure AKS     │    │   GCP GKE       │
│   (Free Tier)   │    │   (Free Tier)   │    │   (Free Tier)   │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                    ┌─────────────────┐
                    │   Orchestrator  │
                    │   (Go/K8s)      │
                    └─────────────────┘
                                 │
         ┌───────────────────────┼───────────────────────┐
         │                       │                       │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│  AI Predictor   │    │ WASM Runtime    │    │ Self-Healing    │
│  (Python/TF)    │    │ (Rust/Wasmtime) │    │ (Go/Chaos)      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                    ┌─────────────────┐
                    │   Dashboard     │
                    │   (React)       │
                    └─────────────────┘
```

## 📁 Project Structure

```
pfe/
├── orchestrator/          # Go-based Kubernetes controller
├── ai_predictor/          # Python AI for workload prediction
├── wasm_runtime/          # Rust-based WASM serverless runtime
├── self_healing/          # Go-based chaos engineering
├── dashboard/             # React frontend for visualization
├── infrastructure/        # Terraform scripts for cloud setup
├── docs/                  # Professional documentation
├── ci_cd/                 # GitHub Actions workflows
├── demo/                  # Pre-configured demo setup
├── local_setup/           # Local development environment
└── scripts/               # Utility scripts
```

## 🛠️ Prerequisites

### Required Tools
- **Docker Desktop** (v24.x)
- **Minikube** (v1.33+)
- **kubectl** (v1.28+)
- **Go** (v1.21+)
- **Python** (v3.11+)
- **Rust** (v1.70+)
- **Node.js** (v18+)
- **Terraform** (v1.5+)
- **PowerShell 7** (for Windows)

### System Requirements
- **OS**: Windows 10/11, macOS, or Linux
- **RAM**: 16GB minimum
- **CPU**: 4 cores minimum
- **Storage**: 50GB free space

## 🚀 Quick Start

### 1. Local Development Setup

```powershell
# Clone and navigate to project
cd "C:\Users\HP ELITE\OneDrive\Bureau\pfe"

# Start local environment
cd local_setup
docker-compose up -d
minikube start --profile=pfe-project

# Run validation tests
make test-env-windows
```

### 2. Build and Deploy Components

```powershell
# Build all components
make build

# Deploy to local Minikube
make deploy-local

# Run comprehensive tests
make test-all
```

### 3. Access Services

- **Dashboard**: http://localhost:3000
- **Grafana**: http://localhost:3001 (admin/admin123)
- **Prometheus**: http://localhost:9090
- **Mock API**: http://localhost:1080/health

## 🧪 Testing

### Automated Testing
```powershell
# Run all tests
make test-all

# Test specific components
make test-orchestrator
make test-ai-predictor
make test-wasm-runtime
make test-self-healing
make test-dashboard

# Capture screenshots
make capture-screenshots
```

### Manual Testing
```powershell
# Test local environment
.\local_setup\test_local_env.ps1

# Diagnose issues
.\local_setup\diagnose_port.ps1 1080

# View test results
Get-Content local_setup\test_output\test_results.log
```

## 📊 Demo and Presentation

### 5-Minute Demo Script
See `docs/demo.md` for a complete demo script showcasing:
- Multi-cloud workload migration
- AI-driven scaling predictions
- Self-healing capabilities
- Cost optimization features

### Commercial Pitch
See `docs/pitch.md` for value propositions and use cases targeting:
- SaaS platforms requiring multi-region deployment
- IoT applications with edge computing needs
- Enterprise applications with compliance requirements

## 🔧 Development

### Component Development

#### Orchestrator (Go)
```bash
cd orchestrator
go mod tidy
go run main.go
```

#### AI Predictor (Python)
```bash
cd ai_predictor
pip install -r requirements.txt
python main.py
```

#### WASM Runtime (Rust)
```bash
cd wasm_runtime
cargo build
cargo run
```

#### Dashboard (React)
```bash
cd dashboard
npm install
npm start
```

### Adding New Features
1. Create feature branch: `git checkout -b feature/new-feature`
2. Implement in appropriate component directory
3. Add tests and documentation
4. Submit pull request with detailed description

## 📈 Monitoring and Observability

### Metrics Collection
- **Prometheus**: System and application metrics
- **Grafana**: Visualization and dashboards
- **OpenTelemetry**: Distributed tracing
- **Custom Metrics**: AI predictions, cost analysis, health scores

### Health Monitoring
- **Self-Healing**: Automatic failure detection and recovery
- **Chaos Engineering**: Controlled failure injection with LitmusChaos
- **Performance Monitoring**: Real-time latency and throughput tracking

## 🔒 Security Features

### Authentication & Authorization
- **IAM Roles**: Cloud provider-specific permissions
- **mTLS**: Mutual TLS for inter-service communication
- **RBAC**: Kubernetes role-based access control

### Data Protection
- **Encryption**: Data in transit and at rest
- **GDPR Compliance**: Data residency policies
- **Secrets Management**: Vault integration for sensitive data

## 💰 Cost Optimization

### Resource Selection
- **Spot Instances**: AWS Spot for cost savings
- **Right-sizing**: AI-driven resource optimization
- **Multi-cloud arbitrage**: Cost-based workload placement

### Monitoring
- **Real-time pricing**: Cloud provider pricing APIs
- **Cost alerts**: Budget monitoring and notifications
- **Optimization recommendations**: AI-generated suggestions

## 📚 Documentation

- **Architecture**: `docs/architecture.md` - Detailed system design
- **API Reference**: `docs/api.md` - OpenAPI specifications
- **Demo Guide**: `docs/demo.md` - Step-by-step demonstration
- **Commercial Pitch**: `docs/pitch.md` - Business value proposition

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests and documentation
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🎓 Academic Context

This project demonstrates advanced expertise in:
- **Cloud Computing**: Multi-cloud orchestration and optimization
- **Virtualization**: Container and WebAssembly technologies
- **AI/ML**: Predictive analytics and anomaly detection
- **DevOps**: CI/CD, infrastructure as code, monitoring
- **Security**: Enterprise-grade security practices

Perfect for showcasing skills to potential employers like AWS, Microsoft, Google, and VMware.

## 🆘 Troubleshooting

### Common Issues
- **Docker not running**: Start Docker Desktop
- **Minikube issues**: See `local_setup/troubleshoot.md`
- **Port conflicts**: Use `.\local_setup\diagnose_port.ps1`
- **PowerShell execution policy**: Run `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser`

### Getting Help
1. Check `local_setup/troubleshoot.md` for common solutions
2. Review test logs in `local_setup/test_output/`
3. Run diagnosis scripts for specific issues
4. Check component-specific README files

---

**Built with ❤️ for demonstrating cloud and virtualization expertise**
